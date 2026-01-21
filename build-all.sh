#!/bin/bash
set -e

# =============================================================================
# OpenReplay Docker Image Build Script for CI/CD
# =============================================================================
# Builds all 17 required Docker images and pushes to registry.
#
# Environment variables:
#   IMAGE_TAG    - Docker image tag (required)
#   DOCKER_REPO  - Docker registry repo prefix (required)
#   ARCH         - Target architecture (default: linux/amd64)
#   PUSH_IMAGES  - Whether to push after build (default: true)
# =============================================================================

IMAGE_TAG="${IMAGE_TAG:?IMAGE_TAG is required}"
DOCKER_REPO="${DOCKER_REPO:?DOCKER_REPO is required}"
ARCH="${ARCH:-linux/amd64}"
PUSH_IMAGES="${PUSH_IMAGES:-true}"

# Assume we're running from the openreplay source root
GIT_ROOT="$(pwd)"

echo "=============================================="
echo "Building OpenReplay $IMAGE_TAG"
echo "Registry: $DOCKER_REPO"
echo "Architecture: $ARCH"
echo "Push after build: $PUSH_IMAGES"
echo "=============================================="

# Track build status
BUILT_IMAGES=()
FAILED_IMAGES=()

build_image() {
    local name=$1
    local context=$2
    local dockerfile=$3
    shift 3
    local extra_args=("$@")

    echo ""
    echo "----------------------------------------------"
    echo "Building: $name"
    echo "----------------------------------------------"

    if docker build -t "${DOCKER_REPO}/${name}:${IMAGE_TAG}" \
        --platform "${ARCH}" \
        -f "$dockerfile" \
        "${extra_args[@]}" \
        "$context"; then
        BUILT_IMAGES+=("$name")
        echo "SUCCESS: $name"
    else
        FAILED_IMAGES+=("$name")
        echo "FAILED: $name"
        return 1
    fi
}

# =============================================================================
# 1. Frontend
# =============================================================================
echo ""
echo "=============================================="
echo "[1/6] Building Frontend"
echo "=============================================="
build_image "frontend" "$GIT_ROOT/frontend" "$GIT_ROOT/frontend/Dockerfile"

# =============================================================================
# 2. Assist
# =============================================================================
echo ""
echo "=============================================="
echo "[2/6] Building Assist"
echo "=============================================="
build_image "assist" "$GIT_ROOT/assist" "$GIT_ROOT/assist/Dockerfile"

# =============================================================================
# 3. Chalice (API)
# =============================================================================
echo ""
echo "=============================================="
echo "[3/6] Building Chalice"
echo "=============================================="
build_image "chalice" "$GIT_ROOT/api" "$GIT_ROOT/api/Dockerfile" \
    --build-arg envarg=default-foss

# =============================================================================
# 4. Alerts
# =============================================================================
echo ""
echo "=============================================="
echo "[4/6] Building Alerts"
echo "=============================================="
build_image "alerts" "$GIT_ROOT/api" "$GIT_ROOT/api/Dockerfile_alerts" \
    --build-arg envarg=default-foss

# =============================================================================
# 5. Sourcemapreader (needs assist/utils copied)
# =============================================================================
echo ""
echo "=============================================="
echo "[5/6] Building Sourcemapreader"
echo "=============================================="
SMR_TMP="/tmp/_smr_build_$$"
rm -rf "$SMR_TMP" && mkdir -p "$SMR_TMP"
cp -R "$GIT_ROOT/sourcemapreader/"* "$SMR_TMP/"
cp -R "$GIT_ROOT/assist/utils" "$SMR_TMP/"
build_image "sourcemapreader" "$SMR_TMP" "$SMR_TMP/Dockerfile" \
    --build-arg envarg=default-foss
rm -rf "$SMR_TMP"

# =============================================================================
# 6. Assist-stats (needs ee overlay)
# =============================================================================
echo ""
echo "=============================================="
echo "[6/6] Building Assist-stats"
echo "=============================================="
AS_TMP="/tmp/_as_build_$$"
rm -rf "$AS_TMP" && mkdir -p "$AS_TMP"
# Copy base assist-stats if it exists
if [ -d "$GIT_ROOT/assist-stats" ]; then
    cp -R "$GIT_ROOT/assist-stats/"* "$AS_TMP/" 2>/dev/null || true
fi
# Overlay ee version
cp -rf "$GIT_ROOT/ee/assist-stats/"* "$AS_TMP/"
build_image "assist-stats" "$AS_TMP" "$AS_TMP/Dockerfile" \
    --build-arg envarg=default-foss
rm -rf "$AS_TMP"

# =============================================================================
# 7. Backend services (12 Go services)
# =============================================================================
echo ""
echo "=============================================="
echo "[7/7] Building Backend Services (12 services)"
echo "=============================================="

BACKEND_SERVICES=(
    "api"
    "assets"
    "canvases"
    "db"
    "ender"
    "heuristics"
    "http"
    "images"
    "integrations"
    "sink"
    "spot"
    "storage"
)

for svc in "${BACKEND_SERVICES[@]}"; do
    echo ""
    echo "----------------------------------------------"
    echo "Building backend/$svc..."
    echo "----------------------------------------------"

    if docker build -t "${DOCKER_REPO}/${svc}:${IMAGE_TAG}" \
        --platform "${ARCH}" \
        --build-arg SERVICE_NAME="$svc" \
        "$GIT_ROOT/backend"; then
        BUILT_IMAGES+=("$svc")
        echo "SUCCESS: $svc"
    else
        FAILED_IMAGES+=("$svc")
        echo "FAILED: $svc"
    fi
done

# =============================================================================
# Summary
# =============================================================================
echo ""
echo "=============================================="
echo "BUILD SUMMARY"
echo "=============================================="
echo "Successfully built: ${#BUILT_IMAGES[@]} images"
for img in "${BUILT_IMAGES[@]}"; do
    echo "  - $img"
done

if [ ${#FAILED_IMAGES[@]} -gt 0 ]; then
    echo ""
    echo "Failed to build: ${#FAILED_IMAGES[@]} images"
    for img in "${FAILED_IMAGES[@]}"; do
        echo "  - $img"
    done
fi

echo ""
echo "Built images:"
docker images | grep "${DOCKER_REPO}.*${IMAGE_TAG}" || echo "No images found matching pattern"

# =============================================================================
# Push to registry
# =============================================================================
if [ "$PUSH_IMAGES" = "true" ]; then
    echo ""
    echo "=============================================="
    echo "Pushing images to registry..."
    echo "=============================================="

    ALL_IMAGES=(
        "chalice"
        "alerts"
        "frontend"
        "assist"
        "assist-stats"
        "sourcemapreader"
        "${BACKEND_SERVICES[@]}"
    )

    PUSH_FAILED=()
    for img in "${ALL_IMAGES[@]}"; do
        echo "Pushing ${img}..."
        if docker push "${DOCKER_REPO}/${img}:${IMAGE_TAG}"; then
            echo "  Pushed: $img"
        else
            PUSH_FAILED+=("$img")
            echo "  FAILED to push: $img"
        fi
    done

    if [ ${#PUSH_FAILED[@]} -gt 0 ]; then
        echo ""
        echo "Failed to push: ${#PUSH_FAILED[@]} images"
        for img in "${PUSH_FAILED[@]}"; do
            echo "  - $img"
        done
        exit 1
    fi

    echo ""
    echo "All images pushed successfully!"
fi

# =============================================================================
# Final status
# =============================================================================
if [ ${#FAILED_IMAGES[@]} -gt 0 ]; then
    echo ""
    echo "Build completed with errors. Please check failed images above."
    exit 1
fi

echo ""
echo "=============================================="
echo "BUILD COMPLETE!"
echo "=============================================="

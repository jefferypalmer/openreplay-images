#!/bin/bash
set -e

# =============================================================================
# OpenReplay Docker Image Build Script for CI/CD
# =============================================================================
# Builds all required Docker images using per-service versions from Chart.yaml
# and pushes to registry.
#
# Environment variables:
#   DOCKER_REPO  - Docker registry repo prefix (required, e.g., "jpgeek")
#   ARCH         - Target architecture (default: linux/amd64)
#   PUSH_IMAGES  - Whether to push after build (default: true)
# =============================================================================

DOCKER_REPO="${DOCKER_REPO:?DOCKER_REPO is required}"
ARCH="${ARCH:-linux/amd64}"
PUSH_IMAGES="${PUSH_IMAGES:-true}"

# Assume we're running from the openreplay source root
GIT_ROOT="$(pwd)"
CHARTS_DIR="$GIT_ROOT/scripts/helmcharts/openreplay/charts"

echo "=============================================="
echo "Building OpenReplay Images"
echo "Registry: $DOCKER_REPO"
echo "Architecture: $ARCH"
echo "Push after build: $PUSH_IMAGES"
echo "=============================================="

# =============================================================================
# Helper: Get AppVersion from Chart.yaml
# =============================================================================
get_app_version() {
    local service=$1
    local chart_file="$CHARTS_DIR/$service/Chart.yaml"

    if [ -f "$chart_file" ]; then
        # Extract AppVersion from Chart.yaml (case-insensitive, handles both quoted and unquoted)
        local version=$(grep -iE "^appVersion:" "$chart_file" | sed 's/[aA]ppVersion:[[:space:]]*//' | tr -d '"' | tr -d "'")
        if [ -n "$version" ]; then
            echo "$version"
            return 0
        fi
    fi

    echo "ERROR: Could not find AppVersion for $service in $chart_file" >&2
    return 1
}

# Track build status - stores "service:version" pairs
declare -A SERVICE_VERSIONS
BUILT_IMAGES=()
FAILED_IMAGES=()

# =============================================================================
# Build function with per-service versioning
# =============================================================================
build_image() {
    local name=$1
    local context=$2
    local dockerfile=$3
    shift 3
    local extra_args=("$@")

    # Get the correct version for this service
    local version
    version=$(get_app_version "$name") || {
        FAILED_IMAGES+=("$name")
        echo "FAILED: $name (could not determine version)"
        return 1
    }

    echo ""
    echo "----------------------------------------------"
    echo "Building: $name (version: $version)"
    echo "----------------------------------------------"

    if docker build -t "${DOCKER_REPO}/${name}:${version}" \
        --platform "${ARCH}" \
        -f "$dockerfile" \
        "${extra_args[@]}" \
        "$context"; then
        BUILT_IMAGES+=("$name")
        SERVICE_VERSIONS[$name]=$version
        echo "SUCCESS: $name:$version"
    else
        FAILED_IMAGES+=("$name")
        echo "FAILED: $name"
        return 1
    fi
}

# =============================================================================
# Print version manifest
# =============================================================================
echo ""
echo "=============================================="
echo "Detecting service versions from Chart.yaml files..."
echo "=============================================="

ALL_SERVICES=(
    "frontend"
    "assist"
    "chalice"
    "alerts"
    "sourcemapreader"
    "assist-stats"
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

echo ""
echo "Service versions to build:"
for svc in "${ALL_SERVICES[@]}"; do
    ver=$(get_app_version "$svc" 2>/dev/null) || ver="NOT FOUND"
    echo "  $svc: $ver"
done
echo ""

# =============================================================================
# 1. Frontend
# =============================================================================
echo ""
echo "=============================================="
echo "[1/7] Building Frontend"
echo "=============================================="
build_image "frontend" "$GIT_ROOT/frontend" "$GIT_ROOT/frontend/Dockerfile"

# =============================================================================
# 2. Assist
# =============================================================================
echo ""
echo "=============================================="
echo "[2/7] Building Assist"
echo "=============================================="
build_image "assist" "$GIT_ROOT/assist" "$GIT_ROOT/assist/Dockerfile"

# =============================================================================
# 3. Chalice (API)
# =============================================================================
echo ""
echo "=============================================="
echo "[3/7] Building Chalice"
echo "=============================================="
build_image "chalice" "$GIT_ROOT/api" "$GIT_ROOT/api/Dockerfile" \
    --build-arg envarg=default-foss

# =============================================================================
# 4. Alerts
# =============================================================================
echo ""
echo "=============================================="
echo "[4/7] Building Alerts"
echo "=============================================="
build_image "alerts" "$GIT_ROOT/api" "$GIT_ROOT/api/Dockerfile_alerts" \
    --build-arg envarg=default-foss

# =============================================================================
# 5. Sourcemapreader (needs assist/utils copied)
# =============================================================================
echo ""
echo "=============================================="
echo "[5/7] Building Sourcemapreader"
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
echo "[6/7] Building Assist-stats"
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
    # Get the correct version for this service
    version=$(get_app_version "$svc") || {
        FAILED_IMAGES+=("$svc")
        echo "FAILED: $svc (could not determine version)"
        continue
    }

    echo ""
    echo "----------------------------------------------"
    echo "Building backend/$svc (version: $version)"
    echo "----------------------------------------------"

    if docker build -t "${DOCKER_REPO}/${svc}:${version}" \
        --platform "${ARCH}" \
        --build-arg SERVICE_NAME="$svc" \
        "$GIT_ROOT/backend"; then
        BUILT_IMAGES+=("$svc")
        SERVICE_VERSIONS[$svc]=$version
        echo "SUCCESS: $svc:$version"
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
    echo "  - $img:${SERVICE_VERSIONS[$img]}"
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
docker images | grep "${DOCKER_REPO}" | head -20 || echo "No images found matching pattern"

# =============================================================================
# Push to registry
# =============================================================================
if [ "$PUSH_IMAGES" = "true" ]; then
    echo ""
    echo "=============================================="
    echo "Pushing images to registry..."
    echo "=============================================="

    PUSH_FAILED=()
    for img in "${BUILT_IMAGES[@]}"; do
        version="${SERVICE_VERSIONS[$img]}"
        echo "Pushing ${img}:${version}..."
        if docker push "${DOCKER_REPO}/${img}:${version}"; then
            echo "  Pushed: $img:$version"
        else
            PUSH_FAILED+=("$img")
            echo "  FAILED to push: $img:$version"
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
echo ""
echo "Version manifest:"
for img in "${BUILT_IMAGES[@]}"; do
    echo "  ${DOCKER_REPO}/${img}:${SERVICE_VERSIONS[$img]}"
done

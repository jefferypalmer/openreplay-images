# OpenReplay Community Images

Pre-built Docker images for OpenReplay when official images are unavailable.

## How It Works

- **Auto-build**: Checks upstream every 6 hours, auto-builds new releases
- **Manual build**: Trigger any tag via Actions -> Build OpenReplay Images
- **Per-service versioning**: Each service uses its correct version from `Chart.yaml` (not all services share the same version)

## Per-Service Versioning

OpenReplay uses independent versioning for each service. For example, release `v1.24.0` might have:

| Service | Actual Image Tag |
|---------|------------------|
| frontend | v1.24.6 |
| chalice | v1.24.7 |
| alerts | v1.24.3 |
| api | v1.24.2 |
| db | v1.24.1 |
| others | v1.24.0 |

The build script reads each service's version from its `Chart.yaml` file (`appVersion` field) and tags images accordingly.

## Available Images (18 services)

Images are pushed to Docker Hub as `jpgeek/<service>:<version>`

Services built:
- frontend, chalice, alerts, assist, assist-stats, sourcemapreader
- api, assets, canvases, db, ender, heuristics, http, images, integrations, sink, spot, storage

## Usage with OpenReplay Helm Charts

In your OpenReplay `vars.yaml`, change the container registry setting:

```yaml
# Default (official ECR - may be unavailable):
# openReplayContainerRegistry: "public.ecr.aws/p1t3u8a3"

# Use community images instead:
openReplayContainerRegistry: "docker.io/jpgeek"
```

This single setting redirects all OpenReplay services to pull from Docker Hub. The Helm charts automatically use the correct per-service version tags.

## Manual Build

1. Go to **Actions** -> **Build OpenReplay Images**
2. Click **Run workflow**
3. Enter the release tag (e.g., `v1.24.0`)
4. Wait for build to complete

The build will automatically read each service's version from the Chart.yaml files in that release.

## Setup

### Prerequisites

1. Docker Hub account (free tier works)
2. Docker Hub Access Token (Account Settings -> Security -> New Access Token)

### GitHub Secrets Required

In repo Settings -> Secrets and variables -> Actions, add:

| Secret | Description |
|--------|-------------|
| `DOCKERHUB_USERNAME` | Your Docker Hub username |
| `DOCKERHUB_TOKEN` | Docker Hub access token (not password!) |

## Database Images

These should still be available from upstream:

- `ghcr.io/openreplay/postgres:17`
- `ghcr.io/openreplay/kafka:3`
- `ghcr.io/openreplay/minio:2025`
- `ghcr.io/openreplay/valkey:8`

## Contributing

This is a community project. If official images become available again, consider using those instead.

## License

Apache 2.0 - Same as OpenReplay

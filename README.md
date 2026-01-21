# OpenReplay Community Images

Pre-built Docker images for OpenReplay when official images are unavailable.

## How It Works

- **Auto-build**: Checks upstream every 6 hours, auto-builds new releases
- **Manual build**: Trigger any tag via Actions -> Build OpenReplay Images

## Available Images (18 total)

All images are pushed to Docker Hub with naming: `jpgeek/<service>:<tag>`

| Service | Pull Command |
|---------|--------------|
| frontend | `docker pull jpgeek/frontend:v1.24.0` |
| chalice | `docker pull jpgeek/chalice:v1.24.0` |
| alerts | `docker pull jpgeek/alerts:v1.24.0` |
| assist | `docker pull jpgeek/assist:v1.24.0` |
| assist-stats | `docker pull jpgeek/assist-stats:v1.24.0` |
| sourcemapreader | `docker pull jpgeek/sourcemapreader:v1.24.0` |
| api | `docker pull jpgeek/api:v1.24.0` |
| assets | `docker pull jpgeek/assets:v1.24.0` |
| canvases | `docker pull jpgeek/canvases:v1.24.0` |
| db | `docker pull jpgeek/db:v1.24.0` |
| ender | `docker pull jpgeek/ender:v1.24.0` |
| heuristics | `docker pull jpgeek/heuristics:v1.24.0` |
| http | `docker pull jpgeek/http:v1.24.0` |
| images | `docker pull jpgeek/images:v1.24.0` |
| integrations | `docker pull jpgeek/integrations:v1.24.0` |
| sink | `docker pull jpgeek/sink:v1.24.0` |
| spot | `docker pull jpgeek/spot:v1.24.0` |
| storage | `docker pull jpgeek/storage:v1.24.0` |

## Usage with OpenReplay Helm Charts

In your OpenReplay `vars.yaml`, change the container registry setting:

```yaml
# Default (official ECR - may be unavailable):
# openReplayContainerRegistry: "public.ecr.aws/p1t3u8a3"

# Use community images instead:
openReplayContainerRegistry: "docker.io/jpgeek"
```

This single setting redirects all OpenReplay services to pull from Docker Hub.

## Manual Build

1. Go to **Actions** -> **Build OpenReplay Images**
2. Click **Run workflow**
3. Enter the tag (e.g., `v1.24.0`)
4. Wait for build to complete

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

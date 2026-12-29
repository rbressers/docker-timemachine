# Docker Time Machine

A lightweight, Samba based Time Machine server for macOS, optimized for performance and stability. Built on Alpine with its current Samba release.

## Why this image?
* Lightweight: Based on Alpine Linux (~20MB image size).
* Performance: Pre-configured with `vfs_fruit`, `aio`, and `sendfile` for maximum throughput.
* Auto-Discovery: Includes `Avahi` (mDNS) and a custom service profile so your Mac sees a Time Capsule in Finder automatically.
* Configurable: User, Password, Quota, and Server Name via Environment Variables.

## Configuration
See `docker-compose.example.yml` for a complete example.

| Variable | Default | Description |
|---|---|---|
| `TM_PASS` | none, **required** | Password. The container does not start without it. |
| `TM_USER` | `timemachine` | User name |
| `TM_NAME` | `NUC-TimeMachine` | Name shown on the network |
| `TM_QUOTA` | `1000G` | Maximum backup size |
| `TM_HOST_AVAHI` | `false` | Set to `true` with host networking if the host itself runs Avahi (`systemctl is-active avahi-daemon`) |

Use `network_mode: host` so your Mac can find the server automatically.

## Updates
The image is rebuilt and tested every week to include Alpine security updates. `latest` is the newest build; use a date tag such as `20270104` to pin or go back to a specific one.

The container reports `unhealthy` when Samba does not answer or auto-discovery has stopped.

# Reusable SRS Assessment Deployment

This root-level Docker Compose deployment is shared by MediaPipelineLayer Labs.
It uses the official SRS v7.0-b0 beta image, pinned to its immutable
multi-platform digest and configured for Linux/amd64. This is an evaluation
candidate, not an approved or production baseline.

## Requirements

- Docker Engine and Docker Compose.
- A TLS certificate and private key named `server.crt` and `server.key`.
- FFmpeg 9.1 for the existing publisher simulator.
- The default published ports bind to `127.0.0.1`; they are not exposed to the
  LAN. Changing this requires a reachable `SRS_CANDIDATE` and appropriate
  network/firewall controls.

The Compose deployment has one service only: SRS. HLS files use the named
`mpl-lab4-srs-hls` volume. No separate media server, transcoding service, or
publisher container is used.

## Local setup

Run these commands from the repository root:

```powershell
Copy-Item .\infra\srs\.env.example .\infra\srs\.env
New-Item -ItemType Directory -Force .\infra\srs\tls | Out-Null
```

For a disposable local-only certificate, use OpenSSL with Subject Alternative
Names for both loopback forms:

```powershell
openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 30 `
  -keyout .\infra\srs\tls\server.key `
  -out .\infra\srs\tls\server.crt `
  -subj "/CN=localhost" `
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
```

The local certificate is self-signed and must not be used as a production
credential. For deployment, supply a trusted certificate and matching private
key using an external directory. The `tls/` directory and `.env` are ignored by
Git.

Validate the external config and start SRS:

```powershell
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml config
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml run --rm srs -t -c /etc/srs/srs.conf
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml up -d
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml ps
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml logs --tail 100 srs
```

Stop the service with:

```powershell
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml down
```

`down` preserves the HLS volume. Remove it only when intentionally discarding
all generated HLS artifacts:

```powershell
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml down -v
```

## Endpoints and routes

| Purpose | Container endpoint | Default host endpoint |
|---|---|---|
| RTMP ingest | TCP 1935 | `rtmp://localhost:1935/live/<stream>` |
| RTMPS ingest | TCP 1443 | `rtmps://localhost:1443/live/<stream>` |
| SRT ingest | UDP 10080 | `srt://localhost:10080` with a publish stream ID |
| WHIP/WHEP signaling and HTTP API | TCP 1985 | `http://localhost:1985` |
| HLS HTTP delivery | TCP 8080 | `http://localhost:8080/live/<stream>.m3u8` |
| WebRTC media | UDP 8000 | ICE candidate selected by `SRS_CANDIDATE` |

SRS relays SRT to its RTMP source path and enables RTC-to-RTMP and RTMP-to-RTC
conversion. HLS packaging is enabled on the default vhost. This makes HLS
applicable to RTMP/RTMPS, SRT through its RTMP relay, and WHIP through the RTC
to RTMP relay; each route still requires separate end-to-end validation.
WHEP uses the SRS HTTP API and WebRTC UDP media path.

The Docker health check verifies the SRS process and the HTTP API listening
socket in the container network namespace. It is a basic readiness check, not
a protocol-ingestion or media-health test.

## Configuration and security

- `srs.conf` is bind-mounted read-only and remains outside the image.
- The TLS directory is mounted read-only. Never commit private keys or real
  credentials.
- `SRS_BIND_IP` and `SRS_CANDIDATE` default to loopback. For a remote client,
  set both deliberately, ensure the UDP candidate is externally reachable, and
  review firewall exposure before starting the service.
- SRS logs go to container stdout/stderr with Docker JSON log rotation.
- The service has a 1 GiB memory and 2 CPU limit as a controlled assessment
  envelope, not a performance target.
- The project direction for Cloudflare R2 HLS storage and CDN delivery remains
  unimplemented pending credentials and synchronization design/validation.

See [MPL-LAB-004 assessment documentation](../../Labs/MPL-LAB-004-Infra/README.md)
for the test matrix and evidence status.

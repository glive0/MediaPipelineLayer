# MPL-LAB-004 Assessment Methodology

## Test boundary

Use the official SRS image pinned in `infra/srs/compose.yaml`, external
`infra/srs/srs.conf`, existing `publisher/`, canonical media fixtures, and
shared `player/`. The default deployment binds host ports and WebRTC candidate
to `127.0.0.1`. These tests do not represent remote NAT, firewall, public TLS,
R2, or CDN behavior.

Keep the evidence categories distinct:

1. **Image/configuration:** source/tag/digest/platform, SRS runtime version,
   Compose rendering, SRS config parse, mounts, ports, and health.
2. **Publisher/client:** local FFmpeg capability and publisher process result.
3. **SRS ingestion:** SRS-side active stream/session and received media.
4. **Delivery/playback:** HLS playlist and segments or WHEP session/playback
   in the shared player.
5. **Operations:** restart, logs, resource observations, and cleanup.

Do not treat a running publisher process, open port, or valid configuration as
proof of ingestion. Do not copy raw FFmpeg stderr or process listings into
committed evidence; these may contain bearer tokens. Summarize sanitized
diagnostics instead.

## Route matrix

| Route | Publisher config and fixture | Ingest/relay | Delivery checks |
|---|---|---|---|
| RTMP | `publisher/configs/rtmp.json`, Media-01 H.264/AAC | TCP 1935, `live/<stream>` | SRS active stream; HLS; WHEP; shared player |
| RTMPS | `publisher/configs/rtmps.json`, Media-01 H.264/AAC | TCP 1443 with TLS | TLS verification and SRS active stream; HLS; WHEP; shared player |
| SRT | `publisher/configs/srt.json`, Media-01 H.264/AAC | UDP 10080; stream ID selects publish route; SRT-to-RTMP | SRS active stream; HLS; WHEP; shared player |
| WHIP | `publisher/configs/whip.json`, Media-02 H.264/Opus | HTTP API 1985; WebRTC UDP 8000; RTC-to-RTMP relay | WHIP session and media; HLS; WHEP; shared player |

Fixture binaries stay in `media/fixtures/`. Record exact fixture and observed
codecs for every result. Media-01 is H.264/AAC-LC; Media-02 is H.264/Opus.

## Reproducible local checks

From the repository root, validate deployment rendering and SRS config before
starting:

```powershell
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml config
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml run --rm srs -t -c /etc/srs/srs.conf
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml up -d
docker compose --env-file .\infra\srs\.env -f .\infra\srs\compose.yaml ps
Invoke-RestMethod http://127.0.0.1:1985/api/v1/versions
```

Copy a publisher sample to a local temporary config and set the stream name,
host, and corresponding port. For RTMPS, provide the certificate authority for
the test endpoint while keeping peer verification enabled. For SRT, use
`#!::r=live/<stream>,m=publish` as the stream ID. For WHIP, use
`http://127.0.0.1:1985/rtc/v1/whip/?app=live&stream=<stream>` and Media-02.
Do not add real credentials to tracked sample files.

Start the publisher using its documented CLI, then check SRS `/api/v1/streams/`
for the stream and received media before checking delivery. For HLS, request
`http://127.0.0.1:8080/live/<stream>.m3u8`, follow the variant/media-playlist
URI returned by the master playlist, and fetch a listed segment. Preserve any
query parameters (including SRS `hls_ctx`) on the variant and segment requests.
A successful master-playlist response alone does not confirm segment delivery.
For WHEP, use
`http://127.0.0.1:1985/rtc/v1/whep/?app=live&stream=<stream>` in the shared
player, verify connection and decoded media, then disconnect and confirm the
session is released.

### HLS browser playback diagnosis

When HLS fails in the shared player, separately verify the master playlist,
media playlist, and listed segment in browser network tools. Record each HTTP
status, content type, CORS response, and required query string. Then load the
same playlist with the installed hls.js version outside the Video.js adapter
and check `MediaSource.isTypeSupported` for the stream's audio and video
codecs. Distinguish network/manifest failures from MediaSource codec errors;
do not infer a general browser incompatibility from one runtime.

### WHIP teardown timing

Use a unique stream name and confirm SRS reports active publishing before
stopping. Record UTC stop invocation/return times, exit status, and publisher
status. Poll SRS `/api/v1/streams/` at fixed intervals until the stream is
absent, recording the last active and first absent samples. Compare to a
sanitized SRS release event where available. Do not retain or print bearer
tokens, raw FFmpeg stderr, or process listings. A stopped local process does
not prove that a graceful WHIP DELETE occurred; verify the teardown exchange
before attributing delayed cleanup to the client or server.

## Timing, synchronization, stability, and resources

- Measure startup-to-first-HLS-playlist separately from glass-to-glass latency.
- Record playlist target duration and observed segment durations. These values
  are not themselves a glass-to-glass latency measurement.
- Use the canonical synchronization markers and shared-player diagnostics for
  A/V sync observations; do not infer synchronization from codec metadata.
- Record duration, interruptions, reconnects, and teardown for each protocol.
  A short smoke test is not a stability or capacity assessment.
- Capture `docker stats --no-stream` during controlled test intervals. Report
  measured CPU, memory, network, and block I/O without inventing target
  thresholds.
- Record container restart behavior and health before/after restart. Verify
  whether existing stream sessions recover; do not assume they do.

## Known external prerequisites

Production RTMPS needs a trusted certificate and private key. Remote WebRTC
needs a reachable candidate and UDP path. R2/CDN validation requires approved
account/bucket configuration and a defined, observable upload/synchronization
mechanism; do not fabricate credentials or claim this path without those
prerequisites.

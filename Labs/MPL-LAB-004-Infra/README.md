# MPL-LAB-004 - Infra

**Status:** Loopback integration validated; remote and production acceptance
remain pending. SRS v7.0-b0 remains an official beta evaluation candidate, not
the approved project baseline. RTMP, RTMPS, SRT, and WHIP ingestion were
confirmed against the local SRS service. HLS segments were delivered for all
four paths, and WHEP playback was confirmed in the shared player. The HLS
failure is limited to the original Electron 43.8.13 / Chrome 150 runtime,
which lacks AAC MediaSource support; the existing player played Media-01 in
tested Chrome 158 and Edge 158. WHIP publisher stop returns promptly, while
SRS removes the RTC stream after timeout-based cleanup in 31.6–34.7 seconds
across three post-correction repeats. Graceful WHIP session deletion remains
unverified.

## Authoritative Confluence Documentation

- [MPL-LAB-004 — Infrastructure Assessment](https://getopensys.atlassian.net/wiki/spaces/MediaPipel/pages/3211396/MPL-LAB-004+Infrastructure+Assessment)
- [MPL-LAB-004 — Test Register](https://getopensys.atlassian.net/wiki/spaces/MediaPipel/pages/3211335/MPL-LAB-004+Test+Register)

## Objective

Establish a reusable, single-host assessment environment using the existing
publisher, canonical MPL-LAB-001 fixtures, and shared MPL-LAB-002 player. The
environment uses an external SRS configuration and the official
`ossrs/srs:v7.0-b0` image pinned by immutable digest.

This Lab does not approve SRS v7 as a project baseline, create a separate media
server or FFmpeg processing service, introduce Kubernetes, or claim production
readiness. Cloudflare R2 and CDN remain the project direction for HLS delivery;
integration remains pending.

## Architecture

```text
FFmpeg publisher simulator (existing publisher/)
    | RTMP / RTMPS / SRT / WHIP
    v
SRS v7.0-b0 (one Compose service; local ports bound to loopback)
    |-- RTMP/RTMPS -> HLS and WebRTC/WHEP
    |-- SRT -> RTMP relay -> HLS and WebRTC/WHEP
    |-- WHIP -> RTC source; RTC-to-RTMP relay -> HLS
    |-- direct WHEP -> shared Base Player
    `-- HLS over HTTP -> shared Base Player
```

The routes describe the configured intent, not validated interoperability.
Each protocol and applicable output path is tracked separately below and in the
assessment evidence.

## Repository layout

```text
MediaPipelineLayer/
├── infra/srs/                       # Reusable Compose deployment/configuration
├── media/fixtures/                  # Canonical MPL-LAB-001 media; not copied
├── player/                          # Shared MPL-LAB-002 player; unchanged
├── publisher/                       # Existing reusable FFmpeg publisher
└── Labs/MPL-LAB-004-Infra/
    ├── README.md
    ├── assessment/
    ├── evidence/
    └── reports/
```

Deployment instructions and port configuration are in
[`infra/srs/README.md`](../../infra/srs/README.md). The verified image and
RTMPS preflight are recorded in
[`evidence/srs-v7-b0-preflight.md`](evidence/srs-v7-b0-preflight.md).

## Candidate version

| Component | Candidate | Status | Evidence |
|---|---|---|---|
| SRS server | Official `ossrs/srs:v7.0-b0`, release version 7.0.218 | Under Evaluation - Official Beta Release | Image identity, four loopback ingests, HLS segment delivery and WHEP playback verified. Media-01 HLS played in tested Chrome 158 and Edge 158; the tested Electron 43.8.13 / Chrome 150 runtime lacks AAC MediaSource support. Other browser and remote/production validation remain pending. |

The image is pinned in the Compose file to the verified multi-platform digest
`sha256:36c11cac65adac3e392da905d432df6a497e640ad58d177df958bf7e2e96386e`
and `linux/amd64`. The platform-specific Linux/amd64 manifest digest is
`sha256:372f817d21121bc8820ace0a00174502e27bcfa0e8945863a30470179da15640`.
This candidate does not replace the project's existing SRS v6.0-r3 baseline.

## Protocol and playback status

| Ingest | Publisher fixture | Configured path | Current outcome |
|---|---|---|---|
| RTMP | Media-01, H.264/AAC | RTMP source -> HLS and WHEP conversion | SRS reported active ingest; HLS segment downloaded and decoded by FFmpeg. Existing player HLS failed in tested Electron due to AAC MediaSource support; it played the same stream in tested Chrome and Edge. |
| RTMPS | Media-01, H.264/AAC | Native SRS TLS listener -> HLS and WHEP conversion | Peer-verified loopback ingest passed using the local test certificate; HLS segment downloaded. |
| SRT | Media-01, H.264/AAC | SRT-to-RTMP relay -> HLS and WHEP conversion | SRS reported active ingest using the configured stream ID; HLS segment downloaded. |
| WHIP | Media-02, H.264/Opus | RTC source -> WHEP and RTC-to-RTMP/HLS relay | SRS reported active ingest; HLS segment downloaded; WHEP played live in the shared player at 1280x720. |
| HLS | Applicable published routes | SRS HLS output served over HTTP | Master/variant playlists and segments were retrieved for all four ingest routes. The original Electron/Chrome runtime lacks AAC MSE and fails at AAC SourceBuffer creation; the existing Base Player played Media-01 in Chrome 158.0.8127.108 and Edge 158.0.4370.61. FFmpeg decoded a five-second sample. |
| WHEP | WHIP-published local stream | SRS WebRTC playback endpoint | Shared-player session reached live playback with live audio/video tracks; the SRS client count returned to the publisher-only count after disconnect. |
| R2/CDN | HLS objects | Cloudflare direction | Pending account/bucket prerequisites and integration design |

No route is marked validated merely because its SRS configuration is enabled.

## Reuse and operation

1. Read the root deployment guide and create a local `.env` plus TLS
   certificate/key as described in [`infra/srs/README.md`](../../infra/srs/README.md).
2. Start the deployment with Docker Compose.
3. Use a copy of the appropriate `publisher/configs/*.json` sample, setting
   only the local destination and protocol options; do not modify publisher
   source or copy media fixtures.
4. Confirm ingestion at the SRS API/server side, then test the applicable HLS
   and WHEP routes with the existing [`player/`](../../player/) application.
5. Record outcomes by protocol and route in Lab evidence. Keep bearer tokens,
   private keys, raw FFmpeg stderr, and process listings out of committed
   evidence.

On this SRS candidate, the public `.m3u8` URL returns a master playlist that
references a media playlist with an `hls_ctx` query parameter. Follow that
reference, preserve its query parameter when fetching listed segments, and
confirm a segment is delivered; an HTTP 200 master playlist alone is not proof
of playable media.

## Validation and limitations

Read [assessment/methodology.md](assessment/methodology.md) for reproducible
commands and evidence categories, and
[`evidence/local-protocol-validation.md`](evidence/local-protocol-validation.md)
for the observed loopback results. These results confirm local ingestion into
the v7 beta candidate, not production acceptance or replacement of the
project's SRS v6.0-r3 baseline. The HLS playback failure is isolated to AAC
MediaSource support in the tested browser runtime, not the observed
playlist/segment network path. WHIP cleanup timing and investigation limits
are recorded in the evidence; graceful session deletion remains unverified.
Remote ICE/TLS,
external authentication, R2/CDN delivery, stability, A/V synchronization, and
glass-to-glass latency remain unvalidated. The focused follow-up also found
and corrected a Windows culture-sensitive publisher process timestamp parse.
The canonical implementation and test are in [`publisher/`](../../publisher/)
and the owner-level regression record is in [MPL-LAB-003](../MPL-LAB-003-Base-Publisher/evidence/lifecycle-follow-up.md).
Playback compatibility details are linked from the [MPL-LAB-002 evidence](../MPL-LAB-002-Player-Video.js/evidence/browser-compatibility.md).

The test deployment was restarted successfully and returned healthy with
version 7.0.218. A single idle `docker stats` sample is recorded as an
observation only, not a capacity or performance result. The local assessment
container was stopped afterward; its named HLS volume was retained and the
temporary test certificate was removed. The local Docker Engine/Compose
versions differ from the project baseline (29.9.1/5.6.0 installed versus
29.10.1/5.8.1 baseline); host tooling was not upgraded. Loopback-only bindings
do not validate remote ICE/firewall behavior.

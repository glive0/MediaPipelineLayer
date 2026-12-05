# HLS Browser Compatibility Follow-up

**Owner:** MPL-LAB-002 — Base Player
**Integration evidence:** MPL-LAB-004 — Infrastructure
**Observed:** 2026-12-05, local loopback SRS v7.0.218; canonical Media-01 H.264/AAC

## Results

The original failure was recorded in Electron 43.8.13 / Chrome
150.0.7871.250. That runtime reported H.264 MediaSource support, no native
HLS support, and AAC MediaSource unsupported. The existing player failed when
hls.js 1.7.4 attempted to add `audio/mp4;codecs=mp4a.40.2`; standalone hls.js
reproduced the `bufferAddCodecError`, separating the failure from Video.js
integration.

The same Media-01 HLS stream was then played in the existing shared player
using its normal hls.js/MSE adapter:

| Browser/runtime | H.264 MSE | AAC MSE | Native HLS | Outcome |
|---|---:|---:|---:|---|
| Electron 43.8.13 / Chrome 150.0.7871.250 | Yes | No | No | AAC SourceBuffer creation failed (`bufferAddCodecError`) |
| Chrome 158.0.8127.108 | Yes | Yes | No | LIVE; 1280x720; playback advanced past 10 seconds; no media error |
| Edge 158.0.4370.61 | Yes | Yes | No | LIVE; 1280x720; playback advanced past 10 seconds; no media error |

For the successful Chrome and Edge runs, master/variant playlists and TS
segments returned HTTP 200 with expected MIME types and CORS headers; the
`hls_ctx` query was preserved. This supports AAC MediaSource capability in
the original runtime as the cause of the observed failure. The existing
player source was not changed. These results apply only to the exact versions
listed and do not establish Safari, Firefox, other Electron, or general
browser compatibility.

Captured Base Player screenshots are retained in the [Lab-4 evidence folder](../../MPL-LAB-004-Infra/evidence/browser/).

The live stream, network/MIME/CORS details, and investigation limitations are
recorded in [MPL-LAB-004 local protocol evidence](../../MPL-LAB-004-Infra/evidence/local-protocol-validation.md).
The reusable application is at [`player/`](../../../player/); component
dependencies and automated checks remain recorded in this Lab's evidence
inventory.

The consolidated cross-Lab assessment and test tracking are in [MPL-LAB-004 — Infrastructure Assessment](https://getopensys.atlassian.net/wiki/spaces/MediaPipel/pages/3211396/MPL-LAB-004+Infrastructure+Assessment) and its [Test Register](https://getopensys.atlassian.net/wiki/spaces/MediaPipel/pages/3211335/MPL-LAB-004+Test+Register).

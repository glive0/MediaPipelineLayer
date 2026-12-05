# MPL-LAB-003 – Base Publisher

**Status:** Implementation and independent review complete; local SRS ingestion was verified by MPL-LAB-004 against the v7.0-b0 beta candidate. Production/remote integration and graceful WHIP session deletion remain open. Not fully accepted.

## Objective and scope

Provide a standalone, reusable CLI that publishes canonical MediaPipelineLayer media to a configurable SRS destination. FFmpeg is the adapter for RTMP, RTMPS, SRT, and WHIP. The Lab does not provision SRS, change the shared player, duplicate media, or claim a successful remote ingest without confirmation at SRS.

## Architecture and repository layout

The reusable CLI, protocol configurations, implementation guide, and focused local tests are under root-level [`publisher/`](../../publisher/). The CLI reads JSON configuration, validates the requested local FFmpeg protocol/muxer/encoder and media path, builds protocol-specific output options, and manages one FFmpeg process per config file. Session PID state and FFmpeg logs remain in the ignored `publisher\.runtime\` folder. Runtime status is a local process check, not an SRS health check. Lab-4 uses this same canonical publisher implementation and its shared test suite; it does not carry a private publisher patch.

This checkout uses uppercase `Labs/` for the established Lab 1 and Lab 2 paths; Lab 3 follows that convention. Canonical fixtures stay in [`media/`](../../media/), and the existing [`player/`](../../player/) implementation is untouched.

```text
MediaPipelineLayer/
├── media/                                  # Canonical MPL-LAB-001 fixtures
├── player/                                 # Existing shared Video.js player (unchanged)
├── publisher/                              # Reusable implementation and configs
│   ├── configs/
│   ├── tests/
│   └── publisher.ps1
└── Labs/MPL-LAB-003-Base-Publisher/
    ├── README.md                           # Consolidated Lab document
    ├── docs/                                # Reserved; no competing Lab document
    ├── configs/                             # Reserved; canonical samples live in publisher/configs
    ├── tests/                               # Lab-local validation entry point
    └── evidence/                            # Captured local capability and test results
```

## Publisher interface and use

Prerequisites: Windows PowerShell 5.1+, FFmpeg on `PATH` with the required protocol/muxer/codecs, FFprobe for WHIP codec preflight, and a canonical fixture file. From the repository root:

```powershell
# Check local config, media file, protocol and muxer; never connects to SRS.
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action validate -Config .\publisher\configs\rtmp.json

# After editing a local config with the actual SRS destination:
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action start -Config .\publisher\configs\rtmp.json
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action status -Config .\publisher\configs\rtmp.json
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action restart -Config .\publisher\configs\rtmp.json
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action stop -Config .\publisher\configs\rtmp.json
```

The provided protocol-specific sample JSON files are [`publisher/configs/rtmp.json`](../../publisher/configs/rtmp.json), [`publisher/configs/rtmps.json`](../../publisher/configs/rtmps.json), [`publisher/configs/srt.json`](../../publisher/configs/srt.json), and [`publisher/configs/whip.json`](../../publisher/configs/whip.json). They contain only reserved placeholder destinations. Copy a sample to a local, untracked config for real credentials/destinations; the publisher reads media paths relative to repository root. See the [publisher interface guide](../../publisher/README.md) for all config fields and exit codes.

The FFmpeg client receives output URLs (including SRT stream ID/passphrase parameters) as process arguments. Protect local configs and avoid sharing process listings or logs that could contain credentials. RTMPS peer verification defaults to enabled.

## Media fixtures

The publisher reuses:

- Media-01: `media\fixtures\h264-aac\source.mkv` — H.264 video + AAC-LC audio; sample profile for RTMP, RTMPS, and SRT.
- Media-02: `media\fixtures\h264-opus\source.mkv` — H.264 video + Opus audio; may require audio transcoding for RTMP/RTMPS FLV or other destinations that do not accept Opus.

The `.mkv` fixture binaries are intentionally gitignored and are not duplicated or force-added. Fresh-checkout reproduction is documented in [`media/generation/README.md`](../../media/generation/README.md); run `powershell -NoProfile -ExecutionPolicy Bypass -File .\media\generation\generate-media.ps1` from repository root. The generator requires the documented FFmpeg 9.1 Gyan build and checks its encoders, filters, and Windows font before generating both files. Existing local fixture files are not overwritten. Confirm fixture codec/container compatibility for the specific server and muxer; the supplied RTMP/RTMPS FLV and SRT MPEG-TS config samples use H.264/AAC.

## Protocol implementation and capability outcome

| Protocol | Implementation/evaluation | Local outcome | SRS ingest outcome |
|---|---|---|---|
| RTMP | FFmpeg RTMP protocol to FLV muxer; app and stream path/query config | FFmpeg 9.1 advertises RTMP and FLV; config validation and local FLV mux test passed | Loopback ingest confirmed in Lab-4 against SRS v7.0.218; see [integration evidence](../MPL-LAB-004-Infra/evidence/local-protocol-validation.md) |
| RTMPS | FFmpeg RTMPS protocol to FLV; TLS peer verification enabled by default, optional CA file | FFmpeg 9.1 advertises RTMPS and TLS; config validation and local FLV mux test passed | Loopback ingest with peer verification confirmed in Lab-4 against SRS v7.0.218; public TLS remains unvalidated |
| SRT | FFmpeg SRT protocol to MPEG-TS; caller/listener mode, stream ID, latency, encryption config | FFmpeg 9.1 advertises SRT; config validation and local MPEG-TS mux test passed | Loopback ingest confirmed in Lab-4 against SRS v7.0.218; encryption was not enabled |
| WHIP | FFmpeg 9.1 has no `whip` URL protocol, but does provide the separate `whip` output muxer over HTTP(S). Muxer defaults are H.264/Opus; the adapter preflights those codecs and supports bearer authorization and ICE/DTLS handshake timeout settings. | Config/capability and canonical Media-02 codec validation passed | Loopback ingest confirmed in Lab-4 against SRS v7.0.218; forced stop leads to timeout-based SRS cleanup, and graceful DELETE remains unverified |

The [FFmpeg 9.1 WHIP muxer implementation](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavformat/whip.c) uses only the first UDP candidate from the answer and does not expose a custom STUN/TURN server option. ICE-server customization, NAT traversal in the target environment, and live SRS compatibility are limitations still requiring evaluation. The WHIP sample selects canonical Media-02 (H.264/Opus), with reserved endpoint and blank bearer-token placeholders. The GStreamer `whipclientsink` client is not installed; it was not needed because the installed FFmpeg has a usable WHIP muxer. If target ICE requirements cannot be met with FFmpeg's supported options, evaluate GStreamer as an alternative.

## Test approach and actual results

Keep the evidence categories separate:

1. **Implementation/configuration:** validate JSON, media availability, FFmpeg protocol/muxer/encoder capability, and WHIP source codec compatibility.
2. **Local client/muxer:** create short local FLV and MPEG-TS files from Media-01, without opening a network connection. These smoke tests do not test RTMP/RTMPS/SRT handshakes.
3. **Actual SRS ingestion:** Lab-4 provides loopback server-side confirmation against the v7 beta candidate. This does not establish production baseline acceptance or remote endpoint compatibility.

Run the Lab validation entry point:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Labs\MPL-LAB-003-Base-Publisher\tests\run-local-validation.ps1
```

Results and the exact installed client capability output are captured under [`evidence/`](evidence/). The original implementation-run evidence records local capability checks only; the later loopback SRS ingests and playback results are in [Lab-4 integration evidence](../MPL-LAB-004-Infra/evidence/local-protocol-validation.md). The focused process timestamp regression is documented in [lifecycle follow-up evidence](evidence/lifecycle-follow-up.md) and exercised by the shared publisher test suite. See the [independent implementation review](evidence/implementation-review.md) for the original review scope and findings.

## Lifecycle, diagnostics, and limitations

`start`, `stop`, `restart`, and `status` manage a local FFmpeg child process. State timestamps are compared as UTC instants: deserialized `DateTime` values are used directly, and string values use invariant round-trip parsing. The focused regression test verifies status and stop under the Windows `en-IN` culture. FFmpeg stderr is captured as-is in `publisher\.runtime\`; logs are not actively scrubbed for credentials. Startup diagnostics are shown if the client exits during the startup check. `stop` currently uses forceful `Stop-Process` termination, so graceful WHIP DELETE/session cleanup is not guaranteed; Lab-4 observed SRS RTC timeout cleanup 31.6–34.7 seconds after local stop in two controlled repeats. A running process does not prove a successful remote publish; use the SRS-side stream/session view to confirm ingestion. Exit codes distinguish invalid config/capabilities (`2`), unsupported adapter (`3`), and runtime failure (`4`); see the shared publisher guide.

The current CLI targets Windows PowerShell and FFmpeg. FFmpeg WHIP ICE server selection is not configurable, and multi-candidate ICE handling remains limited. No reconnection supervisor, web UI, transcoding pipeline, infrastructure, playback, or performance benchmark is included. Codec/container negotiation remains endpoint-specific and is surfaced by FFmpeg errors.

## Remaining SRS integration

Repeat routes against the approved stable SRS baseline or an authorized remote endpoint when provisioned. Record those results separately from Lab-4's beta-candidate loopback evidence. For WHIP, graceful session deletion and remote ICE reachability remain unverified.

## Reuse by other Labs and agents

Consumers should depend on [`publisher/`](../../publisher/) and its public JSON/CLI contract, not Lab internals:

1. Read [`publisher/README.md`](../../publisher/README.md).
2. Select a canonical fixture path under `media\fixtures\` (or use another valid media file).
3. Copy a protocol sample from `publisher\configs\` to an untracked local JSON config, and set its protocol-specific destination/options.
4. Run `validate`, then `start`/`status`/`stop` as needed.
5. Confirm remote ingestion independently; do not infer it from a running process.

Publisher implementation and lifecycle test ownership remain in root-level [`publisher/`](../../publisher/). Cross-component loopback evidence is in [Lab-4](../MPL-LAB-004-Infra/evidence/local-protocol-validation.md). The Master Recommendation Matrix remains unchanged by this follow-up; its existing tracker status requires separate reconciliation.

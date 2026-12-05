# MPL-LAB-002 — Base Player

**Objective:** Establish a shared, reusable React + Video.js Base-Player that supports HLS and direct SRS WebRTC playback through independent adapters. The player is intended for reuse by all MediaPipelineLayer Labs and as the foundation for future production web-player features.

**Status:** Implementation Completed; live-stream integration and actual Safari validation remain pending.

## Scope

- One React + TypeScript player application and one deployment.
- Video.js 10.8.0 as the shared player framework.
- HLS playback through the Video.js 10 HLS integration.
- Direct WebRTC playback from SRS through a custom WHEP adapter using native `RTCPeerConnection`.
- Explicit playback adapter selection from the supplied playback configuration; do not infer protocol from the URL.
- Shared playback controls and playback diagnostics.
- Browser automation and compatibility assessment.

## Technology and Dependencies

| Component | Implemented version / approach |
|---|---|
| Video.js | 10.8.0 |
| React integration | `@videojs/react@10.8.0` |
| HLS adapter | `@videojs/hlsjs-video@10.8.0` |
| HLS engine | `hls.js@1.7.4` |
| React / ReactDOM | 19.3.1 |
| WebRTC playback | Custom SRS WHEP adapter using native browser `RTCPeerConnection` |
| VHS | Not included; Video.js 10 uses its current HLS adapter architecture |

The HLS adapter is loaded on demand. The implementation also includes optional ICE server configuration, playback diagnostics, and muted-by-default playback.

## Architecture Decisions

1. **Single deployment:** HLS and WebRTC are playback adapters within one shared player application.
2. **HLS:** Use the Video.js 10 React integration and HLS adapter. Do not add VHS / `@videojs/http-streaming` to this Video.js 10 implementation.
3. **WebRTC:** Use SRS WHEP for direct playback. WHIP publishing is not part of the viewer Base-Player.
4. **Media server:** SRS is the exclusive media-server platform for this project.
5. **Publishing simulation:** FFmpeg is the planned simulated publisher for RTMP, RTMPS and SRT ingestion tests. Publisher tests are distinct from player playback.
6. **Canonical media:** Reuse the fixtures established by MPL-LAB-001 under the project-root `media/` directory. Do not duplicate them in Lab 2.
7. **Browser testing:** Use Playwright for Chrome, Edge and Firefox on Windows. Use revyl.ai through the already-configured MCP for actual Safari validation.
8. **Repository placement:** The shared implementation belongs at repository-root `player/`. Lab-specific documentation, assessment, test results and evidence belong under this Lab folder.

## Verification Summary

The implementation report records:
- 9 unit tests passed.
- Lint passed.
- Production build passed.
- 3 Chromium interface tests passed.

The production build reported a lazy HLS chunk of 633.54 kB uncompressed (195.04 kB gzip) and a dependency module-directive warning. These are recorded for follow-up review and do not change the reported build result.

## Outstanding Validation Gates

- No live HLS or WHEP playback was tested because the SRS service was unavailable and no HLS playlist was supplied.
- Actual Safari validation through revyl.ai remains pending until a public HTTPS deployment is available.
- The browser compatibility and media interoperability claims must not be marked fully validated until those tests have been executed and evidence has been recorded.

See [automated checks](assessment/automated-checks.md) and the [final assessment](reports/final-assessment.md).

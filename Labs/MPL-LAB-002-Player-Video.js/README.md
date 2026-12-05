# MPL-LAB-002 - Player Video.js

**Objective:** Prepare a reusable React/TypeScript browser player that can play HLS and SRS WHEP streams through a shared Video.js 10 interface.

**Status:** In Progress. The player implementation and local automated checks are complete. MPL-LAB-004 has since verified local Media-01 HLS playback in Chrome 158 and Edge 158 and WHEP playback against its loopback SRS v7.0-b0 candidate. Safari, remote/production integration, and broader browser support remain pending.

## Scope

- HLS playback through the official Video.js 10 HLS.js adapter, with automatic, native HLS, and hls.js/MSE playback preferences.
- SRS WHEP playback using a native `RTCPeerConnection` adapter, an HTTP SDP exchange, and server-session cleanup.
- Shared responsive player skin, playback controls, connection status, and browser media diagnostics.
- Automated unit and browser-interface tests.
- Reuse the project-root media library as the source for later streaming experiments; do not duplicate media fixtures in this Lab.

## Boundaries

This Lab does not assess or deploy SRS, Docker/infrastructure, RTMP/RTMPS/SRT/WHIP publishing, production encoding profiles, end-to-end latency, or A/V synchronization performance. A valid HLS playlist or a reachable WHEP endpoint is needed for live integration testing; the Lab 1 Matroska fixtures are not directly HLS playlists.

The player defaults to muted playback and does not persist stream URLs or ICE credentials. Remote playback can additionally require a public SRS candidate address, reachable UDP ports, CORS configuration, and ICE/TURN servers.

## Version references

| Component | Version | Role |
|---|---:|---|
| `@videojs/react` | 10.8.0 | React player, live-video skin, native media component |
| `@videojs/hlsjs-video` | 10.8.0 | HLS playback adapter |
| `hls.js` | 1.7.4 | HLS engine dependency, pinned by the lockfile |
| React / React DOM | 19.3.1 | UI framework |
| TypeScript | 7.0.2 | Application type checking |

These are evaluated implementation dependencies, not approved project baselines or production recommendations.

## Evidence and assessment

- [Assessment methodology](assessment/methodology.md)
- [Evidence inventory](evidence/README.md)
- [Final assessment](reports/final-assessment.md)
- [Live HLS browser compatibility evidence](evidence/browser-compatibility.md)
- [Player application](../../player/)

The initial implementation assessment predates live stream availability. The
later MPL-LAB-004 result is linked from the compatibility evidence; it does
not change player source or establish compatibility beyond the exact tested
browser versions.

The Lab remains **In Progress** until the browser tests and live endpoint-dependent checks have been reviewed. No recommendation or project decision is submitted by this implementation.

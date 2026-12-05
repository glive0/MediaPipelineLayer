## 1. Project Objective

MediaPipelineLayer aims to establish a modular and extensible live-media infrastructure that can ingest streams from diverse publishers, support multiple contribution protocols, manage and relay media efficiently, and deliver synchronized audio/video through different playback mechanisms.

The project is driven by independent technical Labs. Each Lab investigates a specific capability, assesses available technologies, and produces its own recommendation and conclusion. Lab recommendations are consolidated in the [Master Recommendation Matrix](https://github.com/glive0/MediaPipelineLayer/blob/main/Master-Recommendation-Matrix.md); approved recommendations drive the implementation plan.

This document and its architecture will evolve as Labs produce evidence and decisions are approved.

## 2. Project Scope

### Source and Publisher Platforms

- Mobile: Android and iOS.
- Web browsers: Chrome, Firefox, Safari, and Edge.
- Desktop: Electron.

### Publishing Protocol Priority

1. WHIP
2. SRT
3. RTMPS
4. RTMP
5. RTSP

### Publisher Libraries and Approaches

| Platform | Technology direction |
|---|---|
| Android | RootEncoder 2.8.2 |
| iOS | HaishinKit.swift 2.3.3 |
| Browsers | Native WebRTC APIs with WHIP |
| Electron | Electron/Chromium native WebRTC support with WHIP |

### Media Server and Relay

- SRS is the selected media-server direction.
- Use an SRS-based relay and distribution architecture.
- Validate Origin and Edge responsibilities.
- No separate FFmpeg processing layer is in the initial architecture.

### Media Distribution

- Cloudflare R2 is the direction for HLS storage.
- Cloudflare CDN is the direction for distribution.
- Validate the R2 synchronization and upload mechanism.

### Encoding Compatibility

- H.264/AVC is the mandatory baseline video codec.
- Final encoding compatibility requirements remain under investigation.
- Evaluate audio codec compatibility, including AAC-LC and Opus.

### Playback Compatibility

- Support HLS playback and direct WebRTC playback.
- Evaluate hls.js and Video.js.
- Assess native browser HLS support and browser compatibility.
- Keep the final player strategy under investigation.

### Decision and Planning Status

| Classification | Current position |
|---|---|
| Recommended baseline | The platform, publisher technology, and protocol priorities listed above are the initial baseline for investigation. |
| Planned architecture | The six logical components in Section 3 describe the initial architecture, not a deployment design. |
| Approved project direction | As specified in this assignment: SRS-based media serving and relay, Cloudflare R2 HLS storage with CDN distribution, H.264/AVC as the mandatory video baseline, and HLS plus direct WebRTC playback. |
| Under investigation | Origin/Edge responsibilities, R2 synchronization, final video and audio compatibility, player choice, browser-native HLS support, and detailed protocol interoperability. |
| Open questions | Authentication and stream lifecycle, protocol-specific SRS capabilities, RTSP/ONVIF integration, scaling and failover, connectivity for direct WebRTC, latency targets, and measurable A/V synchronization criteria. |

These classifications describe project direction and evidence maturity separately. An approved direction is not a claim that implementation or validation is complete.

## 3. Architecture

The initial logical architecture is:

```text
Source and Publisher Layer
  Android | iOS | Web browsers | Electron
                  |
                  v
Protocol Ingestion Layer
  WHIP | SRT | RTMPS | RTMP | RTSP
                  |
                  v
          SRS Media Server
                  |
                  v
       SRS Relay/Distribution
          /               \
         v                 v
Cloudflare R2          Playback and Player Layer
  HLS storage          HLS | Direct WebRTC
         |
         v
  Cloudflare CDN
         |
         v
  HLS playback

Cross-cutting: stream management | authentication | observability |
               audio/video synchronization
```

The logical paths, Origin/Edge responsibilities, and distribution mechanisms remain subject to Lab validation. This is not a detailed deployment design.

## 4. Risks and Mitigation Plan

Statuses below reflect the evidence available when this document was initialized. Partial results from the separate SRS benchmark are not MediaPipelineLayer Lab conclusions; see the [Master Recommendation Matrix](https://github.com/glive0/MediaPipelineLayer/blob/main/Master-Recommendation-Matrix.md).

| Risk | Potential impact | Mitigation approach | Validation requirement | Status |
|---|---|---|---|---|
| Publisher SDK and platform compatibility | Unavailable capture APIs, unstable publishing, or inconsistent behavior across supported devices and browsers. | Validate the stated SDK versions and native/browser publishing paths on representative supported platforms. | Exercise capture, permissions, encoding, network changes, and sustained publishing on Android, iOS, Chrome, Firefox, Safari, Edge, and Electron. | Not validated |
| Protocol interoperability | A publisher or relay may not interoperate with the selected ingestion and playback paths. | Test each protocol independently and document supported media profiles and constraints. | Verify publish, relay, reconnect, and playback for WHIP, SRT, RTMPS, RTMP, and RTSP. | Partial evidence: SRT only in a separate benchmark |
| H.264 and audio codec compatibility | Unsupported profiles, levels, packetization, or audio formats can prevent playback or cause quality and synchronization issues. | Keep H.264/AVC as the baseline and evaluate the required audio formats and profile constraints. | Test supported H.264 profiles and levels plus AAC-LC and Opus end to end on target platforms. | Partial evidence: H.264/AAC-LC tested in a separate benchmark; Opus not tested |
| SRS protocol ingestion and relay limitations | Required protocols or relay behavior may not be supported as expected, blocking the planned flows. | Validate SRS capabilities against each required ingestion and distribution path before finalizing detailed design. | Run protocol-specific publish, relay, recovery, and playback tests; record limitations and version. | Partial evidence: SRT-to-HLS path tested; other paths unvalidated |
| Origin/Edge scaling and failover | Capacity limits or node failures may interrupt streams or increase latency. | Define responsibilities from evidence and evaluate scaling and failover options before deployment design. | Test representative concurrency, failure, recovery, and stream continuity against agreed objectives. | Not validated |
| RTSP/ONVIF integration | Camera discovery, authentication, or RTSP transport differences may prevent reliable ingest. | Investigate target camera requirements and supported RTSP/ONVIF profiles. | Validate representative cameras, transport modes, reconnect behavior, and credentials handling. | Not validated |
| HLS packaging and R2 synchronization | Missing, stale, or delayed playlists and segments may interrupt playback or create inconsistent edge delivery. | Validate packaging behavior and select an observable, recoverable R2 upload/synchronization mechanism. | Verify playlist/segment integrity, ordering, availability, retention, recovery, and CDN access under interruption. | Partial evidence: local SRS HLS tested; R2 not tested |
| Browser player compatibility | Browser-specific HLS, MediaSource, codec, or player behavior may cause playback failures. | Compare hls.js, Video.js, native HLS, and supported browser behavior without relying on a single browser. | Test Chrome, Firefox, Safari, Edge, and Electron with the target media profiles, including sustained playback. | Partial and mixed evidence; Firefox and Safari not tested |
| Direct WebRTC playback connectivity | NAT, firewall, or network conditions may prevent viewers from establishing or maintaining playback. | Evaluate the required connectivity and fallback behavior across representative networks. | Test connection establishment, media continuity, and recovery across restrictive and varied network paths. | Not validated |
| Latency and A/V synchronization | Excessive delay, drift, or discontinuities can degrade live viewing and interaction. | Define measurement methods and targets before comparing architecture options. | Measure glass-to-glass latency and A/V offset over sustained runs using a verified synchronized source. | Not measured; separate benchmark has no validated latency or A/V drift result |
| Stream authentication and security | Unauthorized publishing or viewing, exposed stream credentials, or abuse may compromise streams. | Evaluate publisher and viewer authentication, credential lifecycle, transport security, and access controls. | Test authorized and unauthorized publish/playback, credential rotation, and access enforcement. | Not validated |
| Resource utilization and reliability | Resource exhaustion or component failure may interrupt service or limit capacity. | Instrument the media path and test sustained operation and recovery before setting capacity expectations. | Measure CPU, memory, network, stream continuity, and recovery under agreed representative load. | Partial evidence only; no capacity or long-duration conclusion |

Update this register as Lab evidence becomes available and record resulting decisions in the Master Recommendation Matrix.

## 5. Implementation Direction

Implementation planning will be generated from approved Lab recommendations recorded in the [Master Recommendation Matrix](https://github.com/glive0/MediaPipelineLayer/blob/main/Master-Recommendation-Matrix.md). The plan will evolve as decisions are approved. This document does not establish a detailed schedule or technical task list.

## 6. Technology and Version Baseline

**Baseline reference date: 2026-12-05.** “Latest stable checked” records the newest stable release found in the cited official source on that date; it is not automatically the project baseline. A selected version is not necessarily validated.

| Category | Technology and component purpose | Project baseline version | Latest stable checked | Status | Deployment | Official source | Last verified | Validation and upgrade notes |
|---|---|---|---|---|---|---|---|---|
| Media server | [SRS](https://github.com/ossrs/srs/releases/tag/v6.0-r3) — media server and relay | v6.0-r3 | v6.0-r3 | Approved Baseline | Container service | [SRS release](https://github.com/ossrs/srs/releases/tag/v6.0-r3) | 2026-12-05 | Official stable release verified; project compatibility is not fully validated. Do not use SRS v7 beta or v8 development releases as the production baseline. |
| Media server image | [ossrs/srs](https://hub.docker.com/r/ossrs/srs/tags?name=v6.0-r3) — reproducible SRS image | `ossrs/srs:v6.0-r3`; multi-platform manifest digest `sha256:2da6c730116ab231b6b514521b010828af5b577b3093dfae4186f2ca110fa06f` | v6.0-r3; same digest observed | Approved Baseline | Docker image; pin tag and digest | [Official Docker Hub tag](https://hub.docker.com/r/ossrs/srs/tags?name=v6.0-r3) | 2026-12-05 | Digest is the multi-platform manifest; platform-specific image digests differ. Recheck and record the selected platform digest when deploying. |
| SRT implementation | SRS-bundled libsrt — SRT transport dependency | 1.5.6 | 1.5.7 | Selected | Bundled in SRS image | [SRS v6.0-r3 third-party versions](https://github.com/ossrs/srs/blob/v6.0-r3/trunk/3rdparty/README.md); [libsrt releases](https://github.com/Haivision/srt/releases) | 2026-12-05 | SRS v6.0-r3 lists `srt-1.5.6.tar.gz`; the latest stable libsrt release checked is v1.5.7. Keep the bundled version with SRS unless a compatibility assessment supports changing it. |
| Android publisher | [RootEncoder](https://github.com/pedroSG94/RootEncoder/releases/tag/2.8.2) — native publisher library | 2.8.2 | 2.8.2 | Selected | Android application dependency | [RootEncoder v2.8.2 release](https://github.com/pedroSG94/RootEncoder/releases/tag/2.8.2) | 2026-12-05 | Release version verified; MediaPipelineLayer device and protocol compatibility remain unvalidated. Pin the dependency and assess upgrades in the publisher Lab. |
| Android SRT implementation | [RootEncoder SRT module](https://github.com/pedroSG94/RootEncoder/tree/2.8.2/srt) — SRT publisher transport | Included with RootEncoder 2.8.2; no separate libsrt version | No independent libsrt release | Selected | Android application dependency | [RootEncoder SRT module](https://github.com/pedroSG94/RootEncoder/tree/2.8.2/srt); [module build file](https://github.com/pedroSG94/RootEncoder/blob/2.8.2/srt/build.gradle.kts) | 2026-12-05 | The v2.8.2 SRT module is Kotlin source and declares no external libsrt dependency. Validate its interoperability separately; do not assign it a libsrt version. |
| iOS publisher | [HaishinKit.swift](https://github.com/HaishinKit/HaishinKit.swift/releases/tag/2.3.3) — native publisher library | 2.3.3 | 2.3.3 | Selected | iOS Swift package | [HaishinKit.swift v2.3.3 release](https://github.com/HaishinKit/HaishinKit.swift/releases/tag/2.3.3) | 2026-12-05 | The official release confirms 2.3.3 as latest stable; this matches the prior project direction and supersedes the supplied 2.3.2 “latest” note. Platform compatibility remains unvalidated. |
| iOS SRT implementation | [libsrt-xcframework](https://github.com/HaishinKit/HaishinKit.swift/blob/2.3.3/Package.swift) — HaishinKit SRT dependency | 1.5.7, resolved by HaishinKit.swift 2.3.3 | 1.5.7 | Selected | Swift package dependency | [HaishinKit package manifest](https://github.com/HaishinKit/HaishinKit.swift/blob/2.3.3/Package.swift); [resolved dependencies](https://github.com/HaishinKit/HaishinKit.swift/blob/2.3.3/Package.resolved); [libsrt v1.5.7](https://github.com/Haivision/srt/releases/tag/v1.5.7) | 2026-12-05 | The v2.3.3 package lock resolves libsrt-xcframework 1.5.7. Validate SRT interoperability with the SRS-bundled libsrt 1.5.6 before changing either dependency. |
| Browser publishing | Native WebRTC APIs and WHIP client — browser publisher | Browser-managed; no independent API version | Browser-managed | Selected | Web browser | [W3C WebRTC 1.0 Recommendation](https://www.w3.org/TR/2025/REC-webrtc-20250313/); [WHIP RFC 9725](https://www.rfc-editor.org/rfc/rfc9725.html) | 2026-12-05 | Pin and record browser versions for each compatibility run; there is no project-controlled browser API version. |
| Desktop publisher | [Electron](https://github.com/electron/electron/releases/tag/v45.6.1) — packaged desktop runtime | 45.6.1; bundled Chromium 156.0.8078.129 and Node.js 24.23.0 | 45.6.1 | Selected | Electron application | [Electron v45.6.1 release](https://github.com/electron/electron/releases/tag/v45.6.1); [official release component map](https://releases.electronjs.org/releases.json) | 2026-12-05 | Stable release and bundled component versions verified. Validate the Electron publisher path before treating it as compatible. |
| HLS player | [hls.js](https://github.com/video-dev/hls.js/releases/tag/v1.7.3) — JavaScript HLS playback candidate | 1.7.3 | 1.7.4 | Under Evaluation | Web player dependency | [hls.js v1.7.3](https://github.com/video-dev/hls.js/releases/tag/v1.7.3); [latest checked v1.7.4](https://github.com/video-dev/hls.js/releases/tag/v1.7.4) | 2026-12-05 | Keep 1.7.3 as the evaluation baseline until the playback Lab assesses the newer release; do not select a final player yet. |
| HLS player | [Video.js](https://github.com/videojs/video.js/releases/tag/video.js%4010.7.0) — JavaScript HLS playback candidate | 10.7.0 | 10.8.0 | Under Evaluation | Web player dependency | [Video.js v10.7.0](https://github.com/videojs/video.js/releases/tag/video.js%4010.7.0); [latest checked v10.8.0](https://github.com/videojs/video.js/releases/tag/video.js%4010.8.0) | 2026-12-05 | v10.8.0 was released on the baseline date. Keep the stated candidate for assessment; evaluate the newer release before selecting or upgrading. |
| HLS playback | Native browser HLS — platform playback capability | Browser-managed; no independent library version | Browser-managed | Under Evaluation | Web browser | [HTTP Live Streaming RFC 8216](https://www.rfc-editor.org/rfc/rfc8216.html) | 2026-12-05 | Browser support and media-profile compatibility remain to be tested; record exact browser and OS versions in each run. |
| Container runtime | [Docker Engine](https://docs.docker.com/engine/release-notes/29/) — server-side container runtime | 29.10.1 | 29.10.1 | Approved Baseline | Linux container host; record platform/distribution | [Docker Engine v29 release notes](https://docs.docker.com/engine/release-notes/29/) | 2026-12-05 | Official release notes list v29.10.1 (2026-11-24). Docker Desktop’s bundled Engine may differ from standalone Linux packages; record the actual runtime version at deployment. |
| Orchestration | [Docker Compose](https://github.com/docker/compose/releases/tag/v5.8.1) — single-host orchestration | 5.8.1 | 5.8.1 | Approved Baseline | Single-host service orchestration | [Docker Compose v5.8.1 release](https://github.com/docker/compose/releases/tag/v5.8.1) | 2026-12-05 | Official release verified. Pin the Compose version used for deployment and validate configuration changes before upgrades. |
| Orchestration | [Kubernetes](https://kubernetes.io/docs/concepts/overview/) — cluster orchestration | Not selected | Not applicable | Deferred | Not used in initial deployment | [Kubernetes concepts](https://kubernetes.io/docs/concepts/overview/) | 2026-12-05 | Adoption requires demonstrated scalability, availability, or orchestration needs; no manifests or deployment are part of this baseline. |
| Managed storage | [Cloudflare R2](https://developers.cloudflare.com/r2/api/s3/api/) — HLS object storage | Managed service; no software version | Not applicable | Selected | Cloudflare-managed service | [R2 S3 API compatibility](https://developers.cloudflare.com/r2/api/s3/api/) | 2026-12-05 | Record bucket/account configuration and required S3 API operations; the published compatibility list is feature-specific and can change. Synchronization and upload behavior remain unvalidated. |
| Managed distribution | [Cloudflare CDN](https://developers.cloudflare.com/cache/) — edge distribution | Managed service; no software version | Not applicable | Selected | Cloudflare-managed service | [Cloudflare Cache documentation](https://developers.cloudflare.com/cache/) | 2026-12-05 | Record hostname, TLS, cache rules, TTLs, and purge behavior during deployment; review service configuration and API compatibility rather than inventing a software version. |

The statuses **Approved Baseline** for SRS v6.0-r3, H.264/AVC, Docker Engine 29.10.1, and Docker Compose 5.8.1 reflect the explicit project directions in this assignment. They do not mean the complete MediaPipelineLayer integration has been validated.

## 7. Protocol and Media Standards

Protocol specifications are distinct from the version of an implementation or client library.

| Protocol | Standard / reference | Notes |
|---|---|---|
| WHIP | [RFC 9725](https://www.rfc-editor.org/rfc/rfc9725.html) | Published IETF Standards Track RFC (March 2025). |
| WHEP | [draft-ietf-wish-whep-05](https://datatracker.ietf.org/doc/draft-ietf-wish-whep/) | Active Internet-Draft at baseline date; latest revision shown as 2026-10-12. It is not a finalized RFC. |
| WebRTC | [W3C WebRTC 1.0 Recommendation, 2025-03-13](https://www.w3.org/TR/2025/REC-webrtc-20250313/) | Browser-managed APIs; browser implementation versions must be recorded in compatibility runs. |
| SRT | [SRT protocol Internet-Draft](https://datatracker.ietf.org/doc/draft-sharabayko-srt/) and [Haivision SRT project](https://github.com/Haivision/srt) | The draft is not endorsed by the IETF and has no formal standards-process standing. Track implementation versions separately: SRS-bundled libsrt 1.5.6, HaishinKit libsrt-xcframework 1.5.7, and RootEncoder’s source-included SRT module (no separate libsrt dependency). |
| RTMPS | RTMP over TLS | Require TLS 1.2 minimum; prefer TLS 1.3. References: [TLS 1.2, RFC 5246](https://www.rfc-editor.org/rfc/rfc5246.html) and [TLS 1.3, RFC 8446](https://www.rfc-editor.org/rfc/rfc8446.html). |
| RTMP | Adobe RTMP Specification 1.0 | Compatibility protocol. The official Adobe document URL could not be verified during this baseline check; confirm the source before treating this reference as authoritative. |
| RTSP | [RFC 7826 (RTSP 2.0)](https://www.rfc-editor.org/rfc/rfc7826.html); [RFC 2326 (RTSP 1.0)](https://www.rfc-editor.org/rfc/rfc2326.html) | RFC 7826 obsoletes RFC 2326. Validate actual camera and ONVIF interoperability. |
| HLS | [RFC 8216](https://www.rfc-editor.org/rfc/rfc8216.html) | Informational RFC describing HLS protocol version 7; it is not an Internet Standards Track RFC and does not settle compatibility with every later extension. |

### Encoding Standards

| Media | Standard | Project status |
|---|---|---|
| H.264/AVC | [ITU-T H.264](https://www.itu.int/rec/T-REC-H.264/en) / ISO/IEC 14496-10 | Approved Baseline: mandatory video codec; profile and device compatibility remain under investigation. The ITU page lists H.264 (06/2026) as in force. |
| AAC-LC | [ISO/IEC 14496-3:2019](https://www.iso.org/standard/76383.html) | Under Evaluation: audio compatibility assessment; do not infer support from codec identification alone. |
| Opus | [RFC 6716](https://www.rfc-editor.org/rfc/rfc6716.html) | Under Evaluation: WebRTC audio candidate. |

The following remain under investigation and must not be frozen without Lab evidence: H.264 profile and level; supported resolutions and frame rates; bitrate limits; GOP/keyframe intervals; B-frame compatibility; audio sample rate and channel configurations; protocol compatibility across WHIP, SRT, RTMPS, and RTMP; and HLS/WebRTC playback compatibility.

## 8. Containerization and Deployment Strategy

MediaPipelineLayer will follow a container-first deployment strategy wherever practical.

The initial server-side deployment baseline is Docker Engine 29.10.1 with Docker Compose 5.8.1 for single-host orchestration. Use version-pinned container images and immutable image digests; the SRS v6.0-r3 image digest observed on 2026-12-05 is recorded in Section 6. Recheck the digest and record the target platform at deployment.

Containerized services must use persistent storage with explicit volume management, health checks and restart policies, externalized configuration and secrets, and defined resource limits and network controls. SRS and supporting server-side services should run in containers wherever practical.

Exceptions are Android and iOS publisher applications (native applications), browser publishing and playback (browser-managed), Electron (packaged desktop application), and Cloudflare R2/CDN (managed services).

Kubernetes is not mandatory for the initial architecture and remains deferred. Adoption requires a demonstrated scalability, availability, or orchestration requirement. This documentation update does not add Kubernetes manifests or change any running service.

## 9. Version and Upgrade Management Policy

1. Record exact versions for all selected technologies and dependencies.
2. Record the official release or documentation source used to verify each entry.
3. Record the baseline reference date.
4. Distinguish project baseline, latest stable checked, validated version, and selection status.
5. Pin production dependencies and container images; use an immutable image digest as well as a readable tag.
6. Do not automatically upgrade to a newer major or minor release.
7. Require compatibility and regression validation for patch upgrades.
8. Require an impact assessment for major/minor upgrades and a dedicated Lab when needed.
9. Preserve previous baseline versions and upgrade history.
10. Update this document only after a version change has been reviewed and approved.

Every baseline entry records the technology and purpose, project baseline version, latest stable version checked, validation and selection status, official source, last verified date, deployment form, and upgrade notes. For managed services, record service configuration, relevant API compatibility, and review date instead of a software version.

### Status Definitions

| Status | Meaning |
|---|---|
| Proposed | Candidate not yet selected. |
| Selected | Chosen for the project or evaluation, but not necessarily validated or approved as a production baseline. |
| Under Evaluation | Compatibility or suitability assessment is in progress. |
| Validated | Supporting project evidence demonstrates the stated compatibility or behavior. |
| Approved Baseline | Explicitly approved project baseline; does not by itself claim every deployment scenario is validated. |
| Deferred | Intentionally not selected for the initial architecture. |
| Deprecated | No longer recommended for new use. |
| Superseded | Replaced by a later approved baseline; retain the earlier version in history. |


## 10. Shared Base-Player — MPL-LAB-002

MPL-LAB-002 establishes a shared, reusable web Base-Player at the repository root under `player/`. The player is implemented with React and TypeScript using Video.js 10.8.0. It is a common foundation for all MediaPipelineLayer Labs and a starting point for future production web-player features; it is not the complete production application.

### Architecture

- **Single deployment:** One player application selects a playback adapter from an explicit playback configuration supplied by the caller. It must not infer the protocol from a URL.
- **HLS:** Use `@videojs/react`, `@videojs/hlsjs-video`, and the selected compatible hls.js dependency. The implementation does not include VHS / `@videojs/http-streaming`.
- **Direct WebRTC playback:** Use a separate SRS WHEP adapter based on the browser's native `RTCPeerConnection` API. The adapter owns WHEP signaling, ICE/peer connection lifecycle, media attachment, diagnostics, and cleanup.
- **Publisher separation:** WHIP publishing is not part of the viewer Base-Player. Current controlled lab publishing uses FFmpeg into SRS for RTMP, RTMPS, and SRT. RootEncoder and browser WHIP publishing are outside this simulated-publisher scope unless a future Lab explicitly adds them.
- **Media server:** SRS is the exclusive media-server platform for this project direction.
- **Test media:** Reuse the canonical fixtures established by MPL-LAB-001 under the project-root `media/` directory; do not duplicate them in Lab folders.
- **Testing:** Playwright provides browser automation for Chrome, Edge, and Firefox on Windows. Actual Safari validation is performed through revyl.ai using the already-configured MCP; Playwright WebKit is not considered equivalent to real Safari.

### Implementation and validation status

The implementation report records 9 unit tests, lint, production build, and 3 Chromium interface tests passing. The HLS adapter is loaded on demand. The build report identifies a 633.54 kB uncompressed (195.04 kB gzip) lazy HLS chunk and a dependency module-directive warning; these are recorded as follow-up optimization/inspection items.

Live SRS playback has not yet been tested because the SRS service was unavailable and no HLS playlist was supplied. Real Safari/Revyl validation remains pending until a public HTTPS deployment is available. These are explicit outstanding integration gates and must not be represented as passed. Implementation completion is distinct from complete live-stream and cross-browser validation.

### Repository organization

- Shared player implementation: `/player`.
- Shared browser automation utilities: `/tools/browser-test-harness`.
- Canonical media fixtures: `/media`.
- Lab-specific documentation, assessments, test results, and evidence: `/Labs/MPL-LAB-xxx/`, including `/Labs/MPL-LAB-002-Base-Player/`.

See the [Master Recommendation Matrix](https://github.com/glive0/MediaPipelineLayer/blob/main/Master-Recommendation-Matrix.md) for the Lab tracker and recommendation status.

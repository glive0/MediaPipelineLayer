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

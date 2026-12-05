## 1. Purpose

Each Lab independently assesses a specific MediaPipelineLayer capability and produces its own recommendation and conclusion. The [Master Project Document](https://github.com/glive0/MediaPipelineLayer/blob/main/Master-Project-Document.md), including its Technology and Version Baseline, defines the project direction; this matrix consolidates Lab recommendations so the complete architecture can be evaluated and an implementation plan derived.

This document will evolve as Labs progress and decisions are approved. It records evidence and decisions, not unverified assumptions.

## 2. Lab Tracker

| Lab ID | Lab Name | Objective | Status | Documentation |
|---|---|---|---|---|
| MPL-LAB-001 | Base Media | Establish a standardized, reusable and validated media asset library for all MediaPipelineLayer Labs. | Assessment Completed | [GitHub folder](https://github.com/glive0/MediaPipelineLayer/tree/main/Labs/MPL-LAB-001-Base-Media) |
| MPL-LAB-002 | Base Player | Establish a shared React + Video.js player with HLS and SRS WHEP playback adapters, diagnostics, and browser automation for reuse by all Labs and as the foundation for future production features. | Completed — implementation and automated checks; live-stream and Safari validation pending | Shared source location: repository-root `player/` (source sync pending) · [Lab 2 documentation](https://github.com/glive0/MediaPipelineLayer/tree/main/Labs/MPL-LAB-002-Base-Player) |

MPL-LAB-001 and MPL-LAB-002 are the registered MediaPipelineLayer Labs.

Use the status values **Proposed**, **In Progress**, **Assessment Completed**, **Recommendation Submitted**, **Under Review**, **Completed**, or **Archived**. Assign IDs sequentially in the form `MPL-LAB-001`, `MPL-LAB-002`, and so on. Link each Lab's Confluence page and GitHub folder when those locations are available.

**MPL-LAB-002 completion interpretation:** The shared player implementation and reported automated checks are complete. The implementation report records 9 unit tests, lint, production build, and 3 Chromium interface tests passing. Live HLS/WHEP stream playback has not yet been verified because the SRS service was unavailable and no HLS playlist was supplied. Actual Safari validation through revyl.ai remains pending until the player is deployed to a public HTTPS endpoint. The Lab is marked Completed for its implementation deliverable, not as evidence that those outstanding integration/browser validations passed. Any final assessment must preserve these limitations.

## 3. Master Recommendation Matrix

| Lab ID | Technology / Component | Assessment Area | Version Evaluated by Lab | Recommended Version | Version Compatibility Findings | Recommendation | Outcome | Rationale | Implementation Impact | Decision Status | Upgrade or Migration Implications | Related Lab Reference |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| MPL-LAB-002 | Shared Base-Player | React integration, HLS playback, SRS WHEP playback, diagnostics, browser automation | Video.js 10.8.0; @videojs/react 10.8.0; @videojs/hlsjs-video 10.8.0; hls.js 1.7.4; React/ReactDOM 19.3.1 | Video.js 10.8.0 architecture with the official React integration and HLS adapter; separate custom SRS WHEP adapter | Automated checks reported passing: 9 unit tests, lint, production build, and 3 Chromium interface tests. HLS adapter is loaded on demand. No live SRS stream test or real Safari/Revyl test has yet passed. Build reports a 633.54 kB uncompressed / 195.04 kB gzip lazy HLS chunk and a dependency module-directive warning. | Adopt the implemented Video.js 10 architecture as the shared Base-Player foundation, subject to the outstanding live-stream and Safari validation gates | Conditionally Accepted | One shared React player deployment supports protocol-specific adapters without mixing HLS and WebRTC implementation details. Video.js 10 uses its current React/HLS integration; VHS is not included because the Video.js 10 architecture uses `@videojs/hlsjs-video`. | Shared implementation at repository-root `player/`; HLS through `@videojs/hlsjs-video`; direct WebRTC through SRS WHEP and native `RTCPeerConnection`; common controls and diagnostics. WHIP publishing remains outside the viewer player. | Under Review | Reassess bundle size and the dependency module-directive warning. Preserve the Video.js 10 package compatibility set; do not introduce VHS or downgrade to Video.js 8 without a separate compatibility decision. Complete live SRS playback and real Safari validation before treating cross-browser/media integration as validated. | [MPL-LAB-002](https://github.com/glive0/MediaPipelineLayer/tree/main/Labs/MPL-LAB-002-Base-Player) · [Player](https://github.com/glive0/MediaPipelineLayer/tree/main/player) |

MPL-LAB-002 has submitted the conditional recommendation recorded above. It remains under review until live SRS HLS/WHEP playback and actual Safari validation are completed. No other Lab recommendations have been submitted. No version recommendation or compatibility finding is inferred from the project baseline or upstream release notes. Populate these fields only when a Lab submits evidence or an explicitly approved project decision is recorded. Link the related Lab by its `MPL-LAB-*` ID and its Confluence page or GitHub folder when those locations are available; do not copy the full technology baseline into this matrix.

Allowed Outcome values: **Accepted**, **Conditionally Accepted**, **Rejected**, or **Inconclusive**.

Allowed Decision Status values: **Proposed**, **Under Review**, **Approved**, or **Superseded**.

## 4. Existing Investigations

The following related investigation exists outside the MediaPipelineLayer workspace. It has not been registered as a MediaPipelineLayer Lab and has no `MPL-LAB-*` ID; it is not an approved recommendation.

### SRS Local Streaming Benchmark

- **Scope:** SRT publishing to SRS, HLS packaging, and browser playback with Video.js.
- **Initial validation:** A short H.264/AAC-LC SRT-to-HLS run played in Chrome and Edge, and publisher restart was observed. The VS Code integrated browser failed in a separate AAC/MPEG-TS playback test.
- **Ongoing evaluation:** A separate 30-minute test report records a Chrome video decode failure at 4 minutes 29 seconds. The run did not establish stable 30-minute playback, quantitative latency, or A/V drift; no architecture or configuration recommendation was made.
- **Local evidence:** `D:\\OpalLive\\srs_benchmark\\README.md`, `D:\\OpalLive\\srs_benchmark\\benchmarks\\reports\\initial-validation-report.md`, and `D:\\OpalLive\\srs_benchmark\\labs\\Lab-2-SRS-30-Minute-Streaming-Latency-AV-Sync.md`.
- **External locations:** The local report names a Confluence space and GitHub repository, but neither location could be verified as accessible during setup. Do not treat those references as published links until verified.

These findings are useful context for the risks in the Master Project Document, but they do not establish an MPL Lab recommendation or an approved architecture decision.

## 5. Implementation Plan

The MPL-LAB-002 implementation establishes the shared player foundation. Future production player features and additional protocol adapters must build on the shared `/player` implementation rather than create lab-specific player forks. Lab-specific assessment reports, evidence, and test results remain under `/Labs/MPL-LAB-xxx/`.

Approved recommendations in this matrix will be translated into the MediaPipelineLayer implementation plan. The plan will be derived from the matrix and evolve as decisions are approved. This document does not define detailed implementation tasks.

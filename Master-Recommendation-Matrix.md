## 1. Purpose

Each Lab independently assesses a specific MediaPipelineLayer capability and produces its own recommendation and conclusion. The [Master Project Document](https://github.com/glive0/MediaPipelineLayer/blob/main/Master-Project-Document.md), including its Technology and Version Baseline, defines the project direction; this matrix consolidates Lab recommendations so the complete architecture can be evaluated and an implementation plan derived.

This document will evolve as Labs progress and decisions are approved. It records evidence and decisions, not unverified assumptions.

## 2. Lab Tracker

| Lab ID | Lab Name | Objective | Status | Documentation |
|---|---|---|---|---|
| MPL-LAB-001 | Base Media | Establish a standardized, reusable and validated media asset library for all MediaPipelineLayer Labs. | Completed | [GitHub folder](https://github.com/glive0/MediaPipelineLayer/tree/main/Labs/MPL-LAB-001-Base-Media) |
| MPL-LAB-002 | Player Video.js | Build a reusable browser player for HLS and SRS WHEP playback and assess its integration behavior. | Under Review | [GitHub folder](https://github.com/glive0/MediaPipelineLayer/tree/main/Labs/MPL-LAB-002-Player-Video.js) |
| MPL-LAB-003 | Base Publisher | Provide a reusable, protocol-independent publisher for configurable SRS streams using canonical media fixtures. | Implementation Complete – SRS Integration Validation Pending | [Confluence Lab documentation](https://getopensys.atlassian.net/wiki/spaces/MediaPipel/pages/3145817/MPL-LAB-003+Base+Publisher) · [GitHub folder](https://github.com/glive0/MediaPipelineLayer/tree/main/Labs/MPL-LAB-003-Base-Publisher) |

MPL-LAB-001 is complete; canonical media fixtures and validation evidence are established. MPL-LAB-002 is under review: Video.js 10.8.0 is implemented, while live SRS HLS/WHEP playback and actual Safari validation remain pending. MPL-LAB-003 implementation is complete; SRS integration validation is pending. Local capability/configuration checks for RTMP, RTMPS, SRT, and WHIP passed, as did local FLV/MPEG-TS smoke tests. Actual SRS ingestion for all four protocols remains pending; live publishing process lifecycle and graceful WHIP session cleanup are unverified. FFmpeg runtime stderr and process listings are sensitive because bearer-token redaction is incomplete. No final Lab 3 publisher recommendation is based on local validation alone.

Use the status values **Proposed**, **In Progress**, **Assessment Completed**, **Recommendation Submitted**, **Under Review**, **Completed**, **Implementation Complete – SRS Integration Validation Pending**, or **Archived**. Assign IDs sequentially in the form `MPL-LAB-001`, `MPL-LAB-002`, and so on. Link each Lab's Confluence page and GitHub folder when those locations are available.

## 3. Master Recommendation Matrix

| Lab ID | Technology / Component | Assessment Area | Version Evaluated by Lab | Recommended Version | Version Compatibility Findings | Recommendation | Outcome | Rationale | Implementation Impact | Decision Status | Upgrade or Migration Implications | Related Lab Reference |
|---|---|---|---|---|---|---|---|---|---|---|---|---|

No Lab recommendations have been submitted, and no matrix decision rows are approved at initialization. No version recommendation or compatibility finding is inferred from the project baseline or upstream release notes. Populate these fields only when a Lab submits evidence or an explicitly approved project decision is recorded. Link the related Lab by its `MPL-LAB-*` ID and its Confluence page or GitHub folder when available; do not copy the full technology baseline into this matrix.

Allowed Outcome values: **Accepted**, **Conditionally Accepted**, **Rejected**, or **Inconclusive**.

Allowed Decision Status values: **Proposed**, **Under Review**, **Approved**, or **Superseded**.

## 4. Existing Investigations

The following related investigation exists outside the MediaPipelineLayer workspace. It has not been registered as a MediaPipelineLayer Lab and has no `MPL-LAB-*` ID; it is not an approved recommendation.

### SRS Local Streaming Benchmark

- **Scope:** SRT publishing to SRS, HLS packaging, and browser playback with Video.js.
- **Initial validation:** A short H.264/AAC-LC SRT-to-HLS run played in Chrome and Edge, and publisher restart was observed. The VS Code integrated browser failed in a separate AAC/MPEG-TS playback test.
- **Ongoing evaluation:** A separate 30-minute test report records a Chrome video decode failure at 4 minutes 29 seconds. The run did not establish stable 30-minute playback, quantitative latency, or A/V drift; no architecture or configuration recommendation was made.
- **Local evidence:** `D:\OpalLive\srs_benchmark\README.md`, `D:\OpalLive\srs_benchmark\benchmarks\reports\initial-validation-report.md`, and `D:\OpalLive\srs_benchmark\labs\Lab-2-SRS-30-Minute-Streaming-Latency-AV-Sync.md`.
- **External locations:** The local report names a Confluence space and GitHub repository, but neither location could be verified as accessible during setup. Do not treat those references as published links until verified.

These findings are useful context for the risks in the Master Project Document, but they do not establish an MPL Lab recommendation or an approved architecture decision.

## 5. Implementation Plan

Approved recommendations in this matrix will be translated into the MediaPipelineLayer implementation plan. The plan will be derived from the matrix and evolve as decisions are approved. This document does not define detailed implementation tasks.

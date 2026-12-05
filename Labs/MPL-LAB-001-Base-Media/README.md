# MPL-LAB-001 — Base Media

**Objective:** Establish a standardized, reusable, validated synthetic media asset library for all MediaPipelineLayer Labs.

**Status:** Assessment Completed (awaiting review).

**Scope:** Generate and validate Media-01 (H.264 + AAC-LC) and Media-02 (H.264 + Opus), document their reproducibility and synchronization markers, and publish the reusable metadata and evidence. The media itself is stored only under the project-root `media/` directory.

## Scope Boundaries

This Lab does not assess SRS, containers, playback libraries, browser behavior, publishing protocols, latency, or end-to-end A/V performance. The fixture-only H.264 High Profile/Level 3.1 setting does not resolve the project's production profile/level decision. No architecture recommendation or approved project decision is made here.

## Specification and Evidence

Both fixtures target 1800 seconds, 1280x720, constant 30 FPS, H.264/AVC at approximately 2.5 Mbps, a two-second GOP, zero B-frames, 48 kHz stereo audio at a 128 kbps target, and Matroska. Media-01 uses AAC-LC; Media-02 uses Opus. Exact measured values, hashes, and validation status are in the fixture metadata and [validation report](../../media/validation/validation-report.md).

Read [assessment/methodology.md](assessment/methodology.md) for controlled generation and verification methods. Evidence files under `evidence/` record the exact FFmpeg build, capabilities, commands, FFprobe metadata, and checksums. The final conclusion is in `reports/final-assessment.md`.

Future Labs should reuse `media/fixtures/` and must not duplicate the large media files in Lab folders.

Codec compatibility for a downstream playback runtime is separate from
fixture validity. Lab-4 played Media-01 H.264/AAC HLS in the tested Chrome and
Edge versions, while its original Electron/Chrome runtime lacked AAC
MediaSource support. See the [shared media playback note](../../media/README.md#playback-compatibility-note)
and [Lab-4 evidence](../MPL-LAB-004-Infra/evidence/local-protocol-validation.md).

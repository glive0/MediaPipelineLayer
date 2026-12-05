# Shared Media Library

This is the canonical project-root media library. Future Labs should reuse these fixtures rather than generate duplicates unless their assessment requires different source characteristics.

## Fixtures

| Fixture | Video | Audio | Container | Status |
|---|---|---|---|---|
| Media-01 | H.264/AVC, 1280x720, 30 FPS, approximately 2.5 Mbps, 2-second GOP, zero B-frames | AAC-LC, 48 kHz stereo, 128 kbps target | Matroska | See `fixtures/h264-aac/metadata.json` |
| Media-02 | Identical H.264 video stream to Media-01 | Opus, 48 kHz stereo, 128 kbps target | Matroska | See `fixtures/h264-opus/metadata.json` |

Both fixtures are deterministic synthetic content with a visible elapsed timer, moving `testsrc2` pattern, and synchronization markers every 10 seconds. A white `SYNC n` video band and a 1200 Hz audio marker begin at the same timestamps; a continuous 440 Hz signal identifies the audio track. Marker details and validation limits are recorded in the MPL-LAB-001 documentation.

The encoded High Profile/Level 3.1 setting is specific to these test fixtures; it does not resolve or change the project's production H.264 profile decision.

## Playback Compatibility Note

Fixture validation establishes media generation and codec/container properties;
it does not guarantee playback in every browser runtime. MPL-LAB-004 confirmed
Media-01 H.264/AAC HLS playback in the shared Base Player in Chrome
158.0.8127.108 and Edge 158.0.4370.61, where H.264 and AAC MediaSource
support were present. Electron 43.8.13 / Chrome 150.0.7871.250 did not report
AAC MediaSource support and failed when hls.js attempted to add the AAC source
buffer. This is a tested runtime compatibility limitation, not a defect in the
Media-01 fixture. See the [Lab-4 evidence](../Labs/MPL-LAB-004-Infra/evidence/local-protocol-validation.md)
and [Base Player compatibility record](../Labs/MPL-LAB-002-Player-Video.js/evidence/browser-compatibility.md).

## Regeneration and Validation

Use the existing FFmpeg 9.1 Gyan build. The generation script checks the exact build, required encoders, filters, and Windows font before encoding; it fails explicitly if any requirement is unavailable.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\media\generation\generate-media.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\media\validation\validate-media.ps1
```

Generated `.mkv` files are intentionally ignored by Git. Commit scripts, fixture metadata, checksums, and reports. Do not copy fixture files into individual Lab folders.

# Fixture Generation

`generate-media.ps1` creates the two 30-minute shared fixtures under `media/fixtures/`. It discovers FFmpeg and FFprobe from `PATH`, requires `9.1-full_build-www.gyan.dev`, verifies both executables belong to the same installation, and checks for `libx264`, `aac`, `libopus`, `testsrc2`, `drawtext`, `drawbox`, `sine`, `volume`, and `amix`. It uses the existing Windows Consolas font and does not install or substitute tools or encoders.

The script encodes the H.264 video once with `libx264`, then stream-copies that video into Media-02 while encoding its Opus audio. This keeps the video packet payload identical across the two fixtures. It refuses to overwrite existing outputs; inspect and move existing fixtures before a deliberate regeneration.

## Reproducible Fixture Parameters

- Source video: FFmpeg `testsrc2`, 1280x720 at 30 FPS, 1800 seconds.
- Overlay: elapsed `HH:MM:SS.mmm` timer; a white lower band displaying `SYNC n` for 0.25 seconds at 0, 10, 20, ... seconds.
- Video encode: H.264 High Profile, Level 3.1, `yuv420p`, `libx264` `veryfast`, target 2500 kbps, GOP/keyint 60 frames, scene-cut keyframes disabled, B-frames 0, closed GOP.
- Audio source: continuous 440 Hz sine at gain 0.2 plus a 1200 Hz sine at gain 0.65 for 0.25 seconds every 10 seconds. Both are mixed and output as stereo at 48 kHz.
- Media-01 audio: native FFmpeg AAC encoder, `aac_low` (AAC-LC), 128 kbps target.
- Media-02 audio: `libopus`, 20 ms frames, CBR, 128 kbps target.
- Container: Matroska.

The video profile and level are fixture-only choices, not production encoding decisions. Actual commands, FFmpeg build/configuration, and generation logs are saved under `Labs/MPL-LAB-001-Base-Media/evidence/`.

The decoded media content is deterministic with this build and command. Container metadata/timestamps and encoded bytes may vary if the FFmpeg build or muxer changes; always rerun validation and retain the generated checksums.

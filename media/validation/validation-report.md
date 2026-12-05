# Media Fixture Validation Report

**Overall status:** Validated

**Validated at:** 2026-12-05T15:04:19.7845962+05:30

**FFmpeg:** 9.1-full_build-www.gyan.dev

**Marker method:** visible band sampled once per second; decoded 8 kHz mono audio measured in 100 ms RMS windows. The marker timing tolerance is 150 ms.

| Fixture | File | Size (bytes) | SHA-256 | Duration (s) | Video (measured payload bitrate) | Audio (measured payload bitrate) | Audio markers | Max A/V offset |
|---|---|---:|---|---:|---|---|---:|---:|
| Media-01 | media/fixtures/h264-aac/source.mkv | 592438453 | 12a1e8f5c8f567df3c5a8fc0e866d1a31b6e1868ea9f942732473403d5524ee8 | 1800.021 | H.264 High/31, 2500.62 kbps | aac LC, 127.94 kbps | 180 | 0s |
| Media-02 | media/fixtures/h264-opus/source.mkv | 592491232 | e8e3d717566d815a0c18123ad1c32cf519c7c97d0bf014bda85aefcfb5b20285 | 1800.008 | H.264 High/31, 2500.63 kbps | opus , 128 kbps | 180 | 0s |

## Validation Checks

| Fixture | Check | Result | Actual | Expected |
|---|---|---|---|---|
| Media-01 | Container duration >= 1800 seconds | PASS | 1800.021s | >= 1800s |
| Media-01 | Matroska container | PASS | matroska,webm | matroska |
| Media-01 | Video codec | PASS | h264 | h264 |
| Media-01 | Video profile and level | PASS | High, level 31 | High, Level 3.1 (fixture-only) |
| Media-01 | Resolution and pixel format | PASS | 1280x720, yuv420p | 1280x720, yuv420p |
| Media-01 | Reported frame rates | PASS | r=30/1, avg=30/1 | 30/1 for both |
| Media-01 | Video B-frames | PASS | 0 | 0 |
| Media-01 | Decoded frame count | PASS | 54000 | 54000 |
| Media-01 | Constant 30 FPS timestamps | PASS | max interval error 0.000667s | max error <= 0.0011s |
| Media-01 | Two-second GOP/keyframe spacing | PASS | 900 keyframes; max interval error 0.000000s | keyframe at start and every 2s |
| Media-01 | Video payload bitrate | PASS | 2500.62 kbps | 2125-2875 kbps around 2500 kbps target |
| Media-01 | Audio codec/profile | PASS | aac, LC | aac, LC |
| Media-01 | Audio sample rate/channels/layout | PASS | 48000 Hz, 2 channels, stereo | 48000 Hz, stereo |
| Media-01 | Decoded audio duration | PASS | 18000 x 100 ms windows | 18000-18001 windows |
| Media-01 | Audio payload bitrate | PASS | 127.94 kbps | 110-145 kbps around 128 kbps target |
| Media-01 | Visual marker count and timing | PASS | 1800 samples; 180 visible markers | 180 visible markers at 0, 10, ... 1790 seconds |
| Media-01 | Audio marker count and timing | PASS | 180 decoded markers; baseline RMS 409.51 | 180 markers |
| Media-01 | Audio/video marker alignment | PASS | max measured offset 0.000s | <= 0.150s |
| Media-01 | Full-stream decode | PASS | FFmpeg exit 0; log bytes 0 | exit 0 with no decoder errors |
| Media-02 | Container duration >= 1800 seconds | PASS | 1800.008s | >= 1800s |
| Media-02 | Matroska container | PASS | matroska,webm | matroska |
| Media-02 | Video codec | PASS | h264 | h264 |
| Media-02 | Video profile and level | PASS | High, level 31 | High, Level 3.1 (fixture-only) |
| Media-02 | Resolution and pixel format | PASS | 1280x720, yuv420p | 1280x720, yuv420p |
| Media-02 | Reported frame rates | PASS | r=30/1, avg=30/1 | 30/1 for both |
| Media-02 | Video B-frames | PASS | 0 | 0 |
| Media-02 | Decoded frame count | PASS | 54000 | 54000 |
| Media-02 | Constant 30 FPS timestamps | PASS | max interval error 0.000667s | max error <= 0.0011s |
| Media-02 | Two-second GOP/keyframe spacing | PASS | 900 keyframes; max interval error 0.000000s | keyframe at start and every 2s |
| Media-02 | Video payload bitrate | PASS | 2500.63 kbps | 2125-2875 kbps around 2500 kbps target |
| Media-02 | Audio codec/profile | PASS | opus,  | opus,  |
| Media-02 | Audio sample rate/channels/layout | PASS | 48000 Hz, 2 channels, stereo | 48000 Hz, stereo |
| Media-02 | Decoded audio duration | PASS | 18000 x 100 ms windows | 18000-18001 windows |
| Media-02 | Audio payload bitrate | PASS | 128.00 kbps | 110-145 kbps around 128 kbps target |
| Media-02 | Visual marker count and timing | PASS | 1800 samples; 180 visible markers | 180 visible markers at 0, 10, ... 1790 seconds |
| Media-02 | Audio marker count and timing | PASS | 180 decoded markers; baseline RMS 410.38 | 180 markers |
| Media-02 | Audio/video marker alignment | PASS | max measured offset 0.000s | <= 0.150s |
| Media-02 | Full-stream decode | PASS | FFmpeg exit 0; log bytes 0 | exit 0 with no decoder errors |
| Both fixtures | Identical H.264 video packet payloads | PASS | eb3cb54db6536d0e44fa77bf3733fd0c01dbcbe167c15f6fd3fcd5417fdd017a; eb3cb54db6536d0e44fa77bf3733fd0c01dbcbe167c15f6fd3fcd5417fdd017a | matching packet-hash sequence |

## Failures

No failed checks.

Detailed FFprobe metadata and machine-readable results are in ../../Labs/MPL-LAB-001-Base-Media/evidence/. The large .mkv fixture files are intentionally excluded from Git.
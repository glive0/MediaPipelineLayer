# Assessment Methodology

## Controlled Generation

Use only the existing `9.1-full_build-www.gyan.dev` FFmpeg/FFprobe installation. The generator verifies the executable locations, exact version, required encoders (`libx264`, `aac`, `libopus`), filters, and `C:\Windows\Fonts\consola.ttf`; it fails rather than substituting a missing component.

Video is generated with FFmpeg `testsrc2`, a visible elapsed-time overlay, and a white `SYNC n` band at 0, 10, 20, ... seconds. The band is visible for 0.25 seconds. Audio is a continuous 440 Hz signal plus a 1200 Hz marker tone at the same 10-second boundaries for 0.25 seconds. Marker offset is measured after decoding at 8 kHz in 100 ms RMS windows. The expected audio/video marker offset is within 150 ms, which reflects the validation window and lossy codec packetization; this is a fixture marker check, not a performance assessment.

Media-01 encodes video and AAC-LC. Media-02 stream-copies Media-01's H.264 video and encodes the same audio source as Opus. This makes the encoded video packet payloads directly comparable and ensures the audio codec is the only intentional stream difference.

## Validation Method

The validation script uses FFprobe for container/stream metadata, full decoded frame timestamps, keyframe timestamps, and packet sizes. It checks container duration, codec/profile, resolution, pixel format, frame-rate constancy, frame count, GOP spacing, B-frame count, and measured stream bitrates. It analyzes the marker band at one-second samples and decodes each audio stream for marker timing. It also compares per-packet H.264 payload hashes between fixtures and computes SHA-256 file checksums.

Targets are fixture controls rather than production encoding decisions. A result is marked `Validated` only if all required checks pass; any missing tool, metadata, marker, or tolerance causes a failing report.

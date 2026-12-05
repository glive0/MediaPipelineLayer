# Reusable Media Publisher

This root-level utility publishes a selected project media fixture to a configurable destination. It is independent of every Lab and uses FFmpeg for RTMP, RTMPS, SRT, and WHIP. It does not configure or deploy SRS.

## Requirements

- Windows PowerShell 5.1 or later.
- FFmpeg on `PATH` with the selected protocol, output muxer, and requested encoder. Check the installed build rather than assuming features.
- FFprobe on `PATH` for WHIP preflight, to confirm the source or selected encoders produce the H.264/Opus streams this WHIP muxer supports.
- A canonical media fixture in `media\fixtures\`. Fixture binaries are gitignored; a fresh checkout can create them with `powershell -NoProfile -ExecutionPolicy Bypass -File .\media\generation\generate-media.ps1`. See [media generation instructions](../media/generation/README.md).
- A reachable SRS endpoint only for a real publish attempt. Configuration validation and local muxer smoke tests do not require SRS.

The sample configs use `srs.example.invalid`, a reserved placeholder. Replace it and `streamName` in a local config before publishing; do not put production secrets in committed configs.

## Interface

From the repository root, pass an action and a JSON config:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action validate -Config .\publisher\configs\rtmp.json
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action start -Config .\publisher\configs\rtmp.json
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action status -Config .\publisher\configs\rtmp.json
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action restart -Config .\publisher\configs\rtmp.json
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\publisher.ps1 `
  -Action stop -Config .\publisher\configs\rtmp.json
```

The CLI can also be invoked from another working directory by passing absolute script and config paths. Its relative `mediaSource` values are resolved from the repository root, not the current directory:

```powershell
Set-Location $env:TEMP
powershell -NoProfile -ExecutionPolicy Bypass `
  -File 'C:\path\to\MediaPipelineLayer\publisher\publisher.ps1' `
  -Action validate `
  -Config 'C:\path\to\MediaPipelineLayer\publisher\configs\whip.json'
```

`start` confirms that the local FFmpeg process stayed alive for its startup check; it cannot confirm that SRS received media. Inspect the FFmpeg diagnostic log and verify ingestion independently at the SRS side.

The process loops the fixture in real time. Runtime state and logs are written to the ignored `publisher\.runtime\` directory. Each config filename identifies one local session. `stop` is safe to repeat and only targets a process whose recorded PID, UTC start time, and executable match. Deserialized `DateTime` values are compared directly as UTC; timestamp strings use invariant round-trip parsing to avoid host-culture reinterpretation. A focused test covers running status and stop under Windows `en-IN`. The action currently uses `Stop-Process` (force termination), not a graceful FFmpeg quit; remote WHIP session cleanup is therefore not guaranteed. `status` reports the local process state and log location.

Exit codes: `0` success (including stopped/already stopped); `2` invalid config, missing media, or missing FFmpeg capability; `3` unsupported/unavailable protocol adapter; `4` process or runtime failure. PowerShell's own command-line parameter errors can return its standard nonzero code.

## Configurations

Start with the protocol-specific samples in [`configs/`](configs/). All media paths are relative to the repository root. The publisher does not copy or modify fixtures.

- RTMP: `srs.host`, `srs.port`, `srs.application`, `srs.streamName`, and optional `srs.queryParameters` (for example an SRS token).
- RTMPS: the same destination fields plus `srs.tls.verifyPeer` (defaults to true) and optional `srs.tls.caFile`.
- SRT: `srt.host`, `srt.port`, `srt.mode`, `srt.transType`, optional `srt.streamId`, `srt.latencyMs`, `srt.passphrase`, and `srt.keyLength`.
- WHIP: `whip.endpoint`, optional `whip.bearerToken`, `whip.handshakeTimeoutMs`, `whip.packetSize`, `whip.timeout`, HTTPS TLS verification/CA settings, and optional DTLS role/certificate settings (`certFile` and `keyFile` must be supplied together). This adapter currently accepts H.264 video plus Opus audio, either copied from the source or encoded with `libx264`/`libopus`. Use HTTPS for bearer-token authentication.
- `video.codec` and `audio.codec` accept `copy` or an encoder present in the installed FFmpeg. Encoding settings include video bitrate, preset, dimensions, frame rate, pixel format and audio bitrate, sample rate, and channel count. Transform/encoding settings cannot be used with `copy`.

The supplied RTMP/RTMPS FLV and SRT MPEG-TS profiles are configured for Media-01 (H.264/AAC). Codec/container compatibility depends on the destination and muxer; for example, AAC is the interoperable audio choice for the sample RTMP/RTMPS FLV configuration. Media-02 has H.264/Opus and may need audio transcoding for a target that does not accept Opus. The utility reports encoder/muxer absence and FFmpeg errors; it does not silently transcode.

FFmpeg receives destination URLs, SRT query credentials, and optional WHIP bearer tokens as process arguments. Validation output omits query values and reports only whether a bearer token is configured. Runtime FFmpeg stderr logs are captured as-is and are not actively scrubbed; protect local config files, process listings, and logs, and use short-lived test credentials. TLS certificate verification is enabled by default for RTMPS and HTTPS WHIP; do not disable it to work around certificate errors.

## Protocol adapters

| Protocol | Adapter | Local capability requirement | Ingestion claim |
|---|---|---|---|
| RTMP | FFmpeg RTMP output to FLV | `rtmp` protocol and `flv` muxer | Pending confirmation at SRS |
| RTMPS | FFmpeg RTMPS output to FLV, TLS peer verification enabled | `rtmps` protocol, TLS support, and `flv` muxer | Pending confirmation at SRS |
| SRT | FFmpeg SRT output to MPEG-TS | `srt` protocol and `mpegts` muxer | Pending confirmation at SRS |
| WHIP | FFmpeg WHIP muxer over HTTP(S) | `whip` muxer, HTTP(S), FFprobe, H.264 video, and Opus audio | Pending confirmation at SRS |

This FFmpeg build has no separate `whip` transport protocol (`-h protocol=whip` reports unknown protocol), but it does provide a distinct `whip` output muxer (`-h muxer=whip`). The muxer speaks WHIP over the configured HTTP(S) endpoint, defaults to H.264/Opus, and exposes bearer authorization and an ICE/DTLS handshake timeout. The sample selects the canonical H.264/Opus Media-02 fixture. The [FFmpeg 9.1 muxer implementation](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavformat/whip.c) currently supports only the first UDP candidate from the answer and has no option for configuring STUN/TURN servers; ICE-server customization and difficult NAT deployments remain limitations. GStreamer with `whipclientsink` is not installed and was not needed for this available FFmpeg adapter. A live SRS handshake, negotiated codec interoperability, and ICE reachability remain unvalidated.

## Local checks

Run the focused checks (they do not connect to SRS):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\tests\test-publisher.ps1
```

The checks validate all four FFmpeg adapter configurations/capabilities, check the WHIP muxer's advertised H.264/Opus and auth/handshake options, confirm source codec compatibility, and perform short local FLV/MPEG-TS muxer smoke tests. These establish local configuration/client availability only—not any RTMP, RTMPS, SRT, or WHIP network session.

Run the separate lifecycle regression test to verify timestamp identity,
`status`, and `stop` under the current Windows culture:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\publisher\tests\test-publisher-state.ps1
```

The Lab-3 test entry point runs both the adapter checks and this lifecycle
regression. Lab-4 uses the same root-level publisher and test; no separate
Lab-4 publisher patch exists.

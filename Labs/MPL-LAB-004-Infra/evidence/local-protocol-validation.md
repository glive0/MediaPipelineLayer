# Local Protocol and Operational Validation

**Observed:** 2026-12-05  
**Environment:** Windows PowerShell; Docker Compose; `ossrs/srs:v7.0-b0`,
runtime version 7.0.218, Linux/amd64, pinned by the digest recorded in the
preflight evidence. All host listeners and the SRS WebRTC candidate were
loopback-only. This is an evaluation of the official beta candidate, not
validation of the approved SRS v6.0-r3 baseline or a remote deployment.

## Ingest and delivery results

| Protocol | Local SRS evidence | HLS delivery |
|---|---|---|
| RTMP | SRS `/api/v1/streams/` reported the publisher active for Media-01 (H.264/AAC). | Master and media playlists returned; a TS segment was downloaded (682,064 bytes in the segment check). |
| RTMPS | Peer verification enabled with the temporary local `server.crt` as CA; SRS reported the publisher active. This does not validate a public certificate. | A TS segment was downloaded (833,968 bytes). |
| SRT | Publisher used `#!::r=live/lab4-srt,m=publish`; SRS reported the relayed stream active. No SRT passphrase was configured. | A TS segment was downloaded (753,504 bytes). |
| WHIP | FFmpeg WHIP publisher reached SRS. The SRS API reported active H.264/Opus input; the relayed stream appeared as H.264/AAC. | A TS segment was downloaded (758,392 bytes); the media playlist reported a four-second target duration. |

These are actual publishing sessions to the local SRS instance, confirmed at
the SRS API. They do not prove compatibility with a provisioned production
endpoint or remote network paths.

## Playback

- **HLS delivery:** For RTMP, RTMPS, SRT, and WHIP, the SRS master playlist,
  referenced media playlist, and a listed segment were retrieved. A downloaded
  segment probed as H.264 video (1280x720) and AAC audio. FFmpeg decoded a
  five-second sample from the RTMP HLS master playlist.
- **Shared-player HLS:** The shared player showed a playback error when given
  both the SRS master playlist and its media-playlist URL. Browser requests for
  the master playlist, media playlist, and TS segment returned HTTP 200 with
  `application/vnd.apple.mpegurl` / `video/MP2T` MIME types and
  `Access-Control-Allow-Origin: *`; the media-playlist `hls_ctx` query was
  preserved. The segment response was 714,588 bytes. FFmpeg decoded a
  five-second HLS sample.
- **HLS root cause (tested runtime):** Electron 43.8.13 / Chrome
  150.0.7871.250 reported H.264 MediaSource support, no native HLS support,
  and `MediaSource.isTypeSupported('audio/mp4;codecs="mp4a.40.2"')` as false.
  Standalone hls.js 1.7.4, using the same installed version as the shared
  player's adapter, parsed the manifest and loaded a fragment, then emitted
  fatal `bufferAddCodecError` while adding the AAC SourceBuffer. This
  reproduced the failure without Video.js and identifies unsupported AAC MSE
  in this browser runtime as the cause. The successful HTTP/MIME/CORS checks
  rule out the observed playlist/segment delivery path as the cause. This does
  not establish behavior in other browsers or runtimes. No player source was
  changed.
- **WHEP:** The shared player connected to the WHIP-published stream. The
  browser video element reached ready state 4, played with live audio and
  video tracks, and reported 1280x720 video. The SRS stream client count was
  two while publishing and viewing, then returned to one (publisher only)
  after disconnect.

No latency, A/V synchronization, cross-browser, Safari, or remote ICE claim is
made.

## Lifecycle and operations

- Publisher tests were launched in a separate PowerShell process because
  invoking the long-running `start` action synchronously blocked the caller.
  The documented `stop` action returned exit code 0 for each protocol. RTMP,
  RTMPS, and SRT streams were no longer active at SRS after stop.
- WHIP teardown timing and interpretation are detailed in the focused
  remediation findings below. The publisher process stopped promptly, while
  SRS retained the stream for roughly 30–32 seconds. Graceful WHIP session
  deletion is not established.
- With no active streams, the SRS container was restarted. It returned to
  `running healthy`; `/api/v1/versions` reported 7.0.218 and the stream list
  was empty.
- One idle `docker stats --no-stream` observation was CPU 2.99% and memory
  26.57 MiB / 1 GiB. This is a point-in-time idle sample, not a load,
  stability, capacity, or performance measurement.
- The local assessment container was stopped after testing. The named HLS
  volume was retained; the temporary local test certificate was removed.

## Focused remediation investigation

**Observed:** 2026-12-05, loopback SRS v7.0.218 and the shared Base Player.
These are local evaluation results only; no source or deployment changes were
made during the original validation. A subsequent focused follow-up tested
the browser capability boundary and the publisher's local process-state
handling; those results are recorded below.

### HLS browser playback

**Reproduction**

1. Publish the existing RTMP HLS reproduction stream and open its SRS HLS
   playlist in the existing shared Base Player.
2. Inspect browser network responses for the master playlist, referenced
   media playlist, and TS segment, including status, MIME type, CORS headers,
   and preservation of `hls_ctx`.
3. Repeat with a temporary standalone page loading the repository-installed
   hls.js 1.7.4 directly, independent of Video.js.
4. Check the browser's H.264/AAC MediaSource support and record hls.js fatal
   error details.

**Verified results and root cause**

- The shared-player playback error reproduced. Playlist and segment fetches
  all returned HTTP 200 with expected MIME types and permissive CORS; the
  segment was 714,588 bytes and the variant query was preserved.
- The standalone hls.js test parsed the manifest and loaded a fragment, then
  failed with `bufferAddCodecError` for
  `audio/mp4;codecs=mp4a.40.2`. The tested Electron/Chrome runtime reported
  AAC MSE unsupported, H.264 MSE supported, and no native HLS support.
- Root cause for this runtime is lack of AAC MediaSource support. The failure
  occurs independently of Video.js and is not explained by the observed HTTP,
  MIME, or CORS responses. No source fix is proposed or applied: a compatible
  browser/runtime should be tested before choosing a player-side workaround.
- This finding does not establish playback compatibility in Safari, other
  browsers, or other Electron builds.

**Compatible browser comparison**

The same existing Media-01 HLS stream was then played through the existing
Base Player in headless desktop browsers using its normal hls.js/MSE adapter.
The browser capability probe and playback run reported:

| Browser/runtime | H.264 MSE | AAC MSE | Native HLS | Base Player result |
|---|---:|---:|---:|---|
| Electron 43.8.13 / Chrome 150.0.7871.250 (original failure) | Yes | No | No | hls.js fatal `bufferAddCodecError` when adding AAC SourceBuffer |
| Chrome 158.0.8127.108 | Yes | Yes | No | LIVE; 1280x720; video advanced beyond 10 seconds; no media error |
| Edge 158.0.4370.61 | Yes | Yes | No | LIVE; 1280x720; video advanced beyond 10 seconds; no media error |

Captured playback screenshots are retained as [`Chrome`](browser/media01-hls-chrome-158.png)
and [`Edge`](browser/media01-hls-edge-158.png) evidence.

For Chrome and Edge, master/variant playlists and TS responses returned HTTP
200 with the expected MIME types and CORS headers, and the playlist's
`hls_ctx` query was preserved. This isolates the prior failure to AAC MSE
capability in the original Electron runtime; the same Base Player and hls.js
adapter play the stream in the tested AAC-capable browsers. No standalone
hls.js follow-up was needed in these compatible runtimes, and neither player
source nor SRS configuration was changed. The currently demonstrated browser
support is limited to the two exact versions above; this is not a Safari or
other-Electron compatibility claim.

### WHIP publisher termination and SRS cleanup

**Reproduction**

1. For each trial, use a unique stream name and a temporary copy of the
   existing WHIP configuration; confirm SRS reports the stream active before
   termination.
2. Invoke the publisher's documented stop action. Record action duration,
   exit code, and publisher status.
3. Poll SRS `/api/v1/streams/` from stop through disappearance at fixed
   intervals. Match only sanitized SRS release-event timestamps; do not retain
   bearer tokens, raw FFmpeg stderr, or process listings in evidence.

**Verified results**

| Trial | Stop action returned (UTC) | Stop duration / exit | Last active / first absent API sample | SRS release event (UTC) |
|---|---|---|---|---|
| 1 | 13:49:54.580 | 792 ms / 0 | 30.1 s / 45.1 s | 13:50:27.441 |
| 2 | 13:51:41.100 | 724 ms / 0 | 30.1 s / 32.1 s | 13:52:12.477 |
| 3 | 13:52:17.477 | 648 ms / 0 | 25.1 s / 30.1 s | 13:52:47.494 |

The publisher status reported stopped after the stop action. SRS release events
occurred about 30.0–32.9 seconds after the stop command returned. API polling
bounded disappearance to the intervals shown; the precise disappearance time
is not known. The local process exit is therefore not the measured delay.
These first three results preceded the focused publisher-state correction
below; use the post-correction controlled results as the reproducible stop
measurements.

**Post-correction controlled repeats**

Each repeat confirmed the unique Media-02 WHIP stream active in SRS, invoked
the documented publisher `stop`, then sampled `/api/v1/streams/` and
`/api/v1/clients/` at roughly one-second intervals until both disappeared.

| Repeat | Stop returned (UTC) | Stop duration / exit | Last active / first absent | SRS timeout/release (UTC) | Client log contained DELETE text |
|---|---|---|---|---|---|
| A (original focused follow-up) | 14:43:55.025 | 230 ms / 0 | 30.6 s / 31.6 s | 14:44:25.715 / 14:44:25.730 | No |
| B | 14:49:11.340 | 96.7 ms / 0 | 33.7 s / 34.7 s | 14:49:45.851 / 14:49:45.859 | No |
| C | 14:49:48.423 | 41.6 ms / 0 | 31.6 s / 32.6 s | 14:50:20.871 / 14:50:20.882 | No |

The FFmpeg publisher PID was absent after each stop. In both repeats the SRS
client and stream remained visible after local termination and disappeared
when SRS logged `RTC: session destroy by timeout`, followed by stream release.
The observed cleanup bounds were 31.6, 34.7, and 32.6 seconds; API sampling
bounds disappearance rather than identifying its exact instant. The
sanitized one-second SRS API observations for all three repeats are retained
in [`whip-cleanup-api-observations.json`](whip-cleanup-api-observations.json).
This locates the wait after local process termination, in SRS RTC session
expiry/release.

**Unresolved**

The publisher's stop path force-terminates FFmpeg with `Stop-Process`. The
retained client logs contained no DELETE text, and the publisher has no
graceful-stop path. No packet capture or WHIP HTTP exchange was captured, so
the absence of an HTTP DELETE is not independently proven on the wire. The
evidence supports the responsible sequence as local force termination without
verified WHIP session deletion, followed by SRS timeout-based RTC cleanup; it
does not distinguish an FFmpeg muxer limitation from any other client-side
reason for omission. A graceful DELETE-capable client and provisioned endpoint
remain untested.

**Publisher process-state correction**

On this Windows host using culture `en-IN`, the publisher state JSON timestamp
was deserialized as a `DateTime`. The status/stop code stringified and reparsed
it using the host culture, changing the interpreted month/day and causing a
live process to be treated as stale. `publisher/publisher.ps1` now uses the
deserialized UTC `DateTime` directly, with invariant round-trip parsing for a
string timestamp. A focused lifecycle regression test created a harmless
child process and verified running status and termination under `en-IN`; it
passed. This correction makes the local stop measurement reliable but does
not add graceful WHIP signaling.

## Remaining validation

- HLS playback in a browser/runtime with AAC MediaSource support, including
  Safari and other required target browsers beyond the tested Chrome/Edge
  versions.
- Wire-level WHIP DELETE verification, graceful session teardown, and
  restart/reconnect behavior.
- Production-trusted RTMPS certificates and any production authentication.
- SRT encryption/passphrase and remote network conditions.
- Public WebRTC candidate, NAT/firewall/ICE reachability, and remote WHEP.
- Long-duration stability, resource behavior under load, A/V sync, and
  glass-to-glass latency.
- R2/CDN account prerequisites and an approved object synchronization design.
- Re-test all routes against the eventual approved SRS baseline. SRS v7.0-b0
  remains an evaluation candidate; no final infrastructure recommendation is
  made from these local results.

## Continuation deployment readiness

**Observed:** 2026-12-05, recovered integration checkout. The local
`infra/srs/.env` was restored from `.env.example`; local TLS certificate and
private key were provisioned under the ignored `infra/srs/tls/` directory for
loopback evaluation. These files are local prerequisites and are not committed.
No SRS configuration, image reference, or retained HLS volume was changed.

The existing Compose service is running healthy as `srs-srs-1`. Its runtime
reports SRS 7.0.218, and Docker reports the image reference
`ossrs/srs@sha256:36c11cac65adac3e392da905d432df6a497e640ad58d177df958bf7e2e96386e`.
The existing named volume `mpl-lab4-srs-hls` remains mounted at
`/var/srs/hls`. The image identity matches the pinned multi-platform digest
recorded in the preflight evidence. No volume reset or removal was performed.

## Cross-component ownership and traceability

- **MPL-LAB-001 — Base Media:** owns the canonical Media-01 H.264/AAC and
  Media-02 H.264/Opus fixtures. The fixtures are unchanged; downstream browser
  compatibility expectations are recorded in the [media library](../../../media/README.md).
- **MPL-LAB-002 — Base Player:** owns the shared player source at
  [`player/`](../../../player/) and its compatibility record at
  [Lab-2 browser evidence](../../MPL-LAB-002-Player-Video.js/evidence/browser-compatibility.md).
  The tested AAC MediaSource limitation requires no player source change.
- **MPL-LAB-003 — Base Publisher:** owns the shared publisher implementation
  and test at [`publisher/`](../../../publisher/). Lab-4 invokes that same
  canonical implementation; the `en-IN` correction and regression are recorded
  in [Lab-3 lifecycle evidence](../../MPL-LAB-003-Base-Publisher/evidence/lifecycle-follow-up.md).
- **MPL-LAB-004 — Infrastructure:** owns the SRS deployment and cross-component
  loopback integration evidence in this Lab.

The Master Recommendation Matrix was not edited. Its recovered tracker lists
Labs 001–003 but has no MPL-LAB-004 row; publisher integration wording there
also predates these loopback results. Matrix reconciliation is a separate
change-control decision and is not inferred from this evidence.

Bearer tokens, private keys, raw FFmpeg stderr, and process listings are
intentionally excluded from this evidence.

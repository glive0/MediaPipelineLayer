# MPL-LAB-003 Implementation Review

**Review date:** 2026-12-05  
**Environment:** Windows PowerShell; FFmpeg/FFprobe 9.1 Gyan build  
**Outcome at review time:** Independent usability and implementation review complete. MPL-LAB-003 was **not fully accepted**: actual SRS ingestion had not been checked, and forceful process termination did not guarantee graceful WHIP session cleanup. Later MPL-LAB-004 results are appended below.

This is a focused review of the existing implementation. It did not provision SRS, start a live publisher, or claim network-level protocol compatibility.

## 1. Independent agent consumption

**Verified by documentation and local tests**

- Reusable entry point and contract are discoverable at root-level `publisher\`; the public interface is documented in [`publisher/README.md`](../../../publisher/README.md).
- The CLI accepts `validate`, `start`, `status`, `restart`, and `stop` with an external JSON config. Relative `mediaSource` values resolve from the project root. A relative `-Config` path resolves from the caller's current directory; absolute script/config paths work from another directory.
- The test runner invoked all four protocol configs with its working directory changed to the system temp directory. Temporary user-defined WHIP and encoding configs were also validated from outside the repository.
- Config selection uses the existing `media\fixtures\` paths. The fixture binaries remain gitignored, are not copied into the Lab, and can be created by the existing documented Lab 1 generator.
- The README explains protocol fields, exit codes, process status, and runtime log location. Validation and local muxer smoke tests require no SRS.
- No consumer source changes are required.

**Verification boundary:** These are configuration/command-construction checks only. They do not prove a remote client handshake, ingestion, or a long-running live-process lifecycle.

## 2. WHIP command and installed muxer options

**Code-review observation:** For the supplied WHIP config, the generated Windows argument vector is equivalent to:

```text
-hide_banner -nostdin -nostats -loglevel info -re -stream_loop -1
-i "<repo>\media\fixtures\h264-opus\source.mkv"
-map 0:v:0 -map 0:a:0? -c:v copy -c:a copy
-handshake_timeout 5000 -pkt_size 1200 -timeout 30s
-tls_verify 1
-f whip "https://srs.example.invalid:1985/rtc/v1/whip/?app=live&stream=replace-me"
```

The sample has an empty token, so no authorization argument is emitted. With `whip.bearerToken` set, the adapter adds `-authorization <token>`. Custom token validation confirmed the value is omitted from validation output.

**Capability verification:** [`client-capabilities.txt`](client-capabilities.txt) captures the actual FFmpeg 9.1 `-h muxer=whip` and `-h protocol=tls` output. The WHIP muxer exposes `handshake_timeout`, `timeout`, `pkt_size`, `ts_buffer_size`, `whip_flags` (`dtls_active`), `rtp_history`, `authorization`, `cert_file`, and `key_file`. TLS exposes `tls_verify` and `ca_file`. The `whip` URL protocol itself is absent; the adapter correctly uses HTTPS transport and `-f whip`.

| Generated option | Config source | Installed FFmpeg 9.1 option |
|---|---|---|
| `-f whip <endpoint>` | `whip.endpoint` | `whip` output muxer; URL uses advertised `https` transport |
| `-authorization <token>` (only when set) | `whip.bearerToken` | WHIP muxer `authorization` |
| `-handshake_timeout <ms>` | `whip.handshakeTimeoutMs` | WHIP muxer `handshake_timeout` |
| `-pkt_size <bytes>` | `whip.packetSize` | WHIP muxer `pkt_size` |
| `-timeout <duration>` (optional) | `whip.timeout` | WHIP muxer `timeout` |
| `-tls_verify <0/1>`, optional `-ca_file <path>` | `whip.tls.*` | TLS protocol `tls_verify` and `ca_file` |
| `-whip_flags dtls_active` (optional), `-cert_file`, `-key_file` | `whip.dtlsActive`, `whip.certFile`, `whip.keyFile` | WHIP muxer options |

The adapter uses the canonical Media-02 fixture. FFprobe evidence confirms H.264 video and Opus audio, matching the muxer's advertised defaults. The adapter rejects other copied codecs and permits H.264/Opus re-encoding with `libx264`/`libopus`. Endpoint, token, timeout, packet size, TLS verification, and optional DTLS certificate arguments are configuration-driven.

This command was inspected from the argument-construction code and validated with the local `validate` action; it was **not launched against the reserved sample endpoint**.

**Redaction finding:** Validation output omits query values and prints only whether a bearer token is configured. Runtime FFmpeg stderr is captured as-is; logs are **not actively redacted**, and command-line arguments can expose credentials to local process inspection. Treat configs, process listings, and logs as sensitive. No network run was performed to inspect real FFmpeg/server log content.

**ICE limitation:** The FFmpeg 9.1 muxer implementation uses only the first UDP candidate from the answer and exposes no custom STUN/TURN server setting ([muxer source](https://github.com/FFmpeg/FFmpeg/blob/n9.1/libavformat/whip.c)). Handshake timeout is configurable, but ICE server selection is not. GStreamer/`whipclientsink` is absent locally; an alternative was unnecessary for this adapter but may be needed if the target SRS/network requires unsupported ICE configuration.

**Network boundary:** The reserved endpoint was not contacted. No SRS WHIP session, TLS handshake, UDP candidate reachability, authentication acceptance, or negotiated media was verified.

## 3. Windows process lifecycle

**Code-review observations**

- `start` validates capabilities, starts hidden FFmpeg with redirected stdout/stderr, waits two seconds, then records PID, start time, executable, and log paths. A surviving process is reported only as a local client process, not successful SRS publishing.
- `status` and `stop` compare the saved PID and start time, and compare the executable path when available, limiting accidental action on a recycled PID. Runtime state is namespaced by config path.
- `stop` uses `Stop-Process`, waits up to five seconds, and removes state after exit. `restart` is `stop` followed by `start`. Stale state is removed on stop/start; diagnostic logs remain under the ignored `publisher\.runtime\` directory.
- Startup failure diagnostics print the last FFmpeg stderr lines. Later failures are visible through `status` and the saved log path.

**Issue:** `Stop-Process` force-terminates FFmpeg rather than requesting a graceful muxer shutdown. For WHIP this can bypass normal session deletion/cleanup; remote session expiration must not be assumed. No behavioral change was made during this review because live process control cannot be validated safely without a real publishing endpoint.

**Tests actually run:** no-session `status` and idempotent `stop` checks passed. No publisher process was started or stopped; therefore live PID tracking, log capture during a session, stop latency, restart behavior, and WHIP cleanup remain **unverified**.

## 4. Issues found and corrections made

1. The reusable README's opening summary omitted WHIP despite the adapter being implemented. It now lists all four adapters.
2. Cross-working-directory use was tested but not explicit in the instructions. The publisher README now documents absolute script/config invocation from another working directory and root-relative media paths.
3. Earlier test wording could imply runtime log scrubbing. The evidence now says **validation-output token omission**, and documentation explicitly says runtime stderr is not scrubbed.
4. Forceful stop behavior and the resulting WHIP cleanup uncertainty are now documented as limitations; no graceful-stop behavior is claimed.
5. The local capability capture now includes exact WHIP muxer and TLS option help for comparison with the generated argument vector.

## 5. Regression, scope, and remaining validation

Only Lab 3 documentation/evidence and its local validation script were updated for this review. Lab 1, Lab 2, the shared player, canonical media, the Master Recommendation Matrix, and unrelated worktree changes were not modified.

The local validation results captured at the time of this original review are in [`local-validation.txt`](local-validation.txt). RTMP, RTMPS, SRT, and WHIP configuration/capability checks passed; local FLV/MPEG-TS smoke tests passed. SRS ingestion was pending at that time. Do not mark the Lab fully accepted until server-side ingestion checks and, for WHIP, ICE/session cleanup behavior are confirmed.

## 6. MPL-LAB-004 follow-up

The findings above describe the 2026-12-05 implementation review and its
then-current validation boundary. Later cross-Lab work found and corrected a
Windows `en-IN` timestamp interpretation defect in the canonical publisher;
the focused regression test now runs from the shared MPL-LAB-003 test entry
point. See [lifecycle follow-up evidence](lifecycle-follow-up.md).

Lab-4 subsequently confirmed local RTMP, RTMPS, SRT, and WHIP ingestion against
SRS v7.0.218 and measured timeout-based WHIP cleanup after publisher
termination. These loopback outcomes supersede the earlier pending-local-SRS
statement for that evaluation, but do not establish production/remote
acceptance or graceful WHIP DELETE. See [Lab-4 integration evidence](../../MPL-LAB-004-Infra/evidence/local-protocol-validation.md).

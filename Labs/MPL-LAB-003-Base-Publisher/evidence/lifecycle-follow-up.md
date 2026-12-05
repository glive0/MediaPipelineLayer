# Publisher Lifecycle Follow-up

**Owner:** MPL-LAB-003 — Base Publisher
**Shared implementation and test:** [`publisher/publisher.ps1`](../../../publisher/publisher.ps1), [`publisher/tests/test-publisher-state.ps1`](../../../publisher/tests/test-publisher-state.ps1)
**Integration evidence:** [MPL-LAB-004 local protocol validation](../../MPL-LAB-004-Infra/evidence/local-protocol-validation.md)

## Timestamp parsing correction

On Windows with current culture `en-IN`, publisher runtime state deserialized
from JSON contains `startedAtUtc` as a `DateTime`. Converting that value to a
culture-formatted string and reparsing it could reinterpret the month/day and
cause a live process to be treated as stale. The canonical publisher now uses
the deserialized `DateTime` as a UTC instant directly; if a string is supplied,
it parses with invariant culture and round-trip kind before UTC comparison.

The shared focused regression starts a harmless child process, writes the
same runtime state shape, checks `status` recognizes the live process, then
checks `stop` terminates it. The test passed under `en-IN` on 2026-12-05. It is
included in the MPL-LAB-003 test entry point and is the same implementation
used by Lab-4; Lab-4 does not maintain a separate patch.

## WHIP teardown finding

Lab-4 confirmed local WHIP ingestion with the canonical publisher and observed
SRS RTC timeout-based cleanup 31.6–34.7 seconds after forced local process
termination across three post-correction repeats. The publisher's current
`stop` action uses `Stop-Process`; a graceful WHIP HTTP DELETE was not
established. See Lab-4 evidence for exact sample intervals and the wire-capture
limitation. This follow-up documents the lifecycle finding; it does not claim
graceful session teardown or change that behavior.

The consolidated cross-Lab assessment and test tracking are in [MPL-LAB-004 — Infrastructure Assessment](https://getopensys.atlassian.net/wiki/spaces/MediaPipel/pages/3211396/MPL-LAB-004+Infrastructure+Assessment) and its [Test Register](https://getopensys.atlassian.net/wiki/spaces/MediaPipel/pages/3211335/MPL-LAB-004+Test+Register).

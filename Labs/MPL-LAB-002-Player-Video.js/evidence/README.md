# Evidence Inventory

Evidence produced by this Lab is limited to repository artifacts and local automated checks:

- `player/package.json` and `player/package-lock.json` - exact dependency versions.
- [Automated checks](automated-checks.md) - environment, commands, results, and build warning.
- `player/src/whep.test.ts` - unit test coverage for WHEP offer/answer setup, session cleanup, ICE gathering, endpoint validation, ICE configuration parsing, and time formatting.
- `player/e2e/player.spec.ts` - Chromium interface checks for source controls and invalid endpoint feedback.
- `player/src/whep.ts` - WHEP SDP exchange, ICE gathering, remote media, and server session cleanup implementation.
- [Browser compatibility follow-up](browser-compatibility.md) - exact Electron/Chrome limitation and successful Media-01 HLS playback in Chrome and Edge through the existing player, cross-referenced to Lab-4 network and SRS evidence.

The browser follow-up is a local live-stream codec/playback result, not a performance or A/V synchronization assessment. The completed MPL-LAB-001 fixtures remain in the canonical project-root `media/` library and are not copied here.

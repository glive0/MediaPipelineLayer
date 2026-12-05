# Player Video.js

Reusable React/TypeScript player for HLS and SRS WHEP playback.

## Run locally

```powershell
npm ci
npm run dev
```

Open the Vite URL (normally `http://localhost:5173`). Playback starts muted. Stream endpoints and optional ICE server JSON are entered in the page and are not persisted.

## Checks

```powershell
npm test
npm run lint
npm run build
npm run test:e2e
```

Install the Playwright browser once before running browser tests:

```powershell
npx playwright install chromium
```

## Playback setup

- **HLS:** enter a full HTTP(S) playlist URL. Choose automatic engine selection, prefer native HLS, or prefer hls.js/MSE.
- **WHEP:** enter the complete HTTP(S) endpoint, including SRS application and stream query parameters when required. Optional ICE server configuration is a JSON array, for example `[{"urls":"stun:stun.example.com:3478"}]`.
- The WHEP endpoint must support an SDP POST and return a session `Location` header. The app deletes that session on disconnect/unmount.
- Remote streams require browser-accessible CORS, network paths, and an SRS candidate address; use HTTPS for remote pages and endpoints.

### Tested HLS runtime compatibility

The existing Base Player played the canonical Media-01 H.264/AAC HLS stream
through hls.js/MSE in Chrome 158.0.8127.108 and Edge 158.0.4370.61. The
original failing Electron 43.8.13 / Chrome 150.0.7871.250 runtime reported
AAC MediaSource unsupported and failed to add its AAC SourceBuffer. Treat this
as a runtime codec-support limitation; the Lab found no player-source defect.
These results cover only the exact tested versions. See the [MPL-LAB-002
compatibility evidence](../Labs/MPL-LAB-002-Player-Video.js/evidence/browser-compatibility.md).

See the [MPL-LAB-002 assessment](../Labs/MPL-LAB-002-Player-Video.js/README.md) for scope, versions, evidence, and known validation limits.

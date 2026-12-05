# Assessment Methodology

## Compatibility and dependency checks

The implementation uses the Video.js 10.8.0 React integration and its matching 10.8.0 HLS.js adapter. Confirm exact direct and transitive versions with `player/package-lock.json`. The adapter uses hls.js 1.7.4. No Video.js 8 VHS package is included. Check the `@videojs/react` peer range against the installed React and React DOM versions and run the TypeScript production build.

Official references:

- [Video.js 10.8.0 release](https://github.com/videojs/video.js/releases/tag/video.js%4010.8.0)
- [Video.js React guide](https://videojs.org/docs/framework/react/)
- [Video.js HlsJsVideo reference](https://videojs.org/docs/framework/react/reference/components/hlsjs-video/)
- [Hls.js 1.7.4](https://github.com/video-dev/hls.js/releases/tag/v1.7.4)
- [SRS WebRTC/WHEP documentation](https://ossrs.io/lts/en-us/docs/v6/doc/webrtc)
- [WHEP specification, draft-ietf-wish-whep-05](https://datatracker.ietf.org/doc/draft-ietf-wish-whep/05/)

The Video.js browser support page is an upstream support statement, not proof that this Lab has tested those browsers. Use a real endpoint and record browser version, OS, stream codecs, network setup, and observed result for each integration check.

## Automated checks

- Unit tests cover URL scheme validation, ICE server JSON validation, and elapsed-time formatting.
- Playwright tests cover initial player rendering, HLS/WHEP source controls, and invalid endpoint feedback.
- Production build runs TypeScript project checks and Vite bundling.
- No automated check may be reported as a successful stream test unless it connects to a real stream.

## Live integration procedure

1. Provide a reachable HLS playlist URL and a WHEP endpoint with the required SRS `app` and `stream` parameters.
2. Verify browser HTTPS/mixed-content requirements, CORS headers, SRS candidate address, UDP reachability, and any required STUN/TURN configuration.
3. Run the HLS stream through automatic selection, then separately test native HLS and hls.js/MSE where the browser supports them.
4. Run WHEP through the configured endpoint and verify offer/answer exchange, remote tracks, connection state, and WHEP `Location`/`DELETE` session lifecycle.
5. Record browser playback errors and network requests. Do not infer latency, codec compatibility across all targets, or A/V synchronization from the player diagnostics.
6. Repeat in supported Chrome, Edge, Firefox, and Safari environments. For Revyl Safari testing, deploy the app to a public HTTPS URL before using the Revyl device.

The current local SRS benchmark is not an available integration target; do not modify its infrastructure as part of this Lab.

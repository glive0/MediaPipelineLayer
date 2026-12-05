# Automated Check Results

**Environment:** Windows, Node.js 24.21.0, npm 11.19.0, Playwright 1.65.2, Playwright Chromium 159.0.8154.6.

| Command | Result |
|---|---|
| `npm test` | Passed: 1 test file, 9 tests |
| `npm run lint` | Passed |
| `npm run build` | Passed: TypeScript project check and Vite production build |
| `npm run test:e2e` | Passed: 3 Chromium interface tests |

The browser tests cover the initial player interface, protocol switching, HLS/WHEP configuration fields, explicit invalid WHEP URL feedback, and a 390-pixel viewport. They do not connect to a real stream.

The production build succeeds with a Vite warning for the lazy HLS engine chunk (633.54 kB uncompressed, 195.04 kB gzip) and a dependency module-directive warning from `react-compiler-runtime`. The HLS adapter is dynamically loaded when HLS playback is selected. These warnings do not indicate live playback validation.

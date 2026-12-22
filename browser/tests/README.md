# Tests

Run from the `browser/` folder with Node.js 22 and Playwright (Chromium). Build first:
`python3 tools/gen.py && python3 tools/build.py`.

| Command | What it checks |
|---|---|
| `node tests/chromeos-ime-test.cjs` | ChromeOS input method with a stand-in for the Chromebook-only API: 6,000 key presses identical to the engine; shortcuts go to the system |
| `node tests/ext-features.cjs` | Browser extension in real Chromium: every box type, switch, shortcut, frames |
| `node tests/hub-nokey.cjs` | With no hub key built in, no request leaves the browser |
| `node tests/random-penetration.cjs <engine\|chromeos\|ext\|kmw> <seconds>` | Random keys in every situation: no hidden direction marks, the Sakin key always types, no errors, text identical to the engine |
| `node tests/keyman-compiled-test.cjs <compiled .js>` | Compiled Keyman keyboard against the engine, and the touch layout against the phone keyboard |
| `node tests/keymanweb-real-engine-test.cjs` | Compiled Keyman keyboard in the real KeymanWeb engine (needs the test page served on http://localhost:8765) |
| `npx web-ext lint -s dist/firefox` | Mozilla's own checker for the Firefox package |

Word suggestion tests (`chromeos-suggest-test.cjs`, `ext-suggest.cjs`, `ext-suggest-boxes.cjs`) need the word list in
`shared/words.txt`; without it they print `SKIP`.

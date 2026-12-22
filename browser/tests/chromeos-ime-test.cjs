// Runs the ChromeOS input method (dist/chromeos-ime/background.js) with a stand-in for chrome.input.ime
// (the real API exists only on Chromebooks) and checks it against the shared engine.
const fs = require('fs'), path = require('path'), vm = require('vm');
const DIR = process.argv[2] || path.join(__dirname, '../dist/chromeos-ime');
const RLI = require('../shared/rli-engine.js'); const D = RLI.data;
function makeIme() {
  const L = {}; const on = n => ({ addListener: f => (L[n] = f) });
  const st = { text: '', passed: [], handled: {} };
  const ime = { onFocus: on('focus'), onBlur: on('blur'), onDeactivated: on('deact'), onSurroundingTextChanged: on('sur'), onKeyEvent: on('key'),
    commitText: ({ text }) => { st.text += text; return Promise.resolve(true); },
    keyEventHandled: (id, r) => { st.handled[id] = r; } };
  const ctx = { console, Promise, chrome: { input: { ime }, storage: { local: { get(k, cb) { setTimeout(() => cb({})); }, set() {} } }, runtime: { getManifest: () => ({ version: "test" }) } }, TextEncoder, setTimeout, importScripts: (...f) => f.forEach(x => vm.runInContext(fs.readFileSync(path.join(DIR, x), 'utf8'), ctx)) };
  vm.createContext(ctx); vm.runInContext(fs.readFileSync(path.join(DIR, 'background.js'), 'utf8'), ctx);
  return { L, st };
}
let S = 5; const R = () => { S = (S * 1103515245 + 12345) % 2147483648; return S / 2147483648 }; const pick = a => a[Math.floor(R() * a.length)];
const CODES = Object.keys(D.layout); let bad = 0, n = 0;
(async () => {
  for (const type of ['text', 'password']) for (let run = 0; run < 15; run++) {
    const { L, st } = makeIme(); L.focus({ contextID: 1, type }); const want = []; let rid = 0;
    for (let i = 0; i < 200; i++) {
      const r = R(); let code, shift = false, alt = false, key = 'x';
      if (r < .12) code = 'Space'; else if (r < .15) code = 'Enter'; else if (r < .2) { code = 'Numpad' + Math.floor(R() * 10); key = code.slice(6) } else { code = pick(CODES); shift = R() < .35; alt = R() < .1 }
      if (alt) L.key('e', { type: 'keydown', code: 'AltRight', altKey: true }, ++rid);
      const res = L.key('e', { type: 'keydown', code, key, shiftKey: shift, altKey: alt }, ++rid);
      if (alt) L.key('e', { type: 'keyup', code: 'AltRight' }, ++rid);
      await new Promise(r => setImmediate(r));
      const passed = res === false || (res === undefined && st.handled[rid] === false);
      if (passed && (code === 'Space' || code === 'Enter')) { st.text += code === 'Space' ? ' ' : '\n'; L.sur('e', { text: st.text, focus: [...st.text].length && st.text.length, anchor: st.text.length }); }
      const e = RLI.press(code, shift, alt, want.join(''), type === 'password', /^Numpad/.test(code));
      if (e) { want.push(...e.text); if (e.pass) want.push(code === 'Space' ? ' ' : '\n'); }
      n++;
    }
    if (st.text !== want.join('')) { bad++; console.log(type, run, 'DIFFERENT', JSON.stringify(st.text), JSON.stringify(want.join(''))); }
  }
  // Ctrl and left Alt shortcuts must go to the system
  const { L } = makeIme(); L.focus({ contextID: 1, type: 'text' });
  if (L.key('e', { type: 'keydown', code: 'KeyC', ctrlKey: true }, 1) !== false) { bad++; console.log('Ctrl+C was taken'); }
  if (L.key('e', { type: 'keydown', code: 'KeyD', altKey: true }, 2) !== false) { bad++; console.log('left Alt+D was taken'); }
  console.log(`ChromeOS input method: ${n} key presses in text and password boxes, ${bad ? bad + ' PROBLEMS' : 'all identical to the engine; Ctrl and left Alt shortcuts go to the system'}`);
  process.exit(bad ? 1 : 0);
})();

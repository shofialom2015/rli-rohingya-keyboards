// ChromeOS keyboard word suggestions with a stand-in for chrome.input.ime (the real API exists only on Chromebooks):
if (!require('fs').existsSync(require('path').join(__dirname, '../shared/words.txt'))) { console.log('SKIP: needs the word list in shared/words.txt'); process.exit(0); }
// the system suggestion window gets the same words as the phone engine; a click replaces the word and adds a space.
const fs = require('fs'), path = require('path'), vm = require('vm');
const DIR = process.argv[2] || path.join(__dirname, '../dist/chromeos-ime');
const SG = require('../shared/rli-suggest.js');
let fail = 0; const ok = (name, got, want) => { const g = JSON.stringify(got) === JSON.stringify(want); if (!g) fail++; console.log((g ? 'PASS ' : 'FAIL ') + name + (g ? '' : `  got ${JSON.stringify(got)} want ${JSON.stringify(want)}`)); };
function makeIme() {
  const L = {}; const on = n => ({ addListener: f => (L[n] = f) });
  const st = { text: '', cands: [], visible: false };
  const ime = { onActivate: on('act'), onFocus: on('focus'), onBlur: on('blur'), onDeactivated: on('deact'), onSurroundingTextChanged: on('sur'), onKeyEvent: on('key'), onCandidateClicked: on('cand'),
    commitText: ({ text }) => { st.text += text; return Promise.resolve(true); }, keyEventHandled: () => {},
    setCandidates: ({ candidates }) => { st.cands = candidates.map(c => c.candidate); },
    setCandidateWindowProperties: ({ properties }) => { if ('visible' in properties) st.visible = properties.visible; },
    deleteSurroundingText: ({ offset, length }) => { st.text = st.text.slice(0, st.text.length + offset) + st.text.slice(st.text.length + offset + length); return Promise.resolve(); } };
  const ctx = { console, Promise, chrome: { input: { ime }, storage: { local: { get(k, cb) { setTimeout(() => cb({})); }, set() {} } }, runtime: { getManifest: () => ({ version: "test" }) } }, TextEncoder, setTimeout, importScripts: (...f) => f.forEach(x => vm.runInContext(fs.readFileSync(path.join(DIR, x), 'utf8'), ctx)) };
  vm.createContext(ctx); vm.runInContext(fs.readFileSync(path.join(DIR, 'background.js'), 'utf8'), ctx);
  return { L, st };
}
const tick = () => new Promise(r => setImmediate(r));
(async () => {
  let { L, st } = makeIme(); L.act('rli_rohingya_phonetic'); L.focus({ contextID: 1, type: 'text' });
  for (const c of ['KeyR', 'KeyU']) { L.key('e', { type: 'keydown', code: c }, 1); await tick(); }
  ok('window shows the phone engine words', [st.visible, st.cands], [true, SG.bar(st.text).words]);
  const w = st.cands[0]; L.cand('rli_rohingya_phonetic', 0, 'left'); await tick(); await tick();
  ok('click replaces the word and adds a space', st.text, w + ' ');
  L.sur('rli_rohingya_phonetic', { text: st.text, focus: st.text.length, anchor: st.text.length }); await tick();
  ok('after the space the window hides', st.visible, false);
  for (const c of ['KeyB', 'KeyA']) { L.key('e', { type: 'keydown', code: c }, 2); await tick(); }
  const w2 = st.cands.slice(); ok('next word', w2, SG.bar(st.text).words);
  L.cand('rli_rohingya_phonetic', 1, 'left'); await tick(); await tick(); ok('second word picked', st.text, w + ' ' + w2[1] + ' ');
  ({ L, st } = makeIme()); L.focus({ contextID: 2, type: 'text' });
  for (const [c, s] of [['Digit4', 0], ['Equal', 1], ['Digit5', 0], ['Equal', 0]]) { L.key('e', { type: 'keydown', code: c, shiftKey: !!s }, 3); await tick(); }
  ok('4+5= shows the answer', st.cands, ['= \u{10D39}']); L.cand('rli_rohingya_phonetic', 0, 'left'); await tick(); await tick();
  ok('answer added after =', st.text, '\u{10D34}+\u{10D35}=\u{10D39}');
  ({ L, st } = makeIme()); L.focus({ contextID: 3, type: 'password' });
  for (const c of ['KeyR', 'KeyU']) { L.key('e', { type: 'keydown', code: c }, 4); await tick(); }
  ok('no suggestions in a password box', st.visible, false);
  console.log(fail ? `RESULT: ${fail} FAILED` : 'RESULT: all ChromeOS suggestion checks passed'); process.exit(fail ? 1 : 0);
})();

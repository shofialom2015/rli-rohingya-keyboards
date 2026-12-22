// Runs the COMPILED Keyman keyboard (build/rli_rohingya_phonetic.js, made by kmc) with a small stand-in for the
// KeymanWeb functions it calls, and checks it against the shared engine. Also checks every key of the touch layout against the phone keyboard pages.
const fs = require('fs'), path = require('path');
const RLI = require('../shared/rli-engine.js'); const D = RLI.data;
const KB = process.argv[2] || path.join(__dirname, '../keyman/rli_rohingya_phonetic/build/rli_rohingya_phonetic.js');
let platform = 'windows', kb = null;
const VK = { Space: 32, Enter: 13, Backquote: 192, Minus: 189, Equal: 187, BracketLeft: 219, BracketRight: 221, Backslash: 220, Semicolon: 186, Quote: 222, Comma: 188, Period: 190, Slash: 191 };
for (let i = 0; i < 26; i++) VK['Key' + String.fromCharCode(65 + i)] = 65 + i;
for (let i = 0; i < 10; i++) { VK['Digit' + i] = 48 + i; VK['Numpad' + i] = 96 + i; }
let matched = [];
const K = {
  KR(k) { kb = k; },
  KKM(e, m, vk) { return e.vk === vk && (m & 0x3F) === e.mods; },
  KFCM(n, t, pat) { const a = t.text; if (a.length < n) return false; const tail = a.slice(a.length - n);
    for (let i = 0; i < n; i++) { const p = pat[i]; if (typeof p === 'string') { if (p !== tail[i]) return false } else if (p.t === 'a') { if (![...p.a].includes(tail[i])) return false } else if (p.t === 'c') { if (p.c !== tail[i]) return false } else throw new Error('pattern ' + JSON.stringify(p)) }
    matched = tail; return true; },
  KDC(n, t) { t.text.splice(t.text.length - n, n); },
  KIO(_, store, idx, t) { t.text.push(matched[idx - 1]); },
  KO(_, t, s) { t.text.push(...s); },
  KIFS(sys, store, t) { if (sys !== 31) throw new Error('store ' + sys); return store === platform; },
};
global.keyman = { version: '18.0' }; global.KeymanWeb = K;
eval(fs.readFileSync(KB, 'utf8'));
function kmPress(t, code, mods) { // mods: 0x10 shift, 0x08 right alt, 0x04 left alt
  const e = { vk: VK[code], mods };
  const r = kb.gs(t, e);
  if (!r) { if (code === 'Space') t.text.push(' '); else if (code === 'Enter') t.text.push('\n'); else if (mods === 0 || mods === 0x10) throw new Error('unhandled ' + code + ' ' + mods); }
}
function engPress(a, code, shift, english, numpad) {
  /* KNOWN, DOCUMENTED DIFFERENCE: Keyman cannot add Sakin on Enter (a Keyman rule cannot pass Enter on after
     adding text, so an Enter rule could swallow the new line). Keyman adds it on space and punctuation only. */
  if (code === 'Enter') { a.push('\n'); return; }
  const r = RLI.press(code, shift, english, a.join(''), false, numpad);
  if (!r) return; a.push(...r.text); if (r.pass) a.push(code === 'Space' ? ' ' : '\n');
}
let S = 11; const R = () => { S = (S * 1103515245 + 12345) % 2147483648; return S / 2147483648 }; const pick = x => x[Math.floor(R() * x.length)];
const CODES = Object.keys(D.layout); let bad = 0, presses = 0;
for (const plat of ['windows', 'macosx', 'linux']) {
  platform = plat;
  for (let run = 0; run < 15; run++) {
    const t = { text: [] }, a = [], ops = [];
    for (let i = 0; i < 300; i++) {
      const r = R(); let code, sh = false, en = false, np = false;
      if (r < .12) code = 'Space'; else if (r < .15) code = 'Enter'; else if (r < .2) { code = 'Numpad' + Math.floor(R() * 10); np = true }
      else { code = pick(CODES); sh = R() < .35; en = R() < .1; }
      const altBit = en ? (plat === 'macosx' && R() < .5 ? 0x04 : 0x08) : 0;
      kmPress(t, code, (sh ? 0x10 : 0) | altBit); engPress(a, code, sh, en, np); ops.push((en ? 'Alt+' : '') + (sh ? 'Shift+' : '') + code); presses++;
    }
    if (t.text.join('') !== a.join('')) { bad++; console.log(plat, 'run', run, 'DIFFERENT\n', ops.join(' '), '\n km ', JSON.stringify(t.text.join('')), '\n eng', JSON.stringify(a.join(''))); }
  }
}
// Left Alt must NOT type English on Windows and Linux (it stays the system's shortcut key)
platform = 'windows'; { const t = { text: [] }; const r = kb.gs(t, { vk: 65, mods: 0x04 }); if (r || t.text.length) { bad++; console.log('left Alt+A was taken on Windows'); } }
console.log(`desktop: ${presses} key presses on Windows, Mac and Linux rules, ${bad ? bad + ' DIFFERENT' : 'all identical to the engine'}`);

// ---- touch layout: every key on every page types what the phone keyboard types ----
const TL = kb.KVKL.phone; let tbad = 0, tkeys = 0;
const DG = [...Array(9)].map((_, i) => String.fromCodePoint(0x10D31 + i)).concat(String.fromCodePoint(0x10D30));
const MIRP = { '(': ')', ')': '(', '[': ']', ']': '[', '{': '}', '}': '{', '<': '>', '>': '<' };
const vkOf = id => ({ K_SPACE: 32, K_ENTER: 13, K_BKQUOTE: 192, K_HYPHEN: 189, K_EQUAL: 187, K_LBRKT: 219, K_RBRKT: 221, K_BKSLASH: 220, K_COLON: 186, K_QUOTE: 222, K_COMMA: 188, K_PERIOD: 190, K_SLASH: 191 })[id] ?? (/^K_[A-Z]$/.test(id) ? id.charCodeAt(2) : /^K_[0-9]$/.test(id) ? 48 + +id[2] : null);
function touchType(key, layerId) {
  const t = { text: [String.fromCodePoint(0x10D01)] }; // Ba before, so separators must add Sakin
  if (/^U_/.test(key.id)) return t.text.concat(String.fromCodePoint(parseInt(key.id.slice(2), 16))).join('');
  const lay = key.layer || layerId; const vk = vkOf(key.id); if (vk === null) return null;
  platform = 'android'; const r = kb.gs(t, { vk, mods: lay === 'shift' ? 0x10 : 0 }); if (!r && key.id === 'K_SPACE') t.text.push(' ');
  return t.text.join('');
}
const want = (label, ch) => { const pre = String.fromCodePoint(0x10D01); if (ch === '') return pre; return pre + (ch === ' ' || D.seps.includes(ch) ? D.sakin : '') + ch; };
for (const L of TL.layer) for (const row of L.row) for (const key of row.key) {
  if (!key.id || /^(K_SHIFT|K_BKSP|K_NUMLOCK|K_LOWER|K_LOPT|K_ENTER|T_)/.test(key.id)) continue;
  let expect;
  if (L.id === 'default' || L.id === 'shift') {
    if (key.id === 'K_SPACE') expect = want('', ' ');
    else { const code = Object.keys(D.layout).find(c => vkOf(key.id) === VK[c]); const v = D.layout[code][L.id === 'shift' && key.layer !== 'default' ? 1 : 0] || ''; expect = want(key.text, v);
      const face = v && /[\u{10D24}-\u{10D27}]/u.test(v) ? '\u25CC' + v : v; if ((key.text || '') !== face) { tbad++; console.log('label', L.id, key.id, key.text, 'should be', face); } }
  } else if (key.id === 'K_SPACE') expect = want('', ' ');
  else { const lbl = key.text; expect = want(lbl, MIRP[lbl] || lbl); }
  const got = touchType(key, L.id); tkeys++;
  if (got !== expect) { tbad++; console.log('touch', L.id, key.id, JSON.stringify(key.text), 'types', JSON.stringify(got), 'want', JSON.stringify(expect)); }
  for (const sk of key.sk || []) { tkeys++; const g = touchType(sk, L.id), w = want(sk.text, sk.text); if (g !== w) { tbad++; console.log('hold', key.id, sk.text, g, w); } }
}
// page shape: rows of 10 units, as on the Android keyboard
for (const L of TL.layer) for (const row of L.row) { const w = row.key.reduce((s, k) => s + (+(k.width || 100)) + (+(k.pad || 0)), 0); if (w !== 1000) { tbad++; console.log('row width', L.id, row.id, w); } }
console.log(`touch: ${tkeys} keys and hold keys on 4 pages, ${tbad ? tbad + ' PROBLEMS' : 'all type exactly what the phone keyboard types; every row is 10 units'}`);
process.exit(bad || tbad ? 1 : 0);

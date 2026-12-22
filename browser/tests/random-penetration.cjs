// Random penetration test: random keys in every situation, for as long as asked (10 minutes by default).
// Usage: node tests/random-penetration.cjs <mode> <seconds> [seed]
//   mode engine   : the shared engine alone, every key, every box type, caret anywhere
//   mode chromeos : the ChromeOS input method (stand-in chrome.input.ime) vs the engine
//   mode ext      : the real browser extension in Chromium: textarea, input, contenteditable, password, email, url,
//                   search; caret moved with arrows/Home/End/clicks; Backspace; suggestion picks; Escape
//   mode kmw      : the compiled Keyman keyboard in the real KeymanWeb 18 engine (needs http://localhost:8765)
// Every mode checks, after EVERY key press:
//   1. no hidden direction marks ever (U+200E, U+200F, U+061C, U+202A-202E, U+2066-2069)
//   2. the Sakin key types a Sakin wherever it is pressed (no mark restrictions)
//   3. no page or script errors
// and, where the text is not edited by hand, that the whole text equals the engine's.
const fs = require('fs'), path = require('path'), vm = require('vm');
const RLI = require('../shared/rli-engine.js'); const D = RLI.data;
const [mode, secs = '600', seed0 = '7'] = process.argv.slice(2); const END = Date.now() + (+secs) * 1000;
let S = +seed0; const R = () => { S = (S * 1103515245 + 12345) % 2147483648; return S / 2147483648 }; const pick = a => a[Math.floor(R() * a.length)];
const CODES = Object.keys(D.layout);
// independent oracle: the 15 letters that take Sakin
const FIFTEEN = [0x10D01, 0x10D02, 0x10D03, 0x10D04, 0x10D07, 0x10D08, 0x10D09, 0x10D0A, 0x10D0F, 0x10D10, 0x10D12, 0x10D13, 0x10D16, 0x10D17, 0x10D19].map(c => String.fromCodePoint(c));
const SAKIN = '\u{10D22}', THOSSI = '\u{10D27}', HIDDEN = /[\u200E\u200F\u061C\u202A-\u202E\u2066-\u2069]/;
const sakinAllowed = before => true;
const isSakinKey = (code, sh, en) => !en && sh && D.layout[code] && D.layout[code][1] === SAKIN;
let picks = 0, presses = 0, sakinKeys = 0, sakinTyped = 0, sakinRefused = 0, fails = 0, runs = 0; const failLog = [];
const fail = (msg) => { fails++; if (failLog.length < 20) failLog.push(msg); };
// one random key: weighted so the Sakin key, Thossi and the 15/13 letters meet in every order
function randKey(opts = {}) {
  const r = R();
  if (r < .16) return { code: 'KeyQ', sh: true, en: false };                                   // Sakin key
  if (r < .22) return { code: 'KeyV', sh: true, en: false };                                   // Thossi
  if (r < .32) return { code: 'Space', sh: false, en: false };
  if (r < .35) return { code: 'Enter', sh: false, en: false };
  if (r < .40) return { code: pick(['Comma', 'Period', 'Semicolon', 'Slash', 'Digit1']), sh: R() < .5, en: false };
  if (r < .44) return { code: 'Numpad' + Math.floor(R() * 10), sh: false, en: false, np: true };
  if (r < .48) return { code: pick(CODES), sh: R() < .4, en: true };                             // AltGr English
  if (opts.edit && r < .56) return { code: pick(['Backspace', 'ArrowLeft', 'ArrowRight', 'Home', 'End', 'Escape']), sh: false, en: false, edit: true };
  return { code: pick(CODES), sh: R() < .35, en: false };
}
function checkText(where, t) { if (HIDDEN.test(t)) fail(`${where}: hidden direction mark in ${JSON.stringify(t)}`); }
function checkSakinKey(where, before, inserted) {
  sakinKeys++; const ok = sakinAllowed(before);
  if (ok && inserted !== SAKIN) fail(`${where}: Sakin key refused after allowed text ${JSON.stringify(before.slice(-4))} (typed ${JSON.stringify(inserted)})`);
  if (!ok && inserted !== '') fail(`${where}: Sakin key typed ${JSON.stringify(inserted)} after ${JSON.stringify(before.slice(-4))}`);
  if (inserted === SAKIN) sakinTyped++; else sakinRefused++;
}
function report() {
  const line = `${mode}: ${runs} runs, ${presses} key presses, ${picks} suggestion picks, Sakin key pressed ${sakinKeys} times (typed ${sakinTyped}, correctly refused ${sakinRefused}), ${fails ? fails + ' FAILURES' : '0 failures'}`;
  console.log(line); failLog.forEach(f => console.log('  ' + f)); return line;
}

// ---------- engine: caret anywhere in random text, every box type ----------
function engineMode() {
  while (Date.now() < END) {
    runs++; let text = []; let caret = 0; const plain = R() < .3;
    for (let i = 0; i < 300; i++) {
      const k = randKey(); presses++;
      if (R() < .05) caret = Math.floor(R() * (text.length + 1));                                // caret moves
      const before = text.slice(0, caret).join('');
      let e; try { e = RLI.press(k.code, k.sh, k.en, before, plain, !!k.np); } catch (x) { fail('engine threw ' + x.message); continue; }
      if (!e) continue;
      const ins = [...e.text, ...(e.pass ? [k.code === 'Space' ? ' ' : '\n'] : [])];
      if (isSakinKey(k.code, k.sh, k.en)) checkSakinKey('engine', before, e.text);
      text.splice(caret, 0, ...ins); caret += ins.length; checkText('engine', text.join(''));
    }
  }
}

// ---------- ChromeOS input method ----------
async function chromeosMode() {
  const DIR = path.join(__dirname, '../dist/chromeos-ime');
  function makeIme() {
    const L = {}; const on = n => ({ addListener: f => (L[n] = f) }); const st = { text: '', handled: {} };
    const ime = { onFocus: on('focus'), onBlur: on('blur'), onDeactivated: on('deact'), onSurroundingTextChanged: on('sur'), onKeyEvent: on('key'), onCandidateClicked: on('cand'),
      commitText: ({ text }) => { st.text += text; return Promise.resolve(true); }, keyEventHandled: (id, r) => { st.handled[id] = r; },
      setCandidates: () => Promise.resolve(true), setCandidateWindowProperties: () => Promise.resolve(true),
      deleteSurroundingText: ({ offset, length }) => { st.text = st.text.slice(0, st.text.length + offset) + st.text.slice(st.text.length + offset + length); return Promise.resolve(true); } };
    const ctx = { console, Promise, chrome: { input: { ime }, storage: { local: { get(k, cb) { setTimeout(() => cb({})); }, set() {} } }, runtime: { getManifest: () => ({ version: "test" }) } }, TextEncoder, setTimeout, importScripts: (...f) => f.forEach(x => vm.runInContext(fs.readFileSync(path.join(DIR, x), 'utf8'), ctx)) };
    vm.createContext(ctx); vm.runInContext(fs.readFileSync(path.join(DIR, 'background.js'), 'utf8'), ctx); return { L, st };
  }
  let rid = 0;
  while (Date.now() < END) {
    runs++; const type = pick(['text', 'text', 'password', 'email', 'url', 'number', 'search']);
    const { L, st } = makeIme(); L.focus({ contextID: 1, type }); const sur = () => L.sur && L.sur('e', { text: st.text, focus: st.text.length, anchor: st.text.length });
    for (let i = 0; i < 200; i++) {
      const k = randKey(); presses++; const before = st.text;
      if (k.en) L.key('e', { type: 'keydown', code: 'AltRight', altKey: true }, ++rid);
      let res; try { res = L.key('e', { type: 'keydown', code: k.code, key: k.np ? k.code.slice(6) : 'x', shiftKey: k.sh, altKey: k.en }, ++rid); } catch (x) { fail('chromeos threw ' + x.message); continue; }
      if (k.en) L.key('e', { type: 'keyup', code: 'AltRight' }, ++rid);
      await new Promise(r => setImmediate(r));
      const passed = res === false || (res === undefined && st.handled[rid] === false);
      if (passed && (k.code === 'Space' || k.code === 'Enter')) st.text += k.code === 'Space' ? ' ' : '\n';
      sur();
      const e = RLI.press(k.code, k.sh, k.en, before, ['password', 'number', 'tel'].includes(type), !!k.np);
      const want = before + (e ? e.text + (e.pass ? (k.code === 'Space' ? ' ' : '\n') : '') : '');
      if (e && st.text !== want) fail(`chromeos ${type}: ${k.code}${k.sh ? '+Shift' : ''} after ${JSON.stringify(before.slice(-3))} gave ${JSON.stringify(st.text.slice(-3))} want ${JSON.stringify(want.slice(-3))}`);
      if (isSakinKey(k.code, k.sh, k.en)) checkSakinKey('chromeos ' + type, before, st.text.slice(before.length));
      checkText('chromeos', st.text);
      if (st.text !== want) st.text = want;
    }
  }
}

// ---------- real extension in Chromium ----------
async function extMode() {
  const { chromium } = require('playwright'); const EXT = path.join(__dirname, '../dist/chromium');
  const ctx = await chromium.launchPersistentContext(fs.mkdtempSync('/tmp/pw-'), { headless: true, channel: 'chromium', args: [`--disable-extensions-except=${EXT}`, `--load-extension=${EXT}`] });
  let [sw] = ctx.serviceWorkers(); if (!sw) sw = await ctx.waitForEvent('serviceworker'); const id = sw.url().split('/')[2];
  const p = await ctx.newPage(); const errs = []; p.on('pageerror', e => errs.push(e.message));
  await p.goto('file://' + path.join(__dirname, 'blank.html'));
  await p.evaluate(() => { for (const t of ['email', 'search']) { const i = document.createElement('input'); i.type = t; i.id = 'x' + t; document.body.appendChild(i); } });
  const pop = await ctx.newPage(); await pop.goto(`chrome-extension://${id}/popup.html`); await pop.click('#sw'); await pop.close(); await p.bringToFront();
  const BOXES = ['#t', '#i', '#ce', '#pw', '#u', '#xemail', '#xsearch'];
  const state = sel => p.evaluate(s => {
    const el = document.querySelector(s);
    if (el.isContentEditable) { const sel = getSelection(); let before = ''; if (sel.rangeCount) { const r = document.createRange(); r.selectNodeContents(el); r.setEnd(sel.anchorNode, sel.anchorOffset); before = r.toString(); } return { all: el.textContent.replace(/\u00a0/g, ' '), before: before.replace(/\u00a0/g, ' ') }; }
    let c; try { c = el.selectionStart; } catch (e) { c = null; } if (c === null) c = el.value.length;
    return { all: el.value, before: el.value.slice(0, c) };
  }, sel);
  while (Date.now() < END) {
    runs++; const box = pick(BOXES);
    await p.evaluate(s => { const e = document.querySelector(s); if (e.isContentEditable) e.textContent = ''; else e.value = ''; }, box); await p.focus(box);
    let tail = '';
    for (let i = 0; i < 80 && Date.now() < END; i++) {
      const k = randKey({ edit: box !== '#xemail' }); presses++; if (k.en && box === '#xemail') continue; /* email boxes do not report the caret, so the caret stays at the end there */
      if (R() < .08 && box !== '#xemail') { // click a word in the suggestion bar when it shows
        const xy = await p.evaluate(() => { const h = document.querySelector('rli-rohingya-phonetic-suggestions'); if (!h || !h.shadowRoot || h.style.display === 'none') return null; const b = [...h.shadowRoot.querySelectorAll('button')]; if (!b.length) return null; const r = b[Math.floor(Math.random() * b.length)].getBoundingClientRect(); return r.width ? [r.x + r.width / 2, r.y + r.height / 2] : null; });
        let n = 0; if (xy) { await p.mouse.click(xy[0], xy[1]); picks++; n = 1; }
        /* the bar can hide between finding it and the click; then the click lands on the page and the box loses focus */
        if (!(await p.evaluate(sel => document.activeElement === document.querySelector(sel), box))) await p.focus(box);
        if (n) { const s = await state(box); checkText('ext pick', s.all); }
      }
      const s0 = await state(box); if (box === '#xemail') s0.before += tail; /* email boxes hide trailing spaces */
      const name = (k.sh ? 'Shift+' : '') + k.code;
      if (k.en) { await p.keyboard.down('AltRight'); await p.keyboard.press(name); await p.keyboard.up('AltRight'); }
      else if (k.np) await p.evaluate(([s, code]) => { const e = document.querySelector(s); e.dispatchEvent(new KeyboardEvent('keydown', { code, key: code.slice(6), bubbles: true, cancelable: true })); }, [box, k.code]);
      else await p.keyboard.press(name);
      const s1 = await state(box); checkText('ext ' + box, s1.all);
      if (box === '#xemail') { const t0 = tail; if (k.code === 'Space') tail += ' '; else if (s1.all !== s0.all) tail = ''; s1.tailBefore = t0; }
      if (isSakinKey(k.code, k.sh, k.en)) {
        const b1 = box === '#xemail' ? s1.before + (s1.all !== s0.all ? '' : s1.tailBefore) : s1.before;
        /* what was inserted at the caret: whole text = before + inserted + after (the caret may snap past a joining mark) */
        const after0 = box === '#xemail' ? '' : s0.all.slice(s0.before.length - (box === '#xemail' ? tail.length : 0));
        const all1 = box === '#xemail' ? b1 : s1.all;
        const ins = all1.startsWith(s0.before) && all1.endsWith(after0) && all1.length >= s0.before.length + after0.length ? all1.slice(s0.before.length, all1.length - after0.length) : '?';
        checkSakinKey('ext ' + box, s0.before, ins);
      }
    }
  }
  if (errs.length) errs.slice(0, 5).forEach(e => fail('page error: ' + e));
  await ctx.close();
}

// ---------- compiled Keyman keyboard in the real KeymanWeb engine ----------
async function kmwMode() {
  const { chromium } = require('playwright'); const b = await chromium.launch(); const p = await b.newPage(); const errs = []; p.on('pageerror', e => errs.push(e.message));
  await p.goto('http://localhost:8765/index.html'); await p.waitForFunction(() => window.ready === true || window.ready === 'ok' || !!window.ready, null, { timeout: 30000 });
  while (Date.now() < END) {
    runs++; await p.$eval('#t', t => t.value = ''); await p.click('#t'); const a = [];
    for (let i = 0; i < 100 && Date.now() < END; i++) {
      const k = randKey(); if (k.np) continue; presses++;
      const before = a.join(''); const name = (k.en ? 'AltRight+' : '') + (k.sh ? 'Shift+' : '') + k.code; await p.keyboard.press(name);
      const got = await p.$eval('#t', t => t.value); checkText('keyman', got);
      /* known Keyman limit: a rule cannot pass Enter on, so Keyman adds no Sakin on Enter (documented) */
      const e = RLI.press(k.code, k.sh, k.en, before, k.code === 'Enter', false); if (e) { a.push(...e.text); if (e.pass) a.push(k.code === 'Space' ? ' ' : '\n'); }
      if (isSakinKey(k.code, k.sh, k.en)) checkSakinKey('keyman', before, got.startsWith(before) ? got.slice(before.length) : '?');
      if (got !== a.join('')) { fail(`keyman: after ${name} got ${JSON.stringify(got.slice(-4))} engine ${JSON.stringify(a.join('').slice(-4))}`); a.length = 0; a.push(...got); }
    }
  }
  if (errs.length) errs.slice(0, 5).forEach(e => fail('page error: ' + e));
  await b.close();
}

(async () => {
  const t0 = Date.now();
  if (mode === 'engine') engineMode(); else if (mode === 'chromeos') await chromeosMode(); else if (mode === 'ext') await extMode(); else if (mode === 'kmw') await kmwMode(); else throw new Error('mode?');
  const line = report() + `, ${Math.round((Date.now() - t0) / 1000)} s`;
  fs.appendFileSync(path.join(__dirname, 'random-penetration-result.txt'), new Date().toISOString() + ' ' + line + '\n' + failLog.map(f => '  ' + f + '\n').join(''));
  process.exit(fails ? 1 : 0);
})();

// Word suggestions in the browser extension (real Chromium): the bar shows the same words as the phone engine,
if (!require('fs').existsSync(require('path').join(__dirname, '../shared/words.txt'))) { console.log('SKIP: needs the word list in shared/words.txt'); process.exit(0); }
// picking a word replaces the word being typed and adds a space, "4+5=" shows the answer, no bar in password
// boxes or when OFF, Escape hides it, rich editors work.
const { chromium } = require('playwright'); const fs = require('fs');
const EXT = require('path').resolve(process.argv[2] || require('path').join(__dirname, '../dist/chromium'));
const SG = require('../shared/rli-suggest.js');
let fail = 0; const ok = (name, got, want) => { const g = JSON.stringify(got) === JSON.stringify(want); if (!g) fail++; console.log((g ? 'PASS ' : 'FAIL ') + name + (g ? '' : `  got ${JSON.stringify(got)} want ${JSON.stringify(want)}`)); };
(async () => {
  const ctx = await chromium.launchPersistentContext(fs.mkdtempSync('/tmp/pw-'), { headless: true, channel: 'chromium', viewport: { width: 1000, height: 700 }, args: [`--disable-extensions-except=${EXT}`, `--load-extension=${EXT}`] });
  let [sw] = ctx.serviceWorkers(); if (!sw) sw = await ctx.waitForEvent('serviceworker');
  await sw.evaluate(() => new Promise(r => chrome.storage.local.set({ on: true }, r)));
  const p = await ctx.newPage(); await p.goto('file://' + require('path').join(__dirname, 'blank.html')); await p.waitForTimeout(300);
  const val = sel => p.$eval(sel, e => e.value !== undefined ? e.value : e.textContent);
  const shown = () => p.evaluate(() => { const h = document.querySelector('rli-rohingya-phonetic-suggestions'); if (!h || h.style.display === 'none') return []; return [...h.shadowRoot.querySelectorAll('button')].map(b => b.textContent); });
  const clickWord = i => p.evaluate(i => { const h = document.querySelector('rli-rohingya-phonetic-suggestions'); const b = h.shadowRoot.querySelectorAll('button')[i]; const r = b.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; }, i).then(([x, y]) => p.mouse.click(x, y));
  const typeIn = async (sel, keys) => { await p.click(sel); for (const k of keys) await p.keyboard.press(k); await p.waitForTimeout(120); };
  // 1. textarea: R U
  await typeIn('#t', ['KeyR', 'KeyU']);
  ok('bar shows the phone engine words for Ra U', await shown(), SG.bar(await val('#t')).words);
  const first = (await shown())[0];
  await clickWord(0); await p.waitForTimeout(120);
  ok('picking the first word replaces the word and adds a space', await val('#t'), first + ' ');
  ok('focus stays in the text box', await p.evaluate(() => document.activeElement.id), 't');
  // 2. second word after text
  await p.keyboard.press('KeyB'); await p.keyboard.press('KeyA'); await p.waitForTimeout(120);
  const w2 = await shown(); ok('bar for the next word', w2, SG.bar(await val('#t')).words);
  if (w2.length > 1) { await clickWord(1); await p.waitForTimeout(120); ok('picking the second word', await val('#t'), first + ' ' + w2[1] + ' '); }
  // 3. Escape hides
  await p.keyboard.press('KeyK'); await p.waitForTimeout(120); const hadK = (await shown()).length > 0;
  await p.keyboard.press('Escape'); await p.waitForTimeout(80); ok('Escape hides the bar', [hadK, (await shown()).length], [true, 0]);
  // 4. arithmetic with Rohingya digits
  await p.$eval('#t', e => e.value = ''); await typeIn('#t', ['Digit4', 'Shift+Equal', 'Digit5', 'Equal']);
  ok('4+5= shows the answer', await shown(), ['= \u{10D39}']);
  await clickWord(0); await p.waitForTimeout(120); ok('picking the answer adds it after =', await val('#t'), '\u{10D34}+\u{10D35}=\u{10D39}');
  // 5. rich editor
  await typeIn('#ce', ['KeyR', 'KeyU']);
  const wc = await shown(); ok('rich editor: bar shows the words', wc, SG.bar(await val('#ce')).words);
  await clickWord(0); await p.waitForTimeout(120); ok('rich editor: picking replaces the word', (await val('#ce')).replace(/\u00a0/g, ' '), wc[0] + ' ');
  // 6. password box: no bar
  await typeIn('#pw', ['KeyR', 'KeyU']); ok('no suggestions in a password box', await shown(), []);
  // 7. moving to another box hides it; OFF hides it
  await typeIn('#t', ['KeyR', 'KeyU']); const before = (await shown()).length;
  await sw.evaluate(() => new Promise(r => chrome.storage.local.set({ on: false }, r))); await p.waitForTimeout(200);
  ok('switching OFF hides the bar', [before > 0, (await shown()).length], [true, 0]);
  await p.screenshot({ path: require('path').join(require('os').tmpdir(), 'ext-suggest-last.png') });
  // 8. the bar sits under the box, inside the window
  await sw.evaluate(() => new Promise(r => chrome.storage.local.set({ on: true }, r))); await p.waitForTimeout(200);
  await p.$eval('#t', e => e.value = ''); await typeIn('#t', ['KeyR', 'KeyU']);
  const pos = await p.evaluate(() => { const h = document.querySelector('rli-rohingya-phonetic-suggestions').getBoundingClientRect(); const t = document.getElementById('t').getBoundingClientRect(); return { under: h.top >= t.bottom, right: Math.abs(h.right - t.right) < 2 || h.right <= innerWidth, inside: h.left >= 0 && h.bottom <= innerHeight }; });
  ok('bar is under the box and inside the window', pos, { under: true, right: true, inside: true });
  await p.screenshot({ path: require('path').join(require('os').tmpdir(), 'suggestions-bar.png'), clip: { x: 0, y: 0, width: 1000, height: 420 } });
  await ctx.close();
  console.log(fail ? `RESULT: ${fail} FAILED` : 'RESULT: all suggestion checks passed'); process.exit(fail ? 1 : 0);
})();

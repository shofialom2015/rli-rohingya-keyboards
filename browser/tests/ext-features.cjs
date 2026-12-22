// Feature checks of the browser extension in real Chromium: every kind of text box, ON/OFF, shortcuts, number pad.
const { chromium } = require('playwright'); const fs = require('fs');
const EXT = require('path').resolve(process.argv[2] || require('path').join(__dirname, '../dist/chromium'));
const B = '\u{10D01}', A = '\u{10D1D}', T = '\u{10D03}', SK = '\u{10D22}';
let fail = 0; const ok = (name, got, want) => { const g = got === want; if (!g) fail++; console.log((g ? 'PASS ' : 'FAIL ') + name + (g ? '' : `  got ${JSON.stringify(got)} want ${JSON.stringify(want)}`)); };
(async () => {
  const ctx = await chromium.launchPersistentContext(fs.mkdtempSync('/tmp/pw-'), { headless: true, channel: 'chromium', args: [`--disable-extensions-except=${EXT}`, `--load-extension=${EXT}`] });
  let [sw] = ctx.serviceWorkers(); if (!sw) sw = await ctx.waitForEvent('serviceworker');
  const id = sw.url().split('/')[2];
  const p = await ctx.newPage(); await p.goto('file://' + require('path').join(__dirname, 'blank.html'));
  const val = sel => p.$eval(sel, e => e.value !== undefined ? e.value : e.textContent);
  const typeIn = async (sel, keys) => { await p.click(sel); for (const k of keys) await p.keyboard.press(k); };
  // OFF by default
  await typeIn('#t', ['KeyB', 'KeyA']); ok('off by default: plain English', await val('#t'), 'ba');
  await p.$eval('#t', e => e.value = '');
  // turn ON with the popup switch
  const pop = await ctx.newPage(); await pop.goto(`chrome-extension://${id}/popup.html`); await pop.click('#sw');
  ok('popup shows ON', await pop.$eval('#lab', e => e.textContent), 'Keyboard is ON');
  ok('toolbar badge ON', await sw.evaluate(() => chrome.action.getBadgeText({})), 'ON'); await pop.close();
  await p.bringToFront(); await p.waitForTimeout(200);
  await typeIn('#t', ['KeyB', 'KeyA', 'KeyT', 'Space']); ok('textarea: Ba A Tha + space adds Sakin', await val('#t'), B + A + T + SK + ' ');
  await typeIn('#i', ['KeyB', 'Comma']); ok('input: Ba + ، adds Sakin before the comma', await val('#i'), B + SK + '\u060C');
  await typeIn('#pw', ['KeyB', 'Space']); ok('password box: no automatic Sakin', await val('#pw'), B + ' ');
  await typeIn('#u', ['KeyB', 'Period']); ok('web address box types like a text box, with automatic Sakin', await val('#u'), B + SK + '\u06D4');
  await p.evaluate(() => { const i = document.createElement('input'); i.type = 'email'; i.id = 'em'; document.body.appendChild(i); });
  await typeIn('#em', ['KeyB', 'Period']); ok('email box types like a text box, with automatic Sakin', await val('#em'), B + SK + '\u06D4');
  await typeIn('#ce', ['KeyB', 'KeyA', 'KeyT', 'Space', 'KeyK']); ok('contenteditable (rich editors)', (await val('#ce')).replace(/\u00a0/g, ' '), B + A + T + SK + ' \u{10D11}');
  await typeIn('#t', ['Shift+KeyP']); ok('Shift + key with no second letter types nothing', await val('#t'), B + A + T + SK + ' ');
  await typeIn('#t', ['Backquote', 'Shift+Backquote']); ok('` key types nothing in Rohingya', await val('#t'), B + A + T + SK + ' ');
  await p.$eval('#t', e => e.value = '');
  await p.keyboard.down('AltRight'); await p.keyboard.press('KeyH'); await p.keyboard.press('KeyI'); await p.keyboard.press('Backquote'); await p.keyboard.up('AltRight');
  ok('AltGr (right Alt) types English', await val('#t'), 'hi`');
  await p.keyboard.press('KeyB'); await p.keyboard.press('Shift+Digit9'); await p.keyboard.press('BracketLeft');
  ok('mirrored brackets', await val('#t'), 'hi`' + B + ')]');
  await p.keyboard.press('Control+A'); await p.keyboard.press('Delete'); ok('Ctrl+A still selects all (shortcuts pass)', await val('#t'), '');
  await p.$eval('#t', e => { e.focus(); for (const [code, key] of [['Numpad1', '1'], ['Numpad0', '0']]) e.dispatchEvent(new KeyboardEvent('keydown', { code, key, bubbles: true, cancelable: true })); });
  ok('number pad with Num Lock on types Rohingya digits', await val('#t'), '\u{10D31}\u{10D30}');
  // Undo keeps working (insertText)
  await p.$eval('#t', e => e.value = ''); await typeIn('#t', ['KeyB', 'KeyA']); await p.keyboard.press('Control+Z');
  ok('Ctrl+Z undoes typing, like any keyboard', await val('#t'), '');
  // shortcut Alt+Shift+K is registered (Alt+Shift+R is taken by Chrome itself)
  const cmds = await sw.evaluate(() => new Promise(r => chrome.commands.getAll(r)));
  ok('shortcut registered', cmds.filter(c => c.name === 'toggle-rli').map(c => c.name + ':' + c.shortcut).join(), 'toggle-rli:Alt+Shift+K');
  // turn OFF
  await sw.evaluate(() => chrome.storage.local.set({ on: false })); await p.waitForTimeout(200);
  await p.$eval('#t', e => e.value = ''); await typeIn('#t', ['KeyB']); ok('OFF: back to the normal keyboard', await val('#t'), 'b');
  // iframe
  await sw.evaluate(() => chrome.storage.local.set({ on: true })); await p.waitForTimeout(200);
  await p.setContent('<iframe srcdoc="<textarea id=x></textarea>"></iframe>'); await p.waitForTimeout(500);
  const f = p.frames()[1]; await f.click('#x'); await p.keyboard.press('KeyB'); ok('text box inside a frame', await f.$eval('#x', e => e.value), B);
  console.log(fail ? `RESULT: ${fail} FAILED` : 'RESULT: all checks passed'); await ctx.close(); process.exit(fail ? 1 : 0);
})().catch(e => { console.error(e); process.exit(2); });

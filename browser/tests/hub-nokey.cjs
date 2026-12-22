// With shared/hub-keys.txt empty (as shipped until the hub key is added), the built extension sends nothing:
// no request leaves the browser while the keyboard is switched on, used, and the popup is opened.
// Usage: node tests/hub-nokey.cjs [dist/chromium]
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path');
const EXT = path.resolve(process.argv[2] || path.join(__dirname, '../dist/chromium'));
(async () => {
  const ctx = await chromium.launchPersistentContext(fs.mkdtempSync('/tmp/pw-'), { headless: true, channel: 'chromium', args: [`--disable-extensions-except=${EXT}`, `--load-extension=${EXT}`] });
  const out = []; ctx.on('request', r => { const u = r.url(); if (!/^(chrome-extension|file|data|about):/.test(u)) out.push(r.method() + ' ' + u); });
  let [sw] = ctx.serviceWorkers(); if (!sw) sw = await ctx.waitForEvent('serviceworker');
  const id = sw.url().split('/')[2];
  await sw.evaluate(() => new Promise(r => chrome.storage.local.set({ on: true }, r)));
  const p = await ctx.newPage(); await p.goto('file://' + path.join(__dirname, 'blank.html'));
  await p.click('#t'); for (const k of ['KeyR', 'KeyU', 'Space', 'KeyB', 'KeyA']) await p.keyboard.press(k);
  const pop = await ctx.newPage(); await pop.goto(`chrome-extension://${id}/popup.html`); await pop.waitForTimeout(3000);
  const keys = await sw.evaluate(() => new Promise(r => chrome.storage.local.get(null, r)));
  const keyCount = await sw.evaluate(() => (typeof RLI_HUB_KEYS === 'undefined' ? -1 : RLI_HUB_KEYS.length));
  await ctx.close();
  const pass = out.length === 0 && keyCount === 0;
  console.log(`hub keys built in: ${keyCount}; requests leaving the browser: ${out.length} ${JSON.stringify(out)}; stored keys: ${JSON.stringify(Object.keys(keys))}`);
  console.log(pass ? 'RESULT: no key, nothing sent' : 'RESULT: FAILED');
  process.exit(pass ? 0 : 1);
})();

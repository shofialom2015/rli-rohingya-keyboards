const { chromium } = require('playwright'); const RLI = require('../shared/rli-engine.js');
const CODES = Object.keys(RLI.data.layout);
let S = 3; const R = () => { S = (S * 1103515245 + 12345) % 2147483648; return S / 2147483648 }; const pick = a => a[Math.floor(R() * a.length)];
(async () => { const b = await chromium.launch(); const p = await b.newPage(); const errs=[]; p.on('pageerror', e => errs.push(e.message));
  await p.goto('http://localhost:8765/index.html'); console.log('active', await p.evaluate(() => window.ready).catch(e => 'ERR ' + e));
  let bad = 0, n = 0;
  for (let run = 0; run < 10; run++) {
    await p.$eval('#t', t => t.value = ''); await p.click('#t');
    const a = [], ops = [];
    for (let i = 0; i < 100; i++) {
      const r = R(); let code, sh = false, en = false;
      if (r < .13) code = 'Space'; else { code = pick(CODES); sh = R() < .35; en = R() < .08; }
      const k = (en ? 'AltRight+' : '') + (sh ? 'Shift+' : '') + code; ops.push(k); await p.keyboard.press(k); n++;
      const e = RLI.press(code, sh, en, a.join(''), false, false); if (e) { a.push(...e.text); if (e.pass) a.push(' '); }
    }
    const got = await p.$eval('#t', t => t.value);
    if (got !== a.join('')) { bad++; console.log('run', run, 'DIFF\n', ops.join(' '), '\n kmw', JSON.stringify(got), '\n eng', JSON.stringify(a.join(''))); }
  }
  console.log(`KeymanWeb 18.0.255 real engine: ${n} key presses, ${bad ? bad + ' runs DIFFERENT' : 'all identical to the engine'}`, errs.slice(0,3));
  await b.close(); })();

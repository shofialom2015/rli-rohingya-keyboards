// Suggestion pick in email, web address (url) and search boxes. Email boxes hide the trailing space from pages.
if (!require('fs').existsSync(require('path').join(__dirname, '../shared/words.txt'))) { console.log('SKIP: needs the word list in shared/words.txt'); process.exit(0); }
const { chromium } = require('playwright'); const fs=require('fs');
let fail=0;(async()=>{const EXT=require('path').resolve(process.argv[2]||require('path').join(__dirname,'../dist/chromium'));
const ctx = await chromium.launchPersistentContext(fs.mkdtempSync('/tmp/pw-'), { headless: true, channel: 'chromium', args: [`--disable-extensions-except=${EXT}`, `--load-extension=${EXT}`] });
let [sw] = ctx.serviceWorkers(); if (!sw) sw = await ctx.waitForEvent('serviceworker'); const id = sw.url().split('/')[2];
const p = await ctx.newPage(); const errs=[]; p.on('pageerror',e=>errs.push(e.message)); await p.goto('file://'+require('path').join(__dirname,'blank.html'));
await p.evaluate(()=>{for(const t of ['email','url','search']){const i=document.createElement('input');i.type=t;i.id='z'+t;i.style.display='block';i.style.marginTop='80px';document.body.appendChild(i);}});
const pop = await ctx.newPage(); await pop.goto(`chrome-extension://${id}/popup.html`); await pop.click('#sw'); await pop.close(); await p.bringToFront();
for (const t of ['email','url','search']) {
 await p.focus('#z'+t); for (const k of ['KeyR','KeyU']) await p.keyboard.press(k); await p.waitForTimeout(300);
 const words = await p.evaluate(()=>{const h=document.querySelector('rli-rohingya-phonetic-suggestions');return h&&h.style.display!=='none'?[...h.shadowRoot.querySelectorAll('button')].map(b=>b.textContent):[]});
 const [x,y]=await p.evaluate(()=>{const h=document.querySelector('rli-rohingya-phonetic-suggestions');const r=h.shadowRoot.querySelectorAll('button')[0].getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]});await p.mouse.click(x,y);
 await p.waitForTimeout(200); await p.keyboard.press('KeyB'); await p.keyboard.press('Space');
 const v=await p.$eval('#z'+t,e=>e.value); const want='\u{10D0C}\u{10D1F}\u{10D0E}\u{10D1D} \u{10D01}\u{10D22}'+(t==='email'?'':' '); if(v!==want) fail++; console.log(v===want?'PASS':'FAIL', t, 'bar:', JSON.stringify(words), 'value after pick + Ba + space:', JSON.stringify(await p.$eval('#z'+t,e=>e.value)));
}
if(errs.length) fail++; console.log('errors', errs); console.log(fail?'RESULT: '+fail+' FAILED':'RESULT: suggestion pick works in email, web address and search boxes'); await ctx.close();})();

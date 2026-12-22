// Renders the app icon (app-icon-master.svg) to PNG sizes for the extensions and Keyman.
const { chromium } = require('playwright'); const fs = require('fs');
const svg = fs.readFileSync(process.argv[2], 'utf8'), out = process.argv[3];
(async () => { const b = await chromium.launch(); const p = await b.newPage();
  for (const s of [16, 19, 32, 38, 48, 64, 96, 128, 256, 512, 1024]) {
    await p.setViewportSize({ width: s, height: s });
    await p.setContent(`<html><body style="margin:0">${svg.replace(/width="1024" height="1024"/, `width="${s}" height="${s}"`)}</body></html>`);
    await p.screenshot({ path: `${out}/${s}.png`, omitBackground: true });
  } await b.close(); })();

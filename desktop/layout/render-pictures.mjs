import fs from 'fs'; import { createRequire } from 'module'; const { chromium } = createRequire(import.meta.url)('playwright');
const L = JSON.parse(fs.readFileSync('layout.json','utf8'));
const NAMES={0x10D22:'Sakin',0x10D27:'Thossi',0x10D25:'Tela',0x10D24:'Har Bhai',0x10D26:'Taana',0x10D23:'Nakhon Na',0x10D17:'Kinna Wa',0x10D19:'Kinna Ya',0x06D4:'full stop',0x060C:'comma',0x061B:'semicolon',0x061F:'question',0x200C:'ZWNJ',0x200D:'ZWJ',0x200E:'LRM',0x200F:'RLM',0x0640:'Tatweel',0x2014:'long dash',0xA0:'no-break space'};
const CTRL=new Set([0x200C,0x200D,0x200E,0x200F,0xA0]);
const MARK=new Set([0x10D24,0x10D25,0x10D26,0x10D27]);
const W={OEM_5:1.5,BS:2};
const esc=s=>s.replace(/&/g,'&amp;').replace(/</g,'&lt;');
function glyph(v){ if(v==null) return {html:'',cls:'empty',name:''};
  const cp=v.codePointAt(0); const name=NAMES[cp]||'';
  if(v===' ') return {html:'',cls:'sp',name:'space'};
  if(CTRL.has(cp)) return {html:`<span class="ctl">${name}</span>`,cls:'ctrlk',name:''};
  const roh=cp>=0x10D00&&cp<0x10D40, arab=[0x6D4,0x60C,0x61B,0x61F,0x640].includes(cp);
  const t=MARK.has(cp)?'\u25CC'+v:esc(v);
  const cls=MARK.has(cp)||cp==0x10D22||cp==0x10D23?'mark':(arab?'punct':(roh?(cp>=0x10D30?'digit':'let'):'latin'));
  return {html:`<span class="${roh||arab?'r':'l'}">${t}</span>`,cls,name};
}
function key(k,layer,w){ const g=glyph(k[2+layer]);
  const up=(layer===2&&k[5]&&k[5]!==k[4]&&k[5]!==' ')?`<span class="up">${esc(k[5])}</span>`:'';
  return `<div class="key ${g.cls}" style="flex:${w}"><span class="en">${esc(k[1])}</span>${g.html}${up}${g.name?`<span class="nm">${g.name}</span>`:''}</div>`;}
function combo(k,w){ const b=glyph(k[2]),s=glyph(k[3]),a=glyph(k[4]);
  const sm=g=>g.html.replace('class="ctl"','class="ctl s"');
  return `<div class="key combo ${b.cls}" style="flex:${w}"><span class="en">${esc(k[1])}</span><span class="cs">${sm(s)}</span><span class="cb">${b.html}</span><span class="ca">${sm(a)}</span></div>`;}
const fn=(t,w)=>`<div class="key fn" style="flex:${w}">${t}</div>`;
function board(layer){
  const K=(k)=>layer<0?combo(k,W[k[0]]||1):key(k,layer,W[k[0]]||1);
  const r=L.rows;
  const rows=[ r[0].map(K).join('')+fn('Backspace',2),
    fn('Tab',1.5)+r[1].map(K).join(''),
    fn('Caps Lock',1.75)+r[2].map(K).join('')+fn('Enter',2.25),
    fn('Shift',2.25)+r[3].map(K).join('')+fn('Shift',2.75),
    fn('Ctrl',1.25)+fn('Win / Cmd',1.25)+fn('Alt / Option',1.25)+(layer<0?combo(L.space,6.25):key(L.space,layer,6.25))+fn('AltGr / Option',1.25)+fn('Win',1.25)+fn('Menu',1.25)+fn('Ctrl',1.25)];
  return `<div class="kb">${rows.map(x=>`<div class="row">${x}</div>`).join('')}</div>`;}
const INST='𐴌𐴟𐴇𐴝𐴥𐴚𐴒𐴙𐴝 𐴎𐴟𐴁𐴝𐴕𐴡𐴌 𐴀𐴞𐴥𐴕𐴏𐴄𐴞𐴄𐴟𐴦𐴄';
const css=`@font-face{font-family:R;src:url(font.ttf)}*{box-sizing:border-box}body{margin:0;background:#f6faf5;font-family:'DejaVu Sans',sans-serif;color:#22352a;width:1600px}
.hero{background:linear-gradient(135deg,#0B6623,#0a4a2a);color:#fff;padding:34px 56px 70px;border-bottom-left-radius:50% 60px;border-bottom-right-radius:50% 60px}
.hero h1{margin:0;font-size:38px}.hero .sub{margin-top:8px;font-size:20px;opacity:.92}.hero .inst{font-family:R;color:#F5D46A;font-size:26px;margin-top:10px;direction:rtl;text-align:left}
.pill{display:inline-block;background:#D4AF37;color:#0c2416;border-radius:999px;padding:6px 18px;font-weight:bold;font-size:17px;margin-top:14px}
.sec{margin:26px 56px 0}.sec h2{color:#0B6623;font-size:26px;margin:0 0 4px}.sec p{margin:0 0 12px;font-size:17px;color:#5b6d62}
.kb{background:#dfe3ea;border-radius:16px;padding:10px;display:flex;flex-direction:column;gap:7px}
.row{display:flex;gap:7px;height:86px}.key{position:relative;background:#fff;border-radius:9px;box-shadow:0 2px 0 #aeb4bf;display:flex;align-items:center;justify-content:center;min-width:0}
.key .en{position:absolute;left:7px;top:4px;font-size:13px;color:#8b95a1}
.key .r{font-family:R;font-size:40px;color:#0c2416;line-height:1}.key .l{font-size:28px;color:#3b4652}
.key .nm{position:absolute;bottom:4px;left:0;right:0;text-align:center;font-size:11.5px;color:#5b6d62}
.key.mark{background:#FFF6D6}.key.punct{background:#E6F4E8}.key.digit .r{color:#0B6623}.key.latin .l{color:#55606b}
.key.empty{background:#f1f3f6;box-shadow:0 2px 0 #c9ced6}.key.fn{background:#c9ced8;font-size:14px;color:#3a4350;text-align:center}
.key.ctrlk{background:#EEF0FF}.ctl{font-size:15px;font-weight:bold;color:#3d4aa0}.ctl.s{font-size:10px}
.key.sp .en{font-size:15px}.key .up{position:absolute;right:9px;top:5px;font-size:19px;color:#a8861f}
.combo .cb{position:absolute;left:0;right:0;top:20px;text-align:center}.combo .cb .r{font-size:34px}.combo .cb .l{font-size:22px}
.combo .cs{position:absolute;left:8px;bottom:5px}.combo .cs .r{font-size:22px;color:#a8861f}.combo .cs .l{font-size:15px;color:#a8861f}
.combo .ca{position:absolute;right:8px;bottom:5px}.combo .ca .r{font-size:22px;color:#13913f}.combo .ca .l{font-size:15px;color:#13913f}
.legend{display:flex;gap:22px;margin:12px 56px 0;font-size:15px;flex-wrap:wrap}.legend span{display:inline-flex;align-items:center;gap:7px}.sw{width:22px;height:18px;border-radius:4px;display:inline-block;border:1px solid #c9ced6}
.foot{margin:26px 56px 30px;font-size:15px;color:#5b6d62}.foot b{color:#C62828}`;
const legend=`<div class="legend"><span><i class="sw" style="background:#fff"></i>Letter or vowel</span><span><i class="sw" style="background:#FFF6D6"></i>Mark (Sakin, Nakhon Na, tone and Thossi)</span><span><i class="sw" style="background:#E6F4E8"></i>Rohingya punctuation <b style="font-family:R;font-size:20px">۔ ، ؛ ؟</b></span><span><i class="sw" style="background:#EEF0FF"></i>Invisible control character</span><span><i class="sw" style="background:#f1f3f6"></i>Types nothing</span></div>`;
const head=(t)=>`<div class="hero"><h1>Rohingya Script Computer Keyboard</h1><div class="sub">Official layout for Windows, Mac and Linux · Draft 3 for approval · ${t}</div><div class="inst">${INST}</div><div class="pill">Rohingya Language Institute</div></div>`;
const SECS=[
 ['1-base','Normal keys','Each letter sits on the same key as on the phone keyboard. The number row types Rohingya digits.',0],
 ['2-shift','With Shift held','Marks, Kinna Wa and Kinna Ya, Rohingya punctuation, and the invisible joining and direction characters (ZWJ, ZWNJ, RLM, LRM). Keys shown empty type nothing.',1],
 ['3-altgr','With AltGr (Windows, Linux) or Option (Mac) held','Every English letter, digit and symbol on its usual English key. Add Shift for the capital or upper symbol, shown in gold: { } : \" < > ? | ~ _ +',2],
 ['4-keycaps','All three levels on one key, as printed on keycaps','Large: normal. Bottom left, gold: Shift. Bottom right, green: AltGr or Option (add Shift for the English capital or upper symbol).',-1]];
const page=(secs,t)=>`<!doctype html><html><head><meta charset="utf-8"><style>${css}</style></head><body>${head(t)}${secs.map(s=>`<div class="sec"><h2>${s[1]}</h2><p>${s[2]}</p>${board(s[3])}</div>`).join('')}${legend}<div class="foot">Designed by <b>Shofi Alom</b>, Founder of the Rohingya Language Institute · www.shofialom.com · www.rohingyalanguageinstitute.org</div></body></html>`;
const out=process.argv[2];
const b=await chromium.launch(); const p=await b.newPage({viewport:{width:1600,height:900},deviceScaleFactor:1.5});
const jobs=[['all-layers',SECS,'All levels'],...SECS.map(s=>[s[0],[s],s[1]])];
for(const [n,secs,t] of jobs){ fs.writeFileSync(`page-${n}.html`,page(secs,t)); await p.goto('file://'+process.cwd()+`/page-${n}.html`); await p.evaluate(()=>document.fonts.ready); await p.screenshot({path:`${out}/${n}.png`,fullPage:true}); }
await b.close();

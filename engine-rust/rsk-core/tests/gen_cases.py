"""Makes tests/js_cases.tsv by driving the keyboard test page (the reference
design) with random key presses. Run: python3 gen_cases.py <page.html>"""
import asyncio,json,sys
from playwright.async_api import async_playwright
JS=r"""()=>{
 const keys=[...DEF.letters.flat(),...DEF.shift.flat(),...NUM.flat(),...SYM.flat(),' ',' ',' ','\n','a','b','Z','1','.','.','-','-',',','?','😀','👍🏽','🇧🇩','❤️','👨‍👩‍👧'];
 const holds=Object.values(DEF.hold).flat();const lets=DEF.letters.flat();const marks=DEF.shift[0];
 let seed=20261217;const rnd=()=>{seed=(Math.imul(seed,1103515245)+12345)&0x7fffffff;return seed/0x7fffffff};
 const pick=a=>a[Math.floor(rnd()*a.length)];const rows=[];
 for(let run=0;run<RUNS;run++){box=run%6===5?'web':(run%6===4?'search':'msg');text='';tail='';page='letters';lock=true;enMode=false;editing=false;
  for(let k=0;k<45;k++){const r=rnd();const s=r<0.45?pick(lets):r<0.65?pick(marks):r<0.75?' ':r<0.88?pick(holds):pick(keys);
   const before=text;hideT();put(s);page='letters';const m=window.__lastBlock||(lastAuto!==null?'Sakin added':'');
   rows.push([ENGLISH_BOX.has(box)||box==='num'?'P':'T',before,s,text,m]);
   if(rnd()<0.08){const b=text;del();rows.push(['D',b,'',text,''])}
   if(box==='msg'&&rnd()<0.2)rows.push(['S',text,'',sugg().join(' '),'']);
  }}
 hideT();text='';tail='';box='msg';draw();return rows}"""
async def main(page,runs):
  async with async_playwright() as p:
    b=await p.chromium.launch(executable_path='/usr/bin/google-chrome');pg=await b.new_page()
    await pg.goto('file://'+page);await pg.wait_for_timeout(700)
    rows=await pg.evaluate('(src)=>window.__run("("+src+")()")',JS.replace('RUNS',str(runs)))
    await b.close()
  hx=lambda s:','.join('%X'%ord(c) for c in s)
  with open(__file__.rsplit('/',1)[0]+'/js_cases.tsv','w') as f:
    for k,be,i,af,m in rows:
      f.write('\t'.join([k,hx(be),hx(i),' '.join(hx(w) for w in af.split(' ')) if k=='S' else hx(af),m])+'\n')
  print(len(rows),'cases')
asyncio.run(main(sys.argv[1],int(sys.argv[2]) if len(sys.argv)>2 else 3000))

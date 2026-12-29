"""RLI Rohingya Phonetic: computer layout (Option D, LOCKED 19 Dec 2026).
Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.

Reads layoutD.json (the locked design, copied unchanged from
LOCKED-design-2026-12-20-v5/source/layoutD.json, same file as the first locked copy; its SHA-256 is checked below) and writes
layout.json, the table every platform build is generated from.

Rows: (key id, English label, plain, Shift, AltGr/Option, AltGr/Option+Shift). None = types nothing.
Rules that are not in layoutD.json itself, all from the locked design:
- AltGr (Windows, Linux) and Option (Mac) type English, exactly the US key (plain) and US Shift.
- Space types a space at every level; the automatic Sakin comes from the engine.
- Number pad = Rohingya digits (Num Lock on). Shift + number pad keeps its usual navigation.
No layout change here without Shofi Alom's three confirmations (keyboard-design-LOCKED)."""
import hashlib, json, os
H = os.path.dirname(os.path.abspath(__file__))
LOCKED_SHA = '0ecf8692556ca15413a6cafd05b41dfb4bcf5f76b12b91b1ca8606c2264d41ac'
raw = open(os.path.join(H, 'layoutD.json'), 'rb').read()
assert hashlib.sha256(raw).hexdigest() == LOCKED_SHA, 'layoutD.json is not the locked design'
D = json.loads(raw)

# event.code -> (id used by gen.py, English label)
ROWCODES = [
 ['Backquote','Digit1','Digit2','Digit3','Digit4','Digit5','Digit6','Digit7','Digit8','Digit9','Digit0','Minus','Equal'],
 ['KeyQ','KeyW','KeyE','KeyR','KeyT','KeyY','KeyU','KeyI','KeyO','KeyP','BracketLeft','BracketRight','Backslash'],
 ['KeyA','KeyS','KeyD','KeyF','KeyG','KeyH','KeyJ','KeyK','KeyL','Semicolon','Quote'],
 ['KeyZ','KeyX','KeyC','KeyV','KeyB','KeyN','KeyM','Comma','Period','Slash']]
ID = {'Backquote':'OEM_3','Minus':'OEM_MINUS','Equal':'OEM_PLUS','BracketLeft':'OEM_4','BracketRight':'OEM_6',
      'Backslash':'OEM_5','Semicolon':'OEM_1','Quote':'OEM_7','Comma':'OEM_COMMA','Period':'OEM_PERIOD','Slash':'OEM_2'}
US = {'Backquote':('`','~'),'Minus':('-','_'),'Equal':('=','+'),'BracketLeft':('[','{'),'BracketRight':(']','}'),
      'Backslash':('\\','|'),'Semicolon':(';',':'),'Quote':("'",'"'),'Comma':(',','<'),'Period':('.','>'),'Slash':('/','?')}
for d, s in zip('1234567890', '!@#$%^&*()'):
    ID['Digit'+d] = 'K'+d; US['Digit'+d] = (d, s)
for ch in 'QWERTYUIOPASDFGHJKLZXCVBNM':
    ID['Key'+ch] = ch; US['Key'+ch] = (ch.lower(), ch)

def label(code):
    return US[code][0].upper() if code.startswith('Key') else US[code][0]

assert sorted(D) == sorted(c for r in ROWCODES for c in r), 'key set differs from layoutD.json'
ROWS = [[(ID[c], label(c), D[c][0], D[c][1], US[c][0], US[c][1]) for c in r] for r in ROWCODES]
SPACE = ('SPACE', 'Space', ' ', ' ', ' ', ' ')
NUMPAD = [(f'NUM{d}', str(d), chr(0x10D30 + d), None, str(d), None) for d in range(10)]

if __name__ == '__main__':
    allk = [k for r in ROWS for k in r]
    have = {v for k in allk for v in k[2:4] if v}
    need = [chr(x) for x in range(0x10D00, 0x10D28) if x != 0x10D1C] + [chr(x) for x in range(0x10D30, 0x10D3A)] + ['\u060C', '\u06D4', '\u061B', '\u061F']
    miss = [hex(ord(x)) for x in need if x not in have]
    assert not miss, miss
    assert chr(0x10D1C) not in have and '\u0640' not in have and '\u200C' not in have and '\u200D' not in have
    json.dump({'source': 'layoutD.json sha256 ' + LOCKED_SHA, 'rows': ROWS, 'space': SPACE, 'numpad': NUMPAD},
              open(os.path.join(H, 'layout.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('layout.json written:', len(allk), 'keys + space + 10 number pad keys; all 43 Rohingya characters present')

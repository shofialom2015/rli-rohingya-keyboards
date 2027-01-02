"""Rohingya Phonetic Keyboard: writes every static (no-engine) layout from layout.json.
Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.

  windows/klc/RLIRohg.klc                         Microsoft Keyboard Layout Creator source
  mac/keylayout/RLI Rohingya Phonetic.bundle      macOS keyboard layout bundle (.keylayout + icon)
  linux/xkb/symbols/rhg                           XKB symbols (X11 + Wayland)
  linux/xkb/rhg-evdev-layout.xml                  the <layout> entry for xkeyboard-config's evdev.xml
  linux/m17n/rhg-rli-phonetic.mim                 m17n input method (IBus-m17n, Fcitx5-m17n), with auto Sakin

Static layouts type exactly the key pressed. Only the RLI input methods (Windows TSF,
macOS InputMethodKit, IBus engine) and the m17n file add the automatic Sakin.
Run: python3 layout/layout.py && python3 layout/gen.py && python3 layout/gen_layouts.py"""

import json
import os
import plistlib
import shutil

H = os.path.dirname(os.path.abspath(__file__))
R = os.path.dirname(H)
L = json.load(open(os.path.join(H, 'layout.json'), encoding='utf-8'))
KEYS = [k for r in L['rows'] for k in r] + [L['space']]
PAD = L['numpad']
NAME = 'RLI Rohingya Phonetic'  # the macOS and Linux files
KLC_NAME = 'Rohingya Phonetic Keyboard'  # the Windows file
CREDIT = 'Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute'
VERSION = '2.0.7'


def mk(p):
    os.makedirs(p, exist_ok=True)
    return p


# ------------------------------------------------------------------ Windows .klc
SC = {
    'OEM_3': 0x29,
    'K1': 2,
    'K2': 3,
    'K3': 4,
    'K4': 5,
    'K5': 6,
    'K6': 7,
    'K7': 8,
    'K8': 9,
    'K9': 0xA,
    'K0': 0xB,
    'OEM_MINUS': 0xC,
    'OEM_PLUS': 0xD,
    'Q': 0x10,
    'W': 0x11,
    'E': 0x12,
    'R': 0x13,
    'T': 0x14,
    'Y': 0x15,
    'U': 0x16,
    'I': 0x17,
    'O': 0x18,
    'P': 0x19,
    'OEM_4': 0x1A,
    'OEM_6': 0x1B,
    'OEM_5': 0x2B,
    'A': 0x1E,
    'S': 0x1F,
    'D': 0x20,
    'F': 0x21,
    'G': 0x22,
    'H': 0x23,
    'J': 0x24,
    'K': 0x25,
    'L': 0x26,
    'OEM_1': 0x27,
    'OEM_7': 0x28,
    'Z': 0x2C,
    'X': 0x2D,
    'C': 0x2E,
    'V': 0x2F,
    'B': 0x30,
    'N': 0x31,
    'M': 0x32,
    'OEM_COMMA': 0x33,
    'OEM_PERIOD': 0x34,
    'OEM_2': 0x35,
    'SPACE': 0x39,
}


def u16(s):
    b = s.encode('utf-16-be')
    return [f'{int.from_bytes(b[i : i + 2], "big"):04x}' for i in range(0, len(b), 2)]


def write_klc():
    lay, lig = [], []
    # SHIFTSTATE columns: 0 plain, 1 Shift, 2 Ctrl, 3 Ctrl+Alt (= AltGr), 4 Shift+Ctrl+Alt
    for k in KEYS:
        vk = k[0][1] if (len(k[0]) == 2 and k[0][0] == 'K') else k[0]
        cols = []
        for col, v in zip((0, 1, 3, 4), (k[2], k[3], k[4], k[5]), strict=True):
            if v is None:
                cols.append('-1')
                continue
            w = u16(v)
            if len(w) == 1:
                cols.append(w[0])
            else:
                cols.append('%%')
                lig.append(f'{vk}\t{col}\t' + '\t'.join(w) + f'\t// {k[1]} -> U+{ord(v):04X}')
        lay.append(f'{SC[k[0]]:02x}\t{vk}\t0\t{cols[0]}\t{cols[1]}\t-1\t{cols[2]}\t{cols[3]}\t// {k[1]}')
    klc = (
        f'''KBD\tRLIRohg\t"{KLC_NAME}"

COPYRIGHT\t"{CREDIT}"

COMPANY\t"Shofi Alom"

LOCALENAME\t"en-US"

LOCALEID\t"00000409"

VERSION\t2.0

SHIFTSTATE

0\t//Column 4
1\t//Column 5 : Shft
2\t//Column 6 :       Ctrl
6\t//Column 7 :       Ctrl Alt
7\t//Column 8 : Shft  Ctrl Alt

LAYOUT\t\t;an extra '@' at the end is a dead key

//SC\tVK_\tCap\t0\t1\t2\t6\t7
'''
        + '\n'.join(lay)
        + """

LIGATURE

//VK_\tMod#\tChar0\tChar1
"""
        + '\n'.join(lig)
        + f"""

KEYNAME

01\tEsc
0e\tBackspace
0f\tTab
1c\tEnter
1d\tCtrl
2a\tShift
36\t"Right Shift"
37\t"Num *"
38\tAlt
39\tSpace
3a\t"Caps Lock"
45\tPause
46\t"Scroll Lock"
47\t"Num 7"
48\t"Num 8"
49\t"Num 9"
4a\t"Num -"
4b\t"Num 4"
4c\t"Num 5"
4d\t"Num 6"
4e\t"Num +"
4f\t"Num 1"
50\t"Num 2"
51\t"Num 3"
52\t"Num 0"
53\t"Num Del"

KEYNAME_EXT

1c\t"Num Enter"
1d\t"Right Ctrl"
35\t"Num /"
37\t"Prnt Scrn"
38\t"Right Alt"
45\t"Num Lock"
47\tHome
48\tUp
49\t"Page Up"
4b\tLeft
4d\tRight
4f\tEnd
50\tDown
51\t"Page Down"
52\tInsert
53\tDelete

DESCRIPTIONS

0409\t{KLC_NAME}

LANGUAGENAMES

0409\tRohingya

ENDKBD
"""
    )
    d = mk(os.path.join(R, 'windows', 'klc'))
    open(os.path.join(d, 'RLIRohg.klc'), 'w', encoding='utf-16').write(klc.replace('\n', '\r\n'))


# ------------------------------------------------------------------ macOS .keylayout bundle
MAC = {
    'OEM_3': 50,
    'K1': 18,
    'K2': 19,
    'K3': 20,
    'K4': 21,
    'K5': 23,
    'K6': 22,
    'K7': 26,
    'K8': 28,
    'K9': 25,
    'K0': 29,
    'OEM_MINUS': 27,
    'OEM_PLUS': 24,
    'Q': 12,
    'W': 13,
    'E': 14,
    'R': 15,
    'T': 17,
    'Y': 16,
    'U': 32,
    'I': 34,
    'O': 31,
    'P': 35,
    'OEM_4': 33,
    'OEM_6': 30,
    'OEM_5': 42,
    'A': 0,
    'S': 1,
    'D': 2,
    'F': 3,
    'G': 5,
    'H': 4,
    'J': 38,
    'K': 40,
    'L': 37,
    'OEM_1': 41,
    'OEM_7': 39,
    'Z': 6,
    'X': 7,
    'C': 8,
    'V': 9,
    'B': 11,
    'N': 45,
    'M': 46,
    'OEM_COMMA': 43,
    'OEM_PERIOD': 47,
    'OEM_2': 44,
    'SPACE': 49,
}
MAC_PAD = [82, 83, 84, 85, 86, 87, 88, 89, 91, 92]
# Keys that are the same on every level (from Apple's U.S. layout): Return, Tab, Delete, Escape, arrows,
# Home/End/Page Up/Page Down, Help, Forward Delete, Enter, function keys, the other number pad keys.
FIXED = {
    36: '\r',
    48: '\t',
    51: '\b',
    53: '\x1b',
    76: '\x03',
    117: '\x7f',
    115: '\x01',
    119: '\x04',
    116: '\x0b',
    121: '\x0c',
    114: '\x05',
    123: '\x1c',
    124: '\x1d',
    125: '\x1f',
    126: '\x1e',
    65: '.',
    67: '*',
    69: '+',
    71: '\x1b',
    75: '/',
    78: '-',
    81: '=',
}
for c in (122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90):
    FIXED[c] = '\x10'


def xesc(s):
    # macOS types nothing for named entities (&amp; &quot; ...) in a .keylayout: always numeric references
    return ''.join(f'&#x{ord(c):04X};' if ord(c) < 0x20 or ord(c) == 0x7F or c in '&"<>\'' else c for c in s)


# Automatic Sakin inside the plain Mac layout, with a state machine (Apple TN2056 actions). States:
#   none  the word typed so far has no vowel sign
#   V     the word has a vowel sign
#   S     the word has a vowel sign and ends in a letter that takes Sakin (Thossi may follow it)
# A word-ending key types Sakin + itself in state "S" only. Characters outside the script end the word.
MAC_TAKES = {
    chr(c)
    for c in (
        0x10D01,
        0x10D02,
        0x10D03,
        0x10D04,
        0x10D07,
        0x10D08,
        0x10D09,
        0x10D0A,
        0x10D0F,
        0x10D10,
        0x10D12,
        0x10D13,
        0x10D16,
        0x10D17,
        0x10D19,
    )
}
MAC_SEPS = {' ', '\u060c', '\u061f', '\u06d4', '\u061b', '.', '!', '?', ':', ','}
MAC_THOSSI, MAC_SAKIN = '\U00010d27', '\U00010d22'
MAC_VOWELS = {chr(c) for c in range(0x10D1D, 0x10D22)}
MAC_WORD = {chr(c) for c in range(0x10D00, 0x10D28)}  # letters and marks that make up a word
ACTIONS = {}


def printable(s):
    return all(ord(c) >= 0x20 and ord(c) != 0x7F for c in s)


def action_id(out):
    if out not in ACTIONS:
        ACTIONS[out] = 'a' + '_'.join(f'{ord(c):X}' for c in out)
    return ACTIONS[out]


def mac_when(state, out, nxt='none'):
    return f'<when state="{state}" output="{xesc(out)}"' + (f' next="{nxt}"' if nxt != 'none' else '') + '/>'


def mac_transitions(o):
    """The (state, output, next state) rows of the action that types o."""
    if o in MAC_VOWELS:
        return [('none', o, 'V'), ('V', o, 'V'), ('S', o, 'V')]
    if o in MAC_TAKES:
        return [('none', o, 'none'), ('V', o, 'S'), ('S', o, 'S')]
    if o == MAC_THOSSI:
        return [('none', o, 'none'), ('V', o, 'V'), ('S', o, 'S')]
    if o in MAC_WORD:
        return [('none', o, 'none'), ('V', o, 'V'), ('S', o, 'V')]
    return [('none', o, 'none'), ('V', o, 'none'), ('S', MAC_SAKIN + o if o in MAC_SEPS else o, 'none')]


def mac_actions():
    # aNothing is a key that types nothing: it keeps the state
    keep = ''.join(mac_when(st, '', st) for st in ('none', 'V', 'S'))
    out = ['  <actions>', f'    <action id="aNothing">{keep}</action>']
    for o, aid in sorted(ACTIONS.items(), key=lambda x: x[1]):
        out.append(f'    <action id="{aid}">' + ''.join(mac_when(*row) for row in mac_transitions(o)) + '</action>')
    out.append('  </actions>')
    return '\n'.join(out)


def mac_map(idx, pick, pad, stateful=False):
    out = [f'    <keyMap index="{idx}">']
    rows = {c: s for c, s in FIXED.items()}
    for k in KEYS:
        v = pick(k)
        if v is not None:
            rows[MAC[k[0]]] = v
        elif stateful:
            rows[MAC[k[0]]] = None  # types nothing, keeps the Sakin state
    if MAC['OEM_3'] in rows:
        rows[10] = rows[MAC['OEM_3']]  # ISO section key = same as ` key
    for i, c in enumerate(MAC_PAD):
        rows[c] = pad(i)
    for c in sorted(rows):
        if rows[c] is None:
            out.append(f'      <key code="{c}" action="aNothing"/>')
        elif stateful and printable(rows[c]):
            out.append(f'      <key code="{c}" action="{action_id(rows[c])}"/>')
        else:
            out.append(f'      <key code="{c}" output="{xesc(rows[c])}"/>')
    out.append('    </keyMap>')
    return '\n'.join(out)


def ctrl_char(k):
    e = k[4]
    if e is None:
        return None
    if e.isalpha():
        return chr(ord(e.lower()) - 96)
    return {'[': '\x1b', '\\': '\x1c', ']': '\x1d', ' ': ' '}.get(e, e)


def write_keylayout():
    def eng(i):
        return str(i)

    def roh(i):
        return PAD[i][2]

    body = '\n'.join(
        [
            mac_map(0, lambda k: k[2], roh, True),  # plain: Rohingya
            mac_map(1, lambda k: k[3], roh, True),  # Shift: second character (blank = nothing)
            mac_map(2, lambda k: k[4], eng, True),  # Option: English (US)
            mac_map(3, lambda k: k[5], eng, True),  # Option + Shift: English (US) Shift
            mac_map(4, lambda k: k[4], eng),  # Command: English keys, so shortcuts (Cmd+C ...) work
            mac_map(5, lambda k: k[5], eng),  # Command + Shift
            mac_map(6, ctrl_char, eng),  # Control: control characters, as on U.S.
        ]
    )
    xml = f'''<?xml version="1.1" encoding="UTF-8"?>
<!DOCTYPE keyboard SYSTEM "file://localhost/System/Library/DTDs/KeyboardLayout.dtd">
<!-- {NAME} {VERSION}. {CREDIT}.
     Generated by desktop/layout/gen_layouts.py from layoutD.json (layout of 29 Dec 2026). Do not edit by hand.
     Automatic Sakin is built in (state machine): in a word that has a vowel sign, after Ba Pa Tha Ta Ha Kha Fa Dha
     Sa Sha Ga La Wa Kinna-Wa Kinna-Ya (Thossi may follow), space and the word-ending signs type Sakin first.
     Enter is left to the app. The layout cannot read the text: after Delete the current word is counted afresh. -->
<keyboard group="126" id="-24718" name="{NAME}" maxout="4">
  <layouts>
    <layout first="0" last="17" mapSet="ANSI" modifiers="Modifiers"/>
    <layout first="18" last="18" mapSet="ANSI" modifiers="Modifiers"/>
    <layout first="21" last="23" mapSet="ANSI" modifiers="Modifiers"/>
    <layout first="30" last="30" mapSet="ANSI" modifiers="Modifiers"/>
    <layout first="194" last="194" mapSet="ANSI" modifiers="Modifiers"/>
    <layout first="197" last="197" mapSet="ANSI" modifiers="Modifiers"/>
    <layout first="200" last="201" mapSet="ANSI" modifiers="Modifiers"/>
    <layout first="206" last="207" mapSet="ANSI" modifiers="Modifiers"/>
  </layouts>
  <modifierMap id="Modifiers" defaultIndex="0">
    <keyMapSelect mapIndex="0"><modifier keys=""/><modifier keys="caps"/></keyMapSelect>
    <keyMapSelect mapIndex="1"><modifier keys="anyShift caps?"/></keyMapSelect>
    <keyMapSelect mapIndex="2"><modifier keys="anyOption caps?"/></keyMapSelect>
    <keyMapSelect mapIndex="3"><modifier keys="anyShift anyOption caps?"/></keyMapSelect>
    <keyMapSelect mapIndex="4"><modifier keys="command anyOption? caps?"/></keyMapSelect>
    <keyMapSelect mapIndex="5"><modifier keys="command anyShift anyOption? caps?"/></keyMapSelect>
    <keyMapSelect mapIndex="6"><modifier keys="anyControl anyShift? anyOption? command? caps?"/></keyMapSelect>
  </modifierMap>
  <keyMapSet id="ANSI">
{body}
  </keyMapSet>
{mac_actions()}
</keyboard>
'''
    b = os.path.join(R, 'mac', 'keylayout', NAME + '.bundle')
    if os.path.isdir(b):
        shutil.rmtree(b)
    res = mk(os.path.join(b, 'Contents', 'Resources'))
    open(os.path.join(res, NAME + '.keylayout'), 'w', encoding='utf-8').write(xml)
    shutil.copy(os.path.join(R, 'mac', 'rli.icns'), os.path.join(res, NAME + '.icns'))
    lp = mk(os.path.join(res, 'en.lproj'))
    open(os.path.join(lp, 'InfoPlist.strings'), 'w', encoding='utf-16').write(f'"{NAME}" = "{NAME}";\n')
    info = {
        'CFBundleIdentifier': 'org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic',
        'CFBundleName': NAME,
        'CFBundleVersion': VERSION,
        'CFBundleShortVersionString': VERSION,
        'CFBundlePackageType': 'BNDL',
        'NSHumanReadableCopyright': CREDIT,
        f'KLInfo_{NAME}': {
            'TISInputSourceID': 'org.rohingyalanguageinstitute.keylayout.rli-rohingya-phonetic',
            'TISIntendedLanguage': 'rhg-Rohg',
            'TICapsLockLanguageSwitchCapable': True,
        },
    }
    with open(os.path.join(b, 'Contents', 'Info.plist'), 'wb') as f:
        plistlib.dump(info, f)
    open(os.path.join(b, 'Contents', 'version.plist'), 'wb').write(
        plistlib.dumps(
            {
                'BuildVersion': '1',
                'CFBundleShortVersionString': VERSION,
                'CFBundleVersion': VERSION,
                'ProjectName': NAME,
            }
        )
    )


# ------------------------------------------------------------------ Linux XKB
EVN = {
    'OEM_3': 'TLDE',
    'OEM_MINUS': 'AE11',
    'OEM_PLUS': 'AE12',
    'OEM_4': 'AD11',
    'OEM_6': 'AD12',
    'OEM_5': 'BKSL',
    'OEM_1': 'AC10',
    'OEM_7': 'AC11',
    'OEM_COMMA': 'AB08',
    'OEM_PERIOD': 'AB09',
    'OEM_2': 'AB10',
    'SPACE': 'SPCE',
}
for i, c in enumerate('1234567890'):
    EVN['K' + c] = f'AE{i + 1:02d}'
for row, pre in (('QWERTYUIOP', 'AD'), ('ASDFGHJKL', 'AC'), ('ZXCVBNM', 'AB')):
    for i, c in enumerate(row):
        EVN[c] = f'{pre}{i + 1:02d}'
NAMED = {
    ' ': 'space',
    '`': 'grave',
    '~': 'asciitilde',
    '!': 'exclam',
    '@': 'at',
    '#': 'numbersign',
    '$': 'dollar',
    '%': 'percent',
    '^': 'asciicircum',
    '&': 'ampersand',
    '*': 'asterisk',
    '(': 'parenleft',
    ')': 'parenright',
    '-': 'minus',
    '_': 'underscore',
    '=': 'equal',
    '+': 'plus',
    '[': 'bracketleft',
    ']': 'bracketright',
    '{': 'braceleft',
    '}': 'braceright',
    '\\': 'backslash',
    '|': 'bar',
    ';': 'semicolon',
    ':': 'colon',
    "'": 'apostrophe',
    '"': 'quotedbl',
    ',': 'comma',
    '<': 'less',
    '.': 'period',
    '>': 'greater',
    '/': 'slash',
    '?': 'question',
}


def ks(v):
    if v is None:
        return 'NoSymbol'
    if v in NAMED:
        return NAMED[v]
    if v.isascii() and v.isalnum():
        return v
    return f'U{ord(v):04X}'


KP = ['KP0', 'KP1', 'KP2', 'KP3', 'KP4', 'KP5', 'KP6', 'KP7', 'KP8', 'KP9']
KPNAV = ['KP_Insert', 'KP_End', 'KP_Down', 'KP_Next', 'KP_Left', 'KP_Begin', 'KP_Right', 'KP_Home', 'KP_Up', 'KP_Prior']


def write_xkb():
    lines = [
        f'    key <{EVN[k[0]]}> {{ type[Group1] = "FOUR_LEVEL", '
        f'[ {ks(k[2])}, {ks(k[3])}, {ks(k[4])}, {ks(k[5])} ] }};  // {k[1]}'
        for k in KEYS
    ]
    # Number pad: Num Lock on (or Shift) = level 2 = Rohingya digit; off = navigation, as on every layout.
    pad = [f'    key <{KP[i]}> {{ type[Group1] = "KEYPAD", [ {KPNAV[i]}, {ks(PAD[i][2])} ] }};' for i in range(10)]
    xkb = (
        f"""// {NAME} {VERSION}: Rohingya Script phonetic layout based on the US key positions.
// {CREDIT}.
// Generated by desktop/layout/gen_layouts.py from layoutD.json (layout of 29 Dec 2026). Do not edit by hand.
// Install: copy to /usr/share/X11/xkb/symbols/rhg (or ~/.config/xkb/symbols/rhg); try: setxkbmap rhg
// Right Alt (AltGr) types English (US). The automatic Sakin needs the RLI IBus engine or the m17n method.

default partial alphanumeric_keys keypad_keys
xkb_symbols "phonetic" {{
    name[Group1] = "Rohingya ({NAME})";

"""
        + '\n'.join(lines)
        + '\n\n'
        + '\n'.join(pad)
        + """

    include "level3(ralt_switch)"
};
"""
    )
    d = mk(os.path.join(R, 'linux', 'xkb', 'symbols'))
    open(os.path.join(d, 'rhg'), 'w', encoding='utf-8').write(xkb)
    entry = f"""<!-- {NAME}: add inside <layoutList> of /usr/share/X11/xkb/rules/evdev.xml (and base.xml),
     or ~/.config/xkb/rules/evdev.xml. Done for you by linux/xkb/install-xkb.sh. -->
<layout>
  <configItem>
    <name>rhg</name>
    <shortDescription>rhg</shortDescription>
    <description>Rohingya ({NAME})</description>
    <languageList>
      <iso639Id>rhg</iso639Id>
    </languageList>
  </configItem>
  <variantList/>
</layout>
"""
    open(os.path.join(R, 'linux', 'xkb', 'rhg-evdev-layout.xml'), 'w', encoding='utf-8').write(entry)


# ------------------------------------------------------------------ m17n (.mim) with auto Sakin
TAKES = [
    0x10D01,
    0x10D02,
    0x10D03,
    0x10D04,
    0x10D07,
    0x10D08,
    0x10D09,
    0x10D0A,
    0x10D0F,
    0x10D10,
    0x10D12,
    0x10D13,
    0x10D16,
    0x10D17,
    0x10D19,
]
TONES = [0x10D24, 0x10D25, 0x10D26]
THOSSI, SAKIN = 0x10D27, 0x10D22
VOWEL_FIRST, VOWEL_LAST = 0x10D1D, 0x10D21
WORD_FIRST, WORD_LAST = 0x10D00, 0x10D27
# Characters before the cursor searched for the word's vowel sign (the typing programs keep the same amount).
# m17n has no loop, so the search is a chain of one macro per position.
LOOKBACK = 64
SEPS = [' ', '\u060c', '\u061f', '\u06d4', '\u061b', '.', '!', '?', ':', ',']
M17N_KEY = {
    'OEM_3': '`',
    'OEM_MINUS': '-',
    'OEM_PLUS': '=',
    'OEM_4': '[',
    'OEM_6': ']',
    'OEM_5': '\\',
    'OEM_1': ';',
    'OEM_7': "'",
    'OEM_COMMA': ',',
    'OEM_PERIOD': '.',
    'OEM_2': '/',
}
US_SHIFT = {
    '`': '~',
    '1': '!',
    '2': '@',
    '3': '#',
    '4': '$',
    '5': '%',
    '6': '^',
    '7': '&',
    '8': '*',
    '9': '(',
    '0': ')',
    '-': '_',
    '=': '+',
    '[': '{',
    ']': '}',
    '\\': '|',
    ';': ':',
    "'": '"',
    ',': '<',
    '.': '>',
    '/': '?',
}


def mstr(s):
    return '"' + ''.join('\\\\' if c == '\\' else '\\"' if c == '"' else c for c in s) + '"'


def write_m17n():
    # The m17n layout works on the characters the US layout sends, so a key is named by its US character.
    rules = []
    for k in KEYS:
        if k[0] == 'SPACE':
            continue
        base = k[4] if k[0] not in M17N_KEY else M17N_KEY[k[0]]
        base_ch = base.lower() if base.isalpha() else base
        shift_ch = base_ch.upper() if base_ch.isalpha() else US_SHIFT[base_ch]
        for keych, out in ((base_ch, k[2]), (shift_ch, k[3])):
            if out is None:
                rules.append(f'  ({mstr(keych)} (nothing))')  # Shift on a key with no second character: nothing
            elif out == '-':
                # two hyphens make a long dash, as in the phone app
                rules.append(f'  ({mstr(keych)} (cond ((= @-1 0x2D) (delete @-1) (insert 0x2014)) (1 (insert "-"))))')
            elif out in SEPS:
                rules.append(f'  ({mstr(keych)} (sep {mstr(out)}))')
            else:
                rules.append(f'  ({mstr(keych)} {mstr(out)})')
    rules.append('  (" " (sep " "))')
    for i in range(10):
        rules.append(f'  ((KP_{i}) {mstr(PAD[i][2])})')  # number pad (Num Lock on): Rohingya digits
    takes = ' '.join(f'(= @-1 0x{c:X})' for c in TAKES)

    # Thossi is looked past like the engine does; m17n has no loop, so up to 4 Thossi in a row are covered
    def after_thossi(n):
        th = ' '.join(f'(= @-{i} 0x{THOSSI:X})' for i in range(1, n + 1))
        lt = ' '.join(f'(= @-{n + 1} 0x{c:X})' for c in TAKES)
        return f'   ((& {th} (| {lt})) (vowel-at-1))'

    thossi_rules = chr(10).join(after_thossi(n) for n in range(1, 5))

    def in_range(i, first, last):
        return f'(& (>= @-{i} 0x{first:X}) (<= @-{i} 0x{last:X}))'

    def find_vowel(i):
        further = f'\n   ({in_range(i, WORD_FIRST, WORD_LAST)} (vowel-at-{i + 1}))' if i < LOOKBACK else ''
        return f""" (vowel-at-{i}
  (cond
   ({in_range(i, VOWEL_FIRST, VOWEL_LAST)} (insert 0x{SAKIN:X})){further}))"""

    vowel_search = chr(10).join(find_vowel(i) for i in range(LOOKBACK, 0, -1))
    mim = f''';; {NAME} {VERSION}: m17n input method for the Rohingya Script.
;; {CREDIT}.
;; Generated by desktop/layout/gen_layouts.py from layoutD.json (layout of 29 Dec 2026). Do not edit by hand.
;; Works with ibus-m17n and fcitx5-m17n. Install: copy to ~/.m17n.d/ (or /usr/share/m17n/), restart IBus/Fcitx.
;; Automatic Sakin (forever Sakin rule): at the end of a word (space, ، ؟ ۔ ؛ . ! ? : ,) that has a vowel sign
;; (A, I, U, E, O), a Sakin is added after Ba Pa Tha Ta Ha Kha Fa Dha Sa Sha Ga La Wa Kinna-Wa Kinna-Ya, also
;; when Thossi sits on the letter, never when a tone mark (Tela, Har Bhai, Taana) is on it.
;; Needs surrounding text from the app.
;; The Sakin key (Shift+S) types a Sakin wherever it is pressed, after any letter.
;; Enter is left to the application (m17n cannot add a Sakin and still pass Enter on); the RLI IBus engine does it.

(input-method rhg rli-phonetic)

(description "{NAME}: Rohingya phonetic keyboard published by Shofi Alom.
Letters on their sound keys of the US layout, Shift for the second letter or mark,
Rohingya digits, automatic Sakin. {CREDIT}.")

(title "𐴌𐴟")

(variable)
(command)

(macro
{vowel_search}
 (sakin-if-needed
  (cond
   ((| {takes}) (vowel-at-1))
{thossi_rules}))
 (nothing))

(map
 (trans
{chr(10).join(rules)}
  ))

(module)

(state
 (init
  (trans)))
'''
    # Word-ending keys: add the Sakin when the rule says so, then type the key.
    out = []
    for line in mim.split('\n'):
        s = line.strip()
        if s.startswith('(') and ' (sep ' in s:
            key, arg = s[1:].split(' (sep ', 1)
            arg = arg[:-2]
            line = f'  ({key} (sakin-if-needed) (insert {arg}))'
        out.append(line)
    mim = '\n'.join(out)
    d = mk(os.path.join(R, 'linux', 'm17n'))
    open(os.path.join(d, 'rhg-rli-phonetic.mim'), 'w', encoding='utf-8').write(mim)


if __name__ == '__main__':
    write_klc()
    write_keylayout()
    write_xkb()
    write_m17n()
    print('written: windows/klc, mac/keylayout bundle, linux/xkb, linux/m17n')

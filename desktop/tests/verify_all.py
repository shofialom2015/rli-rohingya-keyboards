"""RLI Rohingya Phonetic: checks EVERY computer build against the frozen layout (layoutD.json).
Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
Run from desktop/:  python3 tests/verify_all.py

Checks, key by key, plain + Shift (+ AltGr/Option = English US, number pad = Rohingya digits):
  1 engine (librsk_desktop.so, Linux key codes)       5 macOS .keylayout (XML)
  2 Windows/Mac/Linux key code tables agree             6 Linux XKB (compiled + typed with libxkbcommon)
  3 forever Sakin rule, all 28 letters, engine + m17n   7 m17n method (typed with libm17n)
  4 Windows .klc (MSKLC source)                         8 GNOME on-screen keyboard file
  9 random typing: m17n and engine give the same text (auto Sakin) on thousands of random key runs
Exit code 0 only when every check passes."""

import atexit
import ctypes
import hashlib
import json
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile

D = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOCK = json.load(open(os.path.join(D, 'layout', 'layoutD.json'), encoding='utf-8'))
assert hashlib.sha256(open(os.path.join(D, 'layout', 'layoutD.json'), 'rb').read()).hexdigest().startswith('057542df')
US = {
    'Backquote': ('`', '~'),
    'Minus': ('-', '_'),
    'Equal': ('=', '+'),
    'BracketLeft': ('[', '{'),
    'BracketRight': (']', '}'),
    'Backslash': ('\\', '|'),
    'Semicolon': (';', ':'),
    'Quote': ("'", '"'),
    'Comma': (',', '<'),
    'Period': ('.', '>'),
    'Slash': ('/', '?'),
}
for d, s in zip('1234567890', '!@#$%^&*()', strict=True):
    US['Digit' + d] = (d, s)
for c in 'QWERTYUIOPASDFGHJKLZXCVBNM':
    US['Key' + c] = (c.lower(), c)
EV = {
    'Backquote': 41,
    'Minus': 12,
    'Equal': 13,
    'BracketLeft': 26,
    'BracketRight': 27,
    'Backslash': 43,
    'Semicolon': 39,
    'Quote': 40,
    'Comma': 51,
    'Period': 52,
    'Slash': 53,
}
for i, d in enumerate('1234567890'):
    EV['Digit' + d] = 2 + i
for row, codes in (('QWERTYUIOP', range(16, 26)), ('ASDFGHJKL', range(30, 39)), ('ZXCVBNM', range(44, 51))):
    for c, n in zip(row, codes, strict=True):
        EV['Key' + c] = n
MACK = {
    'Backquote': 50,
    'Digit1': 18,
    'Digit2': 19,
    'Digit3': 20,
    'Digit4': 21,
    'Digit5': 23,
    'Digit6': 22,
    'Digit7': 26,
    'Digit8': 28,
    'Digit9': 25,
    'Digit0': 29,
    'Minus': 27,
    'Equal': 24,
    'KeyQ': 12,
    'KeyW': 13,
    'KeyE': 14,
    'KeyR': 15,
    'KeyT': 17,
    'KeyY': 16,
    'KeyU': 32,
    'KeyI': 34,
    'KeyO': 31,
    'KeyP': 35,
    'BracketLeft': 33,
    'BracketRight': 30,
    'Backslash': 42,
    'KeyA': 0,
    'KeyS': 1,
    'KeyD': 2,
    'KeyF': 3,
    'KeyG': 5,
    'KeyH': 4,
    'KeyJ': 38,
    'KeyK': 40,
    'KeyL': 37,
    'Semicolon': 41,
    'Quote': 39,
    'KeyZ': 6,
    'KeyX': 7,
    'KeyC': 8,
    'KeyV': 9,
    'KeyB': 11,
    'KeyN': 45,
    'KeyM': 46,
    'Comma': 43,
    'Period': 47,
    'Slash': 44,
}
DIG = [chr(0x10D30 + i) for i in range(10)]
TAKES = {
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
}
NEVER = {
    0x10D00,
    0x10D05,
    0x10D06,
    0x10D0B,
    0x10D0C,
    0x10D0D,
    0x10D0E,
    0x10D11,
    0x10D14,
    0x10D15,
    0x10D18,
    0x10D1A,
    0x10D1B,
}
VOWELS = {chr(c) for c in range(0x10D1D, 0x10D22)}
A = '\U00010d1d'


def auto(word):
    """The automatic Sakin due when `word` ends: after one of the 15 letters (Thossi looked past), and only when the
    word has a vowel sign."""
    last = word.rstrip('\U00010d27')[-1:]
    return '\U00010d22' if last and ord(last) in TAKES and VOWELS & set(word) else ''


fails = []
counts = {}


def check(section, ok, what):
    counts[section] = counts.get(section, 0) + 1
    if not ok:
        fails.append(f'[{section}] {what}')


def show(s):
    return 'nothing' if s is None else ' '.join(f'U+{ord(c):04X}' for c in s)


# 1-3 engine ---------------------------------------------------------------------------------
class R(ctypes.Structure):
    _fields_ = [('action', ctypes.c_int32), ('dc', ctypes.c_uint32), ('du', ctypes.c_uint32), ('ins', ctypes.c_void_p)]


LIB = ctypes.CDLL(os.path.join(D, 'target', 'release', 'librsk_desktop.so'))
LIB.rsk_press.restype = R
LIB.rsk_press.argtypes = [ctypes.c_char_p, ctypes.c_int32, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_int32]
LIB.rsk_free.argtypes = [ctypes.c_void_p]


def eng(before, plat, code, mods):
    r = LIB.rsk_press(before.encode(), plat, code, mods, 0)
    s = ctypes.string_at(r.ins).decode() if r.ins else ''
    if r.ins:
        LIB.rsk_free(r.ins)
    if r.action == 0:
        return 'PASS'
    if r.action == 1:
        return None
    return before[: len(before) - r.dc] + s


def alone(x):
    return x  # every key types as pressed on its own, the Sakin key included


def alone_e(x):
    return x


for code, (p, s, _) in LOCK.items():
    p, s = alone_e(p), alone_e(s)
    for plat, kc in ((2, EV[code]), (1, MACK[code])):
        check('1 engine', eng('', plat, kc, 0) == p, f'{code} plain {show(eng("", plat, kc, 0))} want {show(p)}')
        check('1 engine', eng('', plat, kc, 1) == s, f'{code} shift')
        check('1 engine', eng('', plat, kc, 2) == US[code][0], f'{code} AltGr')
        check('1 engine', eng('', plat, kc, 3) == US[code][1], f'{code} AltGr+Shift')
for i, (w, m, e) in enumerate(
    zip(
        range(0x60, 0x6A),
        [82, 83, 84, 85, 86, 87, 88, 89, 91, 92],
        [82, 79, 80, 81, 75, 76, 77, 71, 72, 73],
        strict=True,
    )
):
    for plat, kc in ((0, w), (1, m), (2, e)):
        check('2 codes', eng('', plat, kc, 0) == DIG[i], f'numpad {i} platform {plat}')
        check('2 codes', eng('', plat, kc, 1) == 'PASS', f'Shift+numpad {i} must pass')
WINVK = {c: (ord(c[-1]) if c.startswith(('Key', 'Digit')) else None) for c in LOCK}
WINVK.update(
    {
        'Backquote': 0xC0,
        'Minus': 0xBD,
        'Equal': 0xBB,
        'BracketLeft': 0xDB,
        'BracketRight': 0xDD,
        'Backslash': 0xDC,
        'Semicolon': 0xBA,
        'Quote': 0xDE,
        'Comma': 0xBC,
        'Period': 0xBE,
        'Slash': 0xBF,
    }
)
for code, (p, s, _) in LOCK.items():
    check(
        '2 codes',
        eng('', 0, WINVK[code], 0) == alone_e(p) and eng('', 0, WINVK[code], 1) == alone_e(s),
        f'Windows {code}',
    )
for c in TAKES | NEVER:
    for word in (chr(c), A + chr(c), A + chr(c) + '\U00010d27'):  # alone, and in a word with a vowel sign
        out = eng(word, 2, 57, 0)
        check('3 Sakin rule', out == word + auto(word) + ' ', f'engine {show(word)}: {show(out)}')
    for pre in (chr(c), chr(c) + '\U00010d27'):  # the Sakin key (Shift+S) types a Sakin after every letter
        check('3 Sakin rule', eng(pre, 2, EV['KeyS'], 1) == pre + '\U00010d22', f'Sakin key after {show(pre)}')
    check('3 Sakin rule', eng(A + chr(c) + '\U00010d25', 2, 57, 0) == A + chr(c) + '\U00010d25 ', f'Tela U+{c:X}')

# 4 Windows .klc ------------------------------------------------------------------------------
klc = open(os.path.join(D, 'windows', 'klc', 'RLIRohg.klc'), encoding='utf-16').read().replace('\r\n', '\n')
lay = klc.split('\nLAYOUT')[1].split('\nLIGATURE')[0]
lig = klc.split('\nLIGATURE')[1].split('\nKEYNAME')[0]
VKN = {
    'Backquote': 'OEM_3',
    'Minus': 'OEM_MINUS',
    'Equal': 'OEM_PLUS',
    'BracketLeft': 'OEM_4',
    'BracketRight': 'OEM_6',
    'Backslash': 'OEM_5',
    'Semicolon': 'OEM_1',
    'Quote': 'OEM_7',
    'Comma': 'OEM_COMMA',
    'Period': 'OEM_PERIOD',
    'Slash': 'OEM_2',
}
rows = {}
ligs = {}
for ln in lay.split('\n'):
    f = ln.split('//')[0].split()
    if len(f) == 8 and re.fullmatch(r'[0-9a-f]{2}', f[0]):
        rows[f[1]] = f[3:]
for ln in lig.split('\n'):
    f = ln.split('//')[0].split()
    if len(f) >= 3 and not ln.startswith('//'):
        ligs[(f[0], int(f[1]))] = (
            ''.join(chr(int(x, 16)) for x in f[2:]).encode('utf-16', 'surrogatepass').decode('utf-16')
        )


def klc_out(vk, col):
    v = rows[vk][col]
    if v == '-1':
        return None
    if v == '%%':
        return ligs[(vk, col)]
    return chr(int(v, 16))


for code, (p, s, _) in LOCK.items():
    vk = VKN.get(code, code[-1])
    for col, want in ((0, p), (1, s), (3, US[code][0]), (4, US[code][1])):
        got = klc_out(vk, col)
        check('4 Windows klc', got == want, f'{code} column {col}: {show(got)} want {show(want)}')
check('4 Windows klc', klc_out('SPACE', 0) == ' ', 'space')

# 5 macOS .keylayout -------------------------------------------------------------------------
kl = os.path.join(
    D, 'mac', 'keylayout', 'RLI Rohingya Phonetic.bundle', 'Contents', 'Resources', 'RLI Rohingya Phonetic.keylayout'
)
txt = open(kl, encoding='utf-8').read()
# Parse by hand (XML 1.1 control characters are not accepted by Python's parser).
maps = {}
for idx, body in re.findall(r'<keyMap index="(\d+)">(.*?)</keyMap>', txt, re.S):
    maps[int(idx)] = {int(c): ('out', o) for c, o in re.findall(r'<key code="(\d+)" output="([^"]*)"/>', body)}
    maps[int(idx)].update({int(c): ('act', o) for c, o in re.findall(r'<key code="(\d+)" action="([^"]*)"/>', body)})
ACT = {}
for aid, body in re.findall(r'<action id="([^"]+)">(.*?)</action>', txt, re.S):
    ACT[aid] = {
        st: (dict(re.findall(r'(\w+)="([^"]*)"', w)))
        for st, w in [(re.search(r'state="([^"]+)"', w).group(1), w) for w in re.findall(r'<when [^>]*/>', body)]
    }


def mac_press(m, k, state):
    """(text, next state) for key k in keyMap m from state, like UCKeyTranslate."""
    if k not in maps[m]:
        return '', 'none'
    kind, v = maps[m][k]
    if kind == 'out':
        return unx(v), 'none'
    w = ACT[v].get(state) or ACT[v]['none']
    return unx(w.get('output', '')), w.get('next', 'none')


def unx(o):
    o = re.sub(r'&#x([0-9A-Fa-f]+);', lambda m: chr(int(m.group(1), 16)), o)
    return (
        o.replace('&quot;', '"').replace('&lt;', '<').replace('&gt;', '>').replace('&apos;', "'").replace('&amp;', '&')
    )


for code, (p, s, _) in LOCK.items():
    k = MACK[code]
    for m, want in (
        (0, alone(p)),
        (1, alone(s)),
        (2, US[code][0]),
        (3, US[code][1]),
        (4, US[code][0]),
        (5, US[code][1]),
    ):
        got = mac_press(m, k, 'none')[0] or None
        check('5 macOS keylayout', got == want, f'{code} map {m}: {show(got)} want {show(want)}')
for i, k in enumerate([82, 83, 84, 85, 86, 87, 88, 89, 91, 92]):
    check(
        '5 macOS keylayout',
        mac_press(0, k, 'none')[0] == DIG[i] and mac_press(2, k, 'none')[0] == str(i),
        f'numpad {i}',
    )
for m in maps:
    for k in (36, 48, 51, 53, 123, 124, 125, 126, 76, 117):
        check('5 macOS keylayout', k in maps[m], f'map {m} lacks system key {k}')
check('5 macOS keylayout', 'version="1.1"' in txt and 'group="126"' in txt and 'maxout="4"' in txt, 'header')
for aid, ws in ACT.items():
    check(
        '5 macOS keylayout',
        list(ws)[0] == 'none' and all(('output' in w or 'next' in w) for w in ws.values()),
        f'action {aid}',
    )
# Sakin rule in the Mac layout itself: the letter alone and after a vowel sign, then space
a_code, a_map = next((c, m) for c, v in LOCK.items() for m in (0, 1) if v[m] == A)
for code, (p, s_, _) in LOCK.items():
    for m, ch in ((0, p), (1, s_)):
        if ch and 0x10D00 <= ord(ch) <= 0x10D1B:
            for lead in ([], [(a_map, MACK[a_code])]):
                text, st = '', 'none'
                for km_, k in lead + [(m, MACK[code]), (0, 49)]:
                    o, st = mac_press(km_, k, st)
                    text += o
                word = (A if lead else '') + ch
                check('3 Sakin rule', text == word + auto(word) + ' ', f'Mac layout {show(word)}: {show(text)}')

# 6 Linux XKB (compiled with xkbcommon, keys typed level by level) -----------------------------
X = ctypes.CDLL('libxkbcommon.so.0')
X.xkb_context_new.restype = ctypes.c_void_p
X.xkb_context_include_path_append.argtypes = [ctypes.c_void_p, ctypes.c_char_p]


class Names(ctypes.Structure):
    _fields_ = [(n, ctypes.c_char_p) for n in ('rules', 'model', 'layout', 'variant', 'options')]


X.xkb_keymap_new_from_names.restype = ctypes.c_void_p
X.xkb_keymap_new_from_names.argtypes = [ctypes.c_void_p, ctypes.POINTER(Names), ctypes.c_int]
X.xkb_state_new.restype = ctypes.c_void_p
X.xkb_state_new.argtypes = [ctypes.c_void_p]
X.xkb_state_update_key.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int]
X.xkb_state_key_get_utf8.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_char_p, ctypes.c_size_t]
X.xkb_state_unref.argtypes = [ctypes.c_void_p]
ctx = X.xkb_context_new(1)  # no default includes
tmp = '/tmp/rli-xkb-test'
os.makedirs(tmp + '/symbols', exist_ok=True)
shutil.copy(os.path.join(D, 'linux', 'xkb', 'symbols', 'rhg'), tmp + '/symbols/rhg')
X.xkb_context_include_path_append(ctx, tmp.encode())
X.xkb_context_include_path_append(ctx, b'/usr/share/X11/xkb')
km = X.xkb_keymap_new_from_names(ctx, ctypes.byref(Names(b'evdev', b'pc105', b'rhg', b'', b'')), 0)
check('6 Linux XKB', bool(km), 'keymap compiles')


def xtype(keys, held):
    st = X.xkb_state_new(km)
    for h in held:
        X.xkb_state_update_key(st, h + 8, 1)
    out = []
    for k in keys:
        b = ctypes.create_string_buffer(64)
        X.xkb_state_key_get_utf8(st, k + 8, b, 64)
        out.append(b.value.decode())
    X.xkb_state_unref(st)
    return out


SHIFT, RALT, NUML = 42, 100, 69
if km:
    for code, (p, s, _) in LOCK.items():
        k = EV[code]
        for held, want in (([], p), ([SHIFT], s), ([RALT], US[code][0]), ([RALT, SHIFT], US[code][1])):
            got = xtype([k], held)[0] or None
            check('6 Linux XKB', got == want, f'{code} held {held}: {show(got)} want {show(want)}')
    st = X.xkb_state_new(km)
    X.xkb_state_update_key(st, NUML + 8, 1)
    X.xkb_state_update_key(st, NUML + 8, 0)  # Num Lock on
    for i, k in enumerate([82, 79, 80, 81, 75, 76, 77, 71, 72, 73]):
        b = ctypes.create_string_buffer(64)
        X.xkb_state_key_get_utf8(st, k + 8, b, 64)
        check('6 Linux XKB', b.value.decode() == DIG[i], f'numpad {i} with Num Lock: {b.value.decode()!r}')
    check('6 Linux XKB', xtype([57], [])[0] == ' ', 'space')

# 7 m17n --------------------------------------------------------------------------------------
# tests/m17ntest is built from tests/m17ntest.c when libm17n is present. It reads the input method from a private
# temporary home (.m17n.d), so the copy in this repository is tested, never one installed for the user.
M = os.environ.get('M17NTEST', os.path.join(D, 'tests', 'm17ntest'))
if not os.path.exists(M) and shutil.which('gcc'):
    subprocess.run(
        [
            'sh',
            '-c',
            f'gcc -O2 -o "{M}" "{M}.c" $(pkg-config --cflags --libs m17n-shell 2>/dev/null || echo -lm17n -lm17n-core)',
        ],
        capture_output=True,
    )
M17N_HOME = tempfile.mkdtemp(prefix='rli-m17n-')
atexit.register(shutil.rmtree, M17N_HOME, True)
os.makedirs(os.path.join(M17N_HOME, '.m17n.d'))
shutil.copy(os.path.join(D, 'linux', 'm17n', 'rhg-rli-phonetic.mim'), os.path.join(M17N_HOME, '.m17n.d'))
M17N_ENV = dict(os.environ, HOME=M17N_HOME)


def m17n(seq):
    inp = '\n'.join(' ' if k == ' ' else k for k in seq) + '\nPRINT\n'
    return subprocess.run([M], input=inp.encode(), capture_output=True, env=M17N_ENV).stdout.decode().rstrip('\n')


if os.path.exists(M):
    for code, (p, s, _) in LOCK.items():
        for ch, want in ((US[code][0], alone(p)), (US[code][1], alone(s))):
            got = m17n([ch]) or None
            check('7 m17n', got == want, f'{code} key {ch!r}: {show(got)} want {show(want)}')
    for i in range(10):
        check('7 m17n', m17n([f'KP_{i}']) == DIG[i], f'KP_{i}')
    # Sakin rule in m17n, every letter: the letter alone and after a vowel sign, then space
    letter_key = {v[0]: US[c][0] for c, v in LOCK.items() if v[0]} | {v[1]: US[c][1] for c, v in LOCK.items() if v[1]}
    for c in TAKES | NEVER:
        for word in (chr(c), A + chr(c)):
            got = m17n([letter_key[x] for x in word] + [' '])
            check('3 Sakin rule', got == word + auto(word) + ' ', f'm17n {show(word)}: {show(got)}')
else:
    fails.append('[7 m17n] test program missing: build tests/m17ntest.c first')

# 8 GNOME on-screen keyboard -------------------------------------------------------------------
g = json.load(open(os.path.join(D, 'linux', 'gnome-osk', 'rhg.json'), encoding='utf-8'))
lv = {level['level']: level for level in g['levels']}
plain_letters = [LOCK[c][0] for r in ('QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM') for c in ['Key' + x for x in r]]
shift_letters = [LOCK[c][1] for r in ('QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM') for c in ['Key' + x for x in r]]


def keys_of(level):
    out = []
    for row in lv[level]['rows']:
        for k in row:
            st = k.get('strings') or []
            if st and len(st[0]) == 1 and 0x10D00 <= ord(st[0]) <= 0x10D27:
                out.append(st[0])
            elif not st and not k.get('action') and not k.get('keyval'):
                out.append(None)
    return out


gp = keys_of('default')
check('8 GNOME OSK', [x for x in gp if x] == plain_letters, f'letters level: {gp}')
gs = [x for x in keys_of('shift')]
check('8 GNOME OSK', [x for x in gs if x] == [x for x in shift_letters if x], f'shift level: {gs}')

# 9 random typing: m17n == engine ---------------------------------------------------------------
if os.path.exists(M):
    rnd = random.Random(19122026)
    keys = [(c, sh) for c in LOCK for sh in (0, 1) if LOCK[c][sh]] + [(' ', 0)] * 12
    for _ in range(int(os.environ.get('RUNS', '1500'))):
        seq = [rnd.choice(keys) for _ in range(rnd.randint(1, 14))]
        text = ''
        for c, sh in seq:
            r = eng(text, 2, 57 if c == ' ' else EV[c], sh)
            text = text if r is None else r
        mk = [' ' if c == ' ' else US[c][sh] for c, sh in seq]
        got = m17n(mk)
        check('9 random m17n = engine', got == text, f'{mk}: m17n {show(got)} engine {show(text)}')

# Mac expectations used by the real-Mac test (mac/test/make-expect.py) agree with this simulator
subprocess.run(
    [sys.executable, os.path.join(D, 'mac', 'test', 'make-expect.py'), '/tmp/rli-mac-expect.json'], capture_output=True
)
MODMAP = {0: 0, 0x200: 1, 0x800: 2, 0xA00: 3}
for keys_, want in json.load(open('/tmp/rli-mac-expect.json', encoding='utf-8')):
    st, got = 'none', ''
    for k, mods in keys_:
        o, st = mac_press(MODMAP[mods], k, st)
        got += o
    check('5 macOS keylayout', got == want, f'Mac test expectation {keys_}: {show(got)} want {show(want)}')

# 10 random typing: Mac layout (state machine) == engine -----------------------------------------
rnd = random.Random(20261219)
keys = [(c, sh, al) for c in LOCK for sh in (0, 1) for al in (0, 0, 0, 1)] + [(' ', 0, 0)] * 15
for _ in range(int(os.environ.get('RUNS', '1500'))):
    seq = [rnd.choice(keys) for _ in range(rnd.randint(1, 14))]
    text, st, mtext = '', 'none', ''
    for c, sh, al in seq:
        r = eng(text, 2, 57 if c == ' ' else EV[c], sh | (al << 1))
        text = text if r is None else r
        o, st = mac_press(sh + 2 * al, 49 if c == ' ' else MACK[c], st)
        mtext += o
    if '--' in mtext or '...' in mtext:
        continue  # long dash and three dots are engine extras
    check('10 random Mac layout = engine', mtext == text, f'{seq}: mac {show(mtext)} engine {show(text)}')


def _e(seq):
    t = ''
    for c, sh, al in seq:
        if al:
            continue
        r = eng(t, 2, 57 if c == ' ' else EV[c], sh)
        t = t if r is None else r
    return t


# 11 penetration test: random typing for PEN_SECONDS (0 = skip; 600 = the 10-minute test) ----------------
PEN = int(os.environ.get('PEN_SECONDS', '0'))
if PEN:
    import time

    seed = int(os.environ.get('PEN_SEED', str(int(time.time()))))
    print('penetration test seed', seed)
    prnd = random.Random(seed)
    WORDS = (
        open(os.path.join(os.path.dirname(D), 'engine-rust', 'rsk-core', 'data', 'words.txt'), encoding='utf-8')
        .read()
        .split()
    )
    if not WORDS:
        # Public source without the word list: random words of letters and vowel signs instead.
        letters = [chr(c) for c in range(0x10D00, 0x10D1C)] + [chr(c) for c in range(0x10D1D, 0x10D22)]
        WORDS = [''.join(prnd.choice(letters) for _ in range(prnd.randint(2, 7))) for _ in range(500)]
    BAD = {
        '\u200e': 'LRM',
        '\u200f': 'RLM',
        '\u200d': 'ZWJ',
        '\u200c': 'ZWNJ',
        '\u0640': 'Tatweel',
        '\U00010d1c': 'Va',
        '\u061c': 'ALM',
        '\u202a': 'LRE',
        '\u202b': 'RLE',
        '\u202c': 'PDF',
        '\u2066': 'LRI',
        '\u2067': 'RLI',
        '\u2069': 'PDI',
    }
    SK, TH = '\U00010d22', '\U00010d27'
    pkeys = (
        [(c, sh, al) for c in LOCK for sh in (0, 1) for al in (0, 0, 0, 0, 1)]
        + [(' ', 0, 0)] * 15
        + [('KeyS', 1, 0)] * 10
    )

    def auto_ok(t, i):
        return auto(re.search('[\U00010d00-\U00010d27]*$', t[:i]).group()) == SK

    end, n, nm = time.time() + PEN, 0, 0
    while time.time() < end:
        n += 1
        prefix = ' '.join(prnd.choice(WORDS) for _ in range(prnd.randint(0, 3)))
        if prefix and prnd.random() < 0.5:
            prefix += ' '
        seq = [prnd.choice(pkeys) for _ in range(prnd.randint(1, 20))]
        text, st, mtext, alone = prefix, 'none', '', ''
        for c, sh, al in seq:
            for which in (0, 1):
                t0 = text if which == 0 else alone
                r = eng(t0, 2, 57 if c == ' ' else EV[c], sh | (al << 1))
                t1 = t0 if r is None else r
                if (c, sh, al) == ('KeyS', 1, 0):
                    # The Sakin key types one Sakin wherever it is pressed, and nothing else
                    check('11 penetration', t1 == t0 + SK, f'Sakin key {show(t0)} -> {show(t1)} seq {seq}')
                elif t1.count(SK) > t0.count(SK):
                    # Any other key: a Sakin it adds is the automatic one, only after the 15 letters
                    # (Thossi is looked past)
                    k = len(os.path.commonprefix([t0, t1]))
                    new = [i for i in range(k, len(t1)) if t1[i] == SK]
                    check(
                        '11 penetration',
                        all(auto_ok(t1, i) for i in new),
                        f'automatic Sakin {show(t0)} -> {show(t1)} seq {seq}',
                    )
                if which == 0:
                    text = t1
                else:
                    alone = t1
            o, st = mac_press(sh + 2 * al, 49 if c == ' ' else MACK[c], st)
            mtext += o
        for t in (text, alone):
            bad = [BAD[ch] for ch in t if ch in BAD]
            check('11 penetration', not bad, f'hidden/forbidden {bad} in {show(t)} seq {seq}')
        if '--' not in mtext and '...' not in mtext:
            check('11 penetration', mtext == alone, f'Mac {show(mtext)} engine {show(alone)} seq {seq}')
        if os.path.exists(M) and n % 10 == 0 and TH * 5 not in _e(seq):
            nm += 1
            check(
                '11 penetration',
                m17n([' ' if c == ' ' else US[c][sh] for c, sh, al in seq if not al]) == _e(seq),
                f'm17n vs engine {seq}',
            )
    print(f'penetration test: {n} random typings in {PEN} s, {nm} also through m17n')

print('\n'.join(f'{k}: {v} checks' for k, v in sorted(counts.items())))
print(f'TOTAL {sum(counts.values())} checks, {len(fails)} failed')
for f in fails[:40]:
    print('FAIL', f)
sys.exit(1 if fails else 0)

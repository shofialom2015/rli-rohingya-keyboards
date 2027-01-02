"""Writes expect.json for keylayout-test.swift from layoutD.json: (Mac key code, modifiers, text)."""

import json
import os
import sys

D = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L = json.load(open(os.path.join(D, 'layout', 'layoutD.json'), encoding='utf-8'))
sys.path.insert(0, os.path.join(D, 'tests'))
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
SHIFT, OPTION = 0x200, 0x800  # Carbon shiftKey, optionKey
SAKIN = '\U00010d22'


def alone(x):
    """What a key types on its own: the Sakin key types a Sakin wherever it is pressed, like every other key."""
    return x or ''


out = []
for code, (p, s, _) in L.items():
    k = MACK[code]
    out += [
        [[[k, 0]], alone(p)],
        [[[k, SHIFT]], alone(s)],
        [[[k, OPTION]], US[code][0]],
        [[[k, OPTION | SHIFT]], US[code][1]],
    ]
for i, k in enumerate([82, 83, 84, 85, 86, 87, 88, 89, 91, 92]):
    out += [[[[k, 0]], chr(0x10D30 + i)], [[[k, OPTION]], str(i)]]
# Automatic Sakin built into the layout (only in a word with a vowel sign): every letter alone and after the vowel A,
# then space, and some longer words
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
A, VOWEL_A = MACK['KeyA'], '\U00010d1d'
for code, (p, s, _) in L.items():
    for mods, ch in ((0, p), (SHIFT, s)):
        if ch and 0x10D00 <= ord(ch) <= 0x10D1B:
            k = MACK[code]
            out.append([[[k, mods], [49, 0]], ch + ' '])  # no vowel sign in the word: no Sakin
            out.append([[[A, 0], [k, mods], [49, 0]], VOWEL_A + ch + (SAKIN if ord(ch) in TAKES else '') + ' '])
B, V, TELA_KEY, SAKIN_KEY, PERIOD = MACK['KeyB'], MACK['KeyV'], MACK['KeyF'], MACK['KeyS'], MACK['Period']
AB = VOWEL_A + '\U00010d01'
out += [
    [[[A, 0], [B, 0], [V, SHIFT], [49, 0]], AB + '\U00010d27' + SAKIN + ' '],  # Thossi -> Sakin
    [[[A, 0], [B, 0], [TELA_KEY, SHIFT], [49, 0]], AB + '\U00010d25 '],  # Tela -> no Sakin
    [[[A, 0], [B, 0], [SAKIN_KEY, SHIFT], [49, 0]], AB + SAKIN + ' '],  # typed by hand: not doubled
    [[[A, 0], [B, 0], [PERIOD, 0]], AB + SAKIN + '\u06d4'],  # full stop ends the word
    [[[A, 0], [B, 0], [49, 0], [49, 0]], AB + SAKIN + '  '],  # second space plain
    [[[A, 0], [49, 0], [B, 0], [49, 0]], VOWEL_A + ' \U00010d01 '],  # the vowel belongs to the word before
]
# The Sakin key (Shift+S) types a Sakin wherever it is pressed
for code, (p, s, _) in L.items():
    for mods, ch in ((0, p), (SHIFT, s)):
        if ch and 0x10D00 <= ord(ch) <= 0x10D1B:
            k = MACK[code]
            out.append([[[k, mods], [SAKIN_KEY, SHIFT]], ch + SAKIN])
            out.append([[[k, mods], [V, SHIFT], [SAKIN_KEY, SHIFT]], ch + '\U00010d27' + SAKIN])
            # typed by hand after one of the 13: no automatic Sakin is added on top at the space
            out.append([[[A, 0], [k, mods], [SAKIN_KEY, SHIFT], [49, 0]], VOWEL_A + ch + SAKIN + ' '])
out += [
    [[[B, 0], [SAKIN_KEY, SHIFT], [SAKIN_KEY, SHIFT]], '\U00010d01' + SAKIN + SAKIN],  # pressed twice: twice
    [[[B, 0], [TELA_KEY, SHIFT], [SAKIN_KEY, SHIFT]], '\U00010d01\U00010d25' + SAKIN],  # after a tone mark
    [[[SAKIN_KEY, SHIFT], [49, 0]], SAKIN + ' '],  # start of the line
    [[[A, 0], [B, 0], [49, 0], [SAKIN_KEY, SHIFT]], AB + SAKIN + ' ' + SAKIN],  # after a space
]
json.dump(out, open(sys.argv[1], 'w', encoding='utf-8'), ensure_ascii=False)
print(len(out), 'expected key sequences')

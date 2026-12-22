#!/bin/sh
# Lists the XKB layout "Rohingya (RLI Rohingya Phonetic)" in Settings > Keyboard (GNOME, KDE, Xfce ...).
# Run as root. Adds one <layout> entry to evdev.xml and base.xml, marked so it can be removed cleanly.
# Remove again:  sudo install-xkb.sh --remove     Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
set -e
D=$(cd "$(dirname "$0")" && pwd)
SYM=/usr/share/X11/xkb/symbols/rhg
[ -f "$SYM" ] || { [ -f "$D/symbols/rhg" ] && cp "$D/symbols/rhg" "$SYM"; }
ENTRY="$D/rhg-evdev-layout.xml"
for f in /usr/share/X11/xkb/rules/evdev.xml /usr/share/X11/xkb/rules/base.xml; do
  [ -f "$f" ] || continue
  python3 - "$f" "$ENTRY" "${1:-}" <<'P'
import re, sys, shutil
p, entry, mode = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(p, encoding='utf-8').read()
s = re.sub(r'\s*<!-- RLI Rohingya Phonetic -->.*?<!-- /RLI Rohingya Phonetic -->', '', s, flags=re.S)
if mode != '--remove':
    if '<name>rhg</name>' in s:
        print(p, ': rhg is already listed (shipped by xkeyboard-config?)'); sys.exit(0)
    e = re.sub(r'<!--.*?-->\s*', '', open(entry, encoding='utf-8').read(), flags=re.S).strip()
    block = '\n    <!-- RLI Rohingya Phonetic -->\n    ' + e.replace('\n', '\n    ') + '\n    <!-- /RLI Rohingya Phonetic -->'
    shutil.copy(p, p + '.before-rli')
    s = s.replace('<layoutList>', '<layoutList>' + block, 1)
open(p, 'w', encoding='utf-8').write(s)
print(p, ': done')
P
done
echo "Log out and in, then add Rohingya (RLI Rohingya Phonetic) in Settings > Keyboard."

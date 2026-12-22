#!/bin/bash
# Builds rli-rohingya-phonetic_<ver>_<arch>.deb (Ubuntu, Debian, Mint, Pop!_OS: any system with IBus).
# Contains: native IBus engine (C + Rust typing engine, one file), m17n method, XKB symbols, GNOME on-screen keyboard file, font.
set -e
H=$(cd "$(dirname "$0")" && pwd); V=2.0.9; A=${ARCH:-amd64}; T=${TARGET:-}
# The engine is always rebuilt, so an old engine binary can never be packed.
(cd "$H/.." && cargo build --release -p rsk-desktop ${T:+--target "$T"} >/dev/null) && "$H/build-engine.sh"
R=$(mktemp -d)/rli-rohingya-phonetic_${V}_$A
install -Dm755 "$H/rli-engine" "$R/usr/lib/rli-keyboard/rli-engine"
install -Dm644 "$H/rli-keyboard.xml" "$R/usr/share/ibus/component/rli-keyboard.xml"
install -Dm644 "$H/rli-keyboard.svg" "$R/usr/share/rli-keyboard/rli-keyboard.svg"
install -Dm644 "$H/m17n/rhg-rli-phonetic.mim" "$R/usr/share/m17n/rhg-rli-phonetic.mim"
install -Dm644 "$H/xkb/symbols/rhg" "$R/usr/share/X11/xkb/symbols/rhg"
install -Dm644 "$H/xkb/rhg-evdev-layout.xml" "$R/usr/share/rli-keyboard/rhg-evdev-layout.xml"
install -Dm755 "$H/xkb/install-xkb.sh" "$R/usr/share/rli-keyboard/install-xkb.sh"
install -Dm644 "$H/gnome-osk/rhg.json" "$R/usr/share/rli-keyboard/gnome-osk/rhg.json"
install -Dm644 "$H/../fonts/RLISans-Regular.ttf" "$R/usr/share/fonts/truetype/rli-keyboard/RLISans-Regular.ttf"  # see ../fonts/SOURCE.md
install -Dm644 "$H/../fonts/OFL.txt" "$R/usr/share/doc/rli-rohingya-phonetic/OFL-font.txt"
install -Dm644 "$H/README-LINUX.txt" "$R/usr/share/doc/rli-rohingya-phonetic/README.txt"
install -Dm755 "$H/add-input-source.py" "$R/usr/lib/rli-keyboard/add-input-source.py"
install -Dm644 "$H/rli-rohingya-phonetic-setup.desktop" "$R/etc/xdg/autostart/rli-rohingya-phonetic-setup.desktop"
mkdir -p "$R/DEBIAN"
cat > "$R/DEBIAN/control" <<C
Package: rli-rohingya-phonetic
Version: $V
Architecture: $A
Maintainer: Shofi Alom <info@shofialom.com>
Depends: ibus (>= 1.5), libibus-1.0-5 (>= 1.5), libc6, python3
Suggests: ibus-m17n | fcitx5-m17n
Replaces: rli-keyboard
Conflicts: rli-keyboard
Section: utils
Priority: optional
Homepage: https://www.rohingyalanguageinstitute.org
Description: RLI Rohingya Phonetic (Rohingya Keyboard by RLI)
 The standard keyboard layout published by Shofi Alom, Founder of the
 Rohingya Language Institute: a phonetic layout based on the US key positions, with the same typing
 engine as the phone app (automatic Sakin). IBus engine, m17n method and XKB layout.
 Designed, developed, and built by Shofi Alom. Word list: Shofi Alom, in
 collaboration with the Rohingya National Education Board (RNEB).
 Nothing typed is stored or sent.
C
cat > "$R/DEBIAN/postinst" <<'C'
#!/bin/sh
set -e
command -v fc-cache >/dev/null && fc-cache -f /usr/share/fonts/truetype/rli-keyboard || true
command -v ibus >/dev/null && ibus write-cache --system 2>/dev/null || true
# People signed in right now get the keyboard at once (IBus reloads its list); everyone else at their next login
# (/etc/xdg/autostart). Best effort: it never stops the installation.
for bus in /run/user/*/bus; do
  [ -S "$bus" ] || continue
  uid=$(basename "$(dirname "$bus")"); [ "$uid" -ge 1000 ] 2>/dev/null || continue
  user=$(getent passwd "$uid" | cut -d: -f1); [ -n "$user" ] || continue
  desk=""; pgrep -u "$uid" -x gnome-shell >/dev/null 2>&1 && desk=GNOME
  runuser -u "$user" -- env DBUS_SESSION_BUS_ADDRESS="unix:path=$bus" XDG_RUNTIME_DIR="/run/user/$uid" \
    sh -c 'ibus restart >/dev/null 2>&1; XDG_CURRENT_DESKTOP="$0" /usr/lib/rli-keyboard/add-input-source.py' "$desk" \
    >/dev/null 2>&1 || true
done
echo "RLI Rohingya Phonetic installed: it is added to your input sources (now, or at your next login). Switch with Super+Space."
C
cat > "$R/DEBIAN/postrm" <<'C'
#!/bin/sh
set -e
if [ "$1" = remove ] || [ "$1" = purge ]; then
  for f in /usr/share/X11/xkb/rules/evdev.xml /usr/share/X11/xkb/rules/base.xml; do
    [ -f "$f" ] && grep -q '<name>rhg</name>' "$f" && python3 - "$f" <<'P' || true
import re,sys
p=sys.argv[1]; s=open(p,encoding='utf-8').read()
s=re.sub(r'\s*<!-- RLI Rohingya Phonetic -->.*?<!-- /RLI Rohingya Phonetic -->','',s,flags=re.S)
open(p,'w',encoding='utf-8').write(s)
P
  done
fi
C
chmod 755 "$R/DEBIAN/postinst" "$R/DEBIAN/postrm"
mkdir -p "$H/pkg"
dpkg-deb --root-owner-group --build "$R" "$H/pkg/" >/dev/null
ls "$H/pkg/"

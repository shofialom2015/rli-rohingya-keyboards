#!/usr/bin/python3 -I
"""RLI Rohingya Phonetic: puts the keyboard in the person's input list, once, at their first login after install.
Designed and built by Shofi Alom, Founder of the Rohingya Language Institute.
Runs as the person (from /etc/xdg/autostart). GNOME/Ubuntu: Settings > Keyboard > Input Sources.
Other desktops with IBus (Mint, Xfce, MATE ...): the IBus engine list. Done once: if the person removes the
keyboard later, it is not added again. Nothing typed is read here; no network.
"""
import ast, os, shutil, subprocess, sys

ENGINE = 'rli-rohingya'
DONE = os.path.join(os.environ.get('XDG_CONFIG_HOME') or os.path.expanduser('~/.config'),
                    'rli-rohingya-phonetic', 'input-source-added')

def gs_get(schema, key):
    out = subprocess.run(['gsettings', 'get', schema, key], capture_output=True, text=True, check=True).stdout.strip()
    if out.startswith('@'):                      # "@a(ss) []" = an empty list with its type
        out = out.split(' ', 1)[1]
    return ast.literal_eval(out)

def gs_set(schema, key, value):
    subprocess.run(['gsettings', 'set', schema, key, repr(value)], check=True)

def schema_ok(schema):
    r = subprocess.run(['gsettings', 'list-keys', schema], capture_output=True, text=True)
    return r.returncode == 0

def main():
    if os.path.exists(DONE) or not shutil.which('gsettings'):
        return 0
    desktop = os.environ.get('XDG_CURRENT_DESKTOP', '').lower()
    added = False
    if any(d in desktop for d in ('gnome', 'unity', 'ubuntu', 'pop', 'budgie')) and schema_ok('org.gnome.desktop.input-sources'):
        src = [tuple(x) for x in gs_get('org.gnome.desktop.input-sources', 'sources')]
        if not src:                              # an empty list means "the system layout": keep it first
            src = [('xkb', 'us')]
        if ('ibus', ENGINE) not in src:
            gs_set('org.gnome.desktop.input-sources', 'sources', src + [('ibus', ENGINE)])
        added = True
    elif schema_ok('org.freedesktop.ibus.general'):
        eng = list(gs_get('org.freedesktop.ibus.general', 'preload-engines'))
        if not eng:
            eng = ['xkb:us::eng']
        if ENGINE not in eng:
            gs_set('org.freedesktop.ibus.general', 'preload-engines', eng + [ENGINE])
            if shutil.which('ibus'):
                subprocess.run(['ibus', 'restart'], capture_output=True)
        added = True
    if added:
        os.makedirs(os.path.dirname(DONE), exist_ok=True)
        with open(DONE, 'w') as f:
            f.write('2.0.0\n')
    return 0

if __name__ == '__main__':
    try:
        sys.exit(main())
    except Exception as e:                       # never disturb the login
        print('rli-rohingya-phonetic: input source not added:', e, file=sys.stderr)
        sys.exit(0)

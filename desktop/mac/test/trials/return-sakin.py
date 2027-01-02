"""Trial copy of the plain layout: Return, Enter and Tab also type the Sakin first when the word takes one, and Delete
keeps the word's state. Usage: return-sakin.py <layout file> (changed in place)"""
import re, sys
path = sys.argv[1]
text = open(path, encoding='utf-8').read()
SAKIN = '\U00010D22'
keys = {'36': ('aReturn', '&#x000D;'), '76': ('aEnter', '&#x0003;'), '48': ('aTab', '&#x0009;')}
# The first four maps are the Rohingya levels; the others type English and have no states.
parts = text.split('<keyMap index=')
for i in range(1, 5):
    for code, (name, out) in keys.items():
        parts[i], n = re.subn(f'code="{code}" output="[^"]*"', f'code="{code}" action="{name}"', parts[i])
        assert n == 1, (i, code, n)
    parts[i], n = re.subn('code="51" output="[^"]*"', 'code="51" action="aDelete"', parts[i])
    assert n == 1
text = '<keyMap index='.join(parts)
new = ''.join(f'    <action id="{name}"><when state="none" output="{out}"/><when state="V" output="{out}"/>'
              f'<when state="S" output="{SAKIN}{out}"/></action>\n' for name, out in keys.values())
new += ('    <action id="aDelete"><when state="none" output="&#x0008;"/><when state="V" output="&#x0008;" next="V"/>'
        '<when state="S" output="&#x0008;" next="V"/></action>\n')
text = text.replace('    <action id="aNothing">', new + '    <action id="aNothing">', 1)
open(path, 'w', encoding='utf-8').write(text)

"""Makes a trial copy of the plain layout without its automatic Sakin states: python3 stateless.py <bundle> <new bundle>"""
import plistlib
import re
import shutil
import sys
from pathlib import Path

source, target = Path(sys.argv[1]), Path(sys.argv[2])
shutil.copytree(source, target)
layout = target / "Contents/Resources/Rohingya Phonetic.keylayout"
text = layout.read_text(encoding="utf-8")
text = re.sub(r'<when state="[VS]"[^>]*/>', "", text)
text = re.sub(r'(<when state="none"[^>]*?) next="[^"]*"', r"\1", text)
text = text.replace('id="-24719" name="Rohingya Phonetic"', 'id="-24725" name="Rohingya Trial"')
layout.rename(layout.with_name("Rohingya Trial.keylayout"))
layout.with_name("Rohingya Trial.keylayout").write_text(text, encoding="utf-8")
(target / "Contents/Resources/Rohingya Phonetic.icns").unlink()
shutil.rmtree(target / "Contents/Resources/en.lproj")
info = target / "Contents/Info.plist"
data = plistlib.loads(info.read_bytes())
data["CFBundleIdentifier"] = "org.rohingyalanguageinstitute.keyboardlayout.trial"
entry = data.pop("KLInfo_Rohingya Phonetic")
entry["TISInputSourceID"] = "org.rohingyalanguageinstitute.keylayout.trial"
data["KLInfo_Rohingya Trial"] = entry
info.write_bytes(plistlib.dumps(data))

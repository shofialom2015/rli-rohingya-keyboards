#!/bin/bash
# Finds out which description of the input method macOS accepts for switching it on so that it stays on: each
# variant is a copy of the built keyboard under an id of its own, installed, registered, switched on, and then
# looked for in the person's saved list of input sources. Usage: bash test/enable-variants.sh (after build-mac.sh)
cd "$(dirname "$0")/.."
BUILT="build/Rohingya Phonetic Keyboard.app"
swiftc -O test/enable-tool.swift -o /tmp/enable-tool
B=/usr/libexec/PlistBuddy
MODES=":ComponentInputModeDict:tsInputModeListKey"
variant() {   # name, then PlistBuddy commands; @ID@ stands for the variant's bundle id
  name=$1; shift
  id="com.shofialom.inputmethod.Trial$name"
  app="/Library/Input Methods/Trial $name.app"
  sudo rm -rf "$app"; sudo cp -R "$BUILT" "$app"; sudo chown -R "$(id -un)" "$app"
  sed -i '' "s/com\.shofialom\.inputmethod\.RLIRohingyaPhonetic/$id/g; s/RLIRohingyaPhonetic_Connection/Trial${name}_Connection/" "$app/Contents/Info.plist"
  printf '"%s" = "Trial %s";\n"%s.Rohingya" = "Trial %s";\n"CFBundleName" = "Trial %s";\n' "$id" "$name" "$id" "$name" "$name" > "$app/Contents/Resources/en.lproj/InfoPlist.strings"
  for command in "$@"; do $B -c "${command//@ID@/$id}" "$app/Contents/Info.plist" || echo "  (command failed: $command)"; done
  codesign --force --deep --sign - "$app" 2>/dev/null
  sudo chown -R root:wheel "$app"
  echo "=== variant $name"
  /tmp/enable-tool "$app" "$id"
  sleep 2
  /tmp/enable-tool "$app" "$id"
  sleep 3
  /tmp/enable-tool "$app" "$id" look
  if defaults read com.apple.HIToolbox AppleEnabledInputSources | grep -q "$id"; then echo "RESULT $name: SAVED in the list of input sources"
  else echo "RESULT $name: not saved"; fi
}
variant A
variant B "Set $MODES:@ID@.Rohingya:tsInputModeScriptKey smUnicodeScript"
variant C "Set $MODES:@ID@.Rohingya:tsInputModeScriptKey smUnicodeScript" "Delete :LSBackgroundOnly"
variant D "Delete :ComponentInputModeDict"
variant E "Delete :ComponentInputModeDict" "Delete :LSBackgroundOnly"
variant F "Set $MODES:@ID@.Rohingya:tsInputModeScriptKey smUnicodeScript" "Set $MODES:@ID@.Rohingya:TISIntendedLanguage en" "Set :TISIntendedLanguage en"
variant G "Delete :ComponentInputModeDict" "Set :TISIntendedLanguage en"
variant H "Set $MODES:@ID@.Rohingya:tsInputModeScriptKey smUnicodeScript" "Delete :tsInputMethodCharacterRepertoireKey" "Delete $MODES:@ID@.Rohingya:tsInputModeCharacterRepertoireKey"
echo "=== saved list at the end"
defaults read com.apple.HIToolbox AppleEnabledInputSources
defaults read com.apple.inputsources 2>&1 | head -30

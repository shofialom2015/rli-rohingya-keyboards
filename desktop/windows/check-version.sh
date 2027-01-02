#!/bin/bash
# Prints the Windows version (from installer.nsi) and stops if any other Windows file, or the release tag given as the
# first argument (for example v2.0.21), says something else.
set -euo pipefail
cd "$(dirname "$0")"
v=$(sed -n 's/^!define VERSION "\(.*\)"$/\1/p' installer.nsi)
[[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "installer.nsi: no version found" >&2; exit 1; }
bad=0
expect() { grep -qF -- "$2" "$1" || { echo "$1: expected: $2" >&2; bad=1; }; }
expect version.rc "#define RLI_VERSION_NUM ${v//./,},0"
expect version.rc "#define RLI_VERSION_STR \"$v\""
for f in settings.manifest addlang.manifest; do expect "$f" "version=\"$v.0\" processorArchitecture"; done
if [ -n "${1:-}" ] && [ "$1" != "v$v" ]; then echo "tag $1 does not match version $v" >&2; bad=1; fi
[ "$bad" = 0 ] || exit 1
echo "$v"

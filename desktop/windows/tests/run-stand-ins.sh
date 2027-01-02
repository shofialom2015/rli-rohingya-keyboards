#!/bin/bash
# The checks of the Windows code that run on Linux, against stand-ins for Windows (see README-TESTS.md).
set -euo pipefail
cd "$(dirname "$0")"
OUT=$(mktemp -d); trap 'rm -rf "$OUT"' EXIT
CHECKS="-std=c++17 -Wall -fsanitize=address,undefined"
run() { echo "== $1"; shift; "$@" > "$OUT/log" 2>&1 || { cat "$OUT/log"; exit 1; }; tail -1 "$OUT/log"; }
(cd wordtext && g++ -std=c++17 -I../.. -o "$OUT/wordtext" test.cpp)
run 'text read from Word' "$OUT/wordtext" wordtext/stacks.txt
# shellcheck disable=SC2086 # the checks are several words on purpose
(cd passwordbox && g++ $CHECKS -Istandin -o "$OUT/passwordbox" test.cpp)
run 'password boxes' "$OUT/passwordbox"
(cd pending && g++ -std=c++17 -I../.. -o "$OUT/pending" test.cpp)
run 'files removed at restart' "$OUT/pending"
(cd fontcmap && g++ -std=c++17 -I../.. -o "$OUT/fontcmap" test.cpp)
OTHER=$(fc-list : file 2>/dev/null | grep -iE '(dejavu|liberation|noto)sans-(regular|book)?\.?ttf|DejaVuSans\.ttf|LiberationSans-Regular\.ttf' | head -1 | sed 's/: *$//' || true)
if [ -n "$OTHER" ]; then run 'font with Rohingya letters told from one without' "$OUT/fontcmap" ../../fonts/RLISans-Regular.ttf "$OTHER"; fi

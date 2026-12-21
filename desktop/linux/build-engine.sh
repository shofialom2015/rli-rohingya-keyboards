#!/bin/bash
# Builds the native IBus engine: rli-engine (C, IBus's own language) linked with the Rust typing engine (librsk_desktop.a).
# Needs: gcc, pkg-config, libibus-1.0-dev, and `cargo build --release -p rsk-desktop` done first.
set -e
H=$(cd "$(dirname "$0")" && pwd); T=${TARGET:-}; CC=${CC:-gcc}
LIB=$H/../target/${T:+$T/}release/librsk_desktop.a
# shellcheck disable=SC2046  # pkg-config prints several flags that must split into words
$CC -O2 -Wall -Wextra -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fPIE -pie -Wl,-z,relro,-z,now \
  -o "$H/rli-engine" "$H/rli-engine.c" $(pkg-config --cflags --libs ibus-1.0) "$LIB" -lpthread -ldl -lm
strip "$H/rli-engine"
echo "built $H/rli-engine"

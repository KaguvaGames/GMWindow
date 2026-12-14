#!/bin/bash
# Builds libGMWindow.so on the Ubuntu VM and copies it beside the extension. Run it ON the VM, from any folder:
#   bash ~/Github/GMWindow/tools/linux/gw_build_linux.sh [clean]
# `jammy` runs a command in an Ubuntu 22.04 area: a library built directly on 24.04 needs newer system libraries and
# does not load on 22.04. On a 22.04 machine without `jammy` the commands run directly.
# Needs: clang, cmake, ninja, libx11-dev libxext-dev libxrandr-dev libxfixes-dev
set -e
SRC="$(cd "$(dirname "$0")/../../source/GMWindow_gml/extensions/GMWindow/source" && pwd)"
cd "$SRC"
J=""; command -v jammy >/dev/null && J=jammy
[ "$1" = clean ] && rm -rf out
$J cmake --preset linux-clang-x64-release </dev/null
$J cmake --build --preset linux-clang-x64-release -j2 </dev/null
SO=$(find "$SRC/out" "$SRC/.." -maxdepth 4 -name libGMWindow.so -printf '%T@ %p\n' | sort -rn | head -1 | cut -d' ' -f2-)
[ -n "$SO" ] || { echo "no libGMWindow.so"; exit 1; }
[ "$(realpath "$SO")" = "$(realpath "$SRC/../libGMWindow.so" 2>/dev/null)" ] || cp "$SO" "$SRC/../libGMWindow.so"
ls -la "$SRC/../libGMWindow.so"
echo "newest glibc needed: $(objdump -T "$SRC/../libGMWindow.so" | grep -o 'GLIBC_[0-9.]*' | sort -V | tail -1)"
ldd "$SRC/../libGMWindow.so" | awk '{print $1}' | tr '\n' ' '; echo

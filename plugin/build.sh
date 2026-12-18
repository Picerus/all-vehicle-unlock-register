#!/bin/sh
# Builds AVURKeyless.asi on any system: pip install ziglang, then sh plugin/build.sh
set -e
cd "$(dirname "$0")"
Z="python3 -m ziglang"
T="-target x86_64-windows-gnu -O2"
mkdir -p obj
for f in hook buffer trampoline hde/hde64; do $Z cc $T -c minhook/src/$f.c -o obj/$(basename $f).o; done
$Z c++ $T -std=c++17 -shared -s -Wall -Wno-format-security -o obj/AVURKeyless.dll keyless.cpp obj/*.o sdk/lib/ViceHook.lib
mv obj/AVURKeyless.dll ../AVURKeyless.asi
rm -rf obj

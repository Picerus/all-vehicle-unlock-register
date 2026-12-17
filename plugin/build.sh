#!/bin/sh
# Builds AVURKeyless.asi on any system: pip install ziglang, then sh plugin/build.sh
cd "$(dirname "$0")" && python3 -m ziglang c++ -target x86_64-windows-gnu -O2 -std=c++17 -shared -s -Wall -Wno-format-security \
  -o AVURKeyless.dll keyless.cpp sdk/lib/ViceHook.lib && mv AVURKeyless.dll ../AVURKeyless.asi && rm -f AVURKeyless.* keyless.lib

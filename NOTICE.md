# Third-party material

`tools/natives.lua` and `tools/fake-game.lua` come from ViceHook (MIT, https://github.com/0x000NULL/vicehook).

`tools/natives.lua` lists GTA VI natives with their argument types. ViceHook makes it from its `sdk/inc/natives.h`,
which is adapted from the GTA VI NativeDB of [ScriptHook VI](https://github.com/modpapi/scripthook-vi), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The licence grants nothing over GTA VI or other Rockstar
Games / Take-Two material.

What the unnamed natives in `mod/main.lua` do was read in the notes of [vi-natives](https://github.com/ragetools/vi-natives)
and [VISE](https://github.com/letilav0/VISE). No code was copied from either.

`plugin/sdk/` is ViceHook 0.9.1's plugin SDK (MIT), and `plugin/keyless.cpp` finds a vehicle's component the way
ViceHook's `src/vehparts.cpp` does.

`plugin/minhook/` is MinHook by Tsuda Kageyu (BSD 2-clause, see its LICENSE.txt).

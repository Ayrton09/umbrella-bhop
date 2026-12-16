# Umbrella Bhop 1.0.0

Tools for bunny hop maps on Counter-Strike: Source: noblock, no fall damage, optional removal of the landing and damage slowdowns, low gravity, scouts, checkpoints and menus. Drop-in replacement for the Bhop 1.2b plugin, with the same commands, ConVars and `bhop.plugin.cfg`.

## Install

Extract `umbrella-bhop-1.0.0.zip` into the `cstrike/` folder and restart the server or change the map. The translation file is required.

Coming from Bhop 1.2b: delete `addons/sourcemod/plugins/bhop.smx` and `addons/sourcemod/translations/bhop.phrases.txt` first, and keep `cfg/sourcemod/bhop.plugin.cfg`. See the README for the full migration notes.

## Included Files

```text
addons/sourcemod/plugins/umbrella_bhop.smx
addons/sourcemod/scripting/umbrella_bhop.sp
addons/sourcemod/translations/umbrella_bhop.phrases.txt
```

## Features

- No fall damage from landing; map triggers that use the fall damage type still hurt.
- Optional removal of the landing slowdown (`sm_bhop_landslowdown`) and of the damage slowdown (`sm_bhop_damageslowdown`), both off by default.
- Low gravity per player with `!lowgrav` and `!normal`, kept after dying.
- `!scout` with a limit per life (`sm_bhop_max_scout`); the scout replaces the primary weapon.
- Checkpoints with `!s` and `!t`: you arrive standing still, and crouched if the checkpoint was saved crouched. If you disconnect, your checkpoint is kept with your SteamID until the map changes.
- Optional noblock (`sm_bhop_noblock`), on by default.
- `!bhop` menu with every action and `!bhophelp` menu with what each command does.
- Per-command cooldown against spam (`sm_bhop_cooldown`, 2 seconds by default); `!s` and `!t` have none.
- Map prefix filter (`sm_bhop_map_prefixes`, `bhop_` by default): on other maps the plugin is completely off and its commands stay silent.
- Messages and menus in the 33 SourceMod languages.

## Notes

- Requires SourceMod 1.12 or newer. Counter-Strike: Source only.
- Built against SourceMod 1.12.0-git7265.
- Auto bunny hop and the bunny hop speed cap are left to the game's `sv_autobunnyhopping` and `sv_enablebunnyhopping`.
- If another plugin already does noblock, set `sm_bhop_noblock` to `0`.
- With the default prefix `bhop_`, add other map prefixes (for example `kz_`) to `sm_bhop_map_prefixes` to use the plugin there.
- Translations other than English and Spanish have not been reviewed by native speakers yet; corrections are welcome.

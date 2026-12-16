# Umbrella Bhop

[![Release](https://img.shields.io/github/v/release/Ayrton09/umbrella-bhop?label=release&color=blue)](https://github.com/Ayrton09/umbrella-bhop/releases/latest)
[![Compile](https://github.com/Ayrton09/umbrella-bhop/actions/workflows/compile.yml/badge.svg)](https://github.com/Ayrton09/umbrella-bhop/actions/workflows/compile.yml)
![SourceMod](https://img.shields.io/badge/SourceMod-1.12%2B-orange)
![Game](https://img.shields.io/badge/game-CS%3AS-orange)
[![License](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)

Tools for bunny hop maps on Counter-Strike: Source: noblock, no fall damage, no landing or damage slowdown, low gravity, scouts, checkpoints and a menu with all of it.

It replaces the old "Bhop" 1.2b plugin by Dragonfly. It is written from scratch, but keeps the same commands, ConVars and config file, so a server that runs 1.2b only has to swap the plugin. See [Migrating from Bhop 1.2b](#migrating-from-bhop-12b).

**[Download the latest release](https://github.com/Ayrton09/umbrella-bhop/releases/latest)** · [Rewritten from scratch](#rewritten-from-scratch) · [Installation](#installation) · [ConVars](#convars) · [Commands](#commands) · [Map prefixes](#map-prefixes) · [Translations](#translations)

---

## Features

- **No fall damage** when landing. Map triggers that use the fall damage type still hurt, so pits and kill zones keep working.
- **No landing slowdown** (optional, off by default): every jump in a row is as high as the first one. Without it, CS:S makes back-to-back jumps lower.
- **No damage slowdown** (optional, off by default): getting hit costs health, but not speed.
- **Low gravity** per player with `!lowgrav`, back to normal with `!normal`. It stays after dying, until the player uses `!normal`, disconnects or the map changes, or low gravity or the plugin is turned off.
- **Scout** with `!scout`, up to a set number per life. It replaces the primary weapon the player has, so nothing is left on the ground.
- **Checkpoints:** `!s` saves where you stand, `!t` takes you back, standing still. A checkpoint saved crouched brings you back crouched, so low spots don't leave you stuck in the ceiling. If you disconnect, your checkpoint is saved with your SteamID until the map changes: reconnect and `!t` takes you back.
- **Noblock** (optional, on by default): alive players walk through each other.
- **Menus:** `!bhop` for all the actions and `!bhophelp` for what each command does.
- **Cooldown** against command spam: 2 seconds by default for each of `!scout`, `!lowgrav`, `!normal`, `!bhop`, `!bhophelp` and the help menu explanations. `!s` and `!t` are free.
- **Map prefixes:** the plugin only works on the maps you list (`bhop_` by default). On any other map it is completely off and its commands stay silent, so other plugins can use the same command names.
- Messages and menus in all 33 SourceMod languages.
- Safe to load, reload or unload with players on the server.

Not included, because CS:S already has them: auto bunny hop (`sv_autobunnyhopping 1`) and the bunny hop speed cap (`sv_enablebunnyhopping`).

## Rewritten from scratch

Bhop 1.2b dates from 2011 and uses the old SourcePawn syntax. Umbrella Bhop is a full rewrite for current SourceMod:

- **Modern syntax:** `newdecls` and methodmaps (`ConVar`, `Menu`, `Event`) instead of the old Handle functions.
- **No deprecated functions** and no third-party includes: `colors.inc` is no longer needed.
- **Clean build:** no warnings on SourceMod 1.12 and 1.13, even with warnings treated as errors.

Bugs of 1.2b that are fixed:

- **Menus:** options no longer do the wrong thing, or nothing, with some combinations of settings.
- **Damage slowdown:** the option now works; in 1.2b it never did.
- **Server console:** commands used from it no longer fill the error log.
- **Turning it off:** now undoes everything the plugin applied.
- **New players:** no longer inherit the previous player's checkpoint.
- **`!t`:** you arrive standing still, and crouched if you saved crouched, so you don't get stuck.

## Requirements

- SourceMod 1.12 or newer.
- Counter-Strike: Source. The plugin refuses to load on other games.

## Installation

1. Download `umbrella-bhop-X.Y.Z.zip` from the [latest release](https://github.com/Ayrton09/umbrella-bhop/releases/latest).
2. Extract it into the `cstrike/` folder.
3. Restart the server or change the map.

Installed files:

```text
addons/sourcemod/plugins/umbrella_bhop.smx
addons/sourcemod/scripting/umbrella_bhop.sp
addons/sourcemod/translations/umbrella_bhop.phrases.txt
```

The translation file is required: without it the plugin does not load.

By default the plugin only works on maps that start with `bhop_`. Change `sm_bhop_map_prefixes` to use it on other maps (see [Map prefixes](#map-prefixes)).

## Migrating from Bhop 1.2b

1. Delete the old files: `addons/sourcemod/plugins/bhop.smx` and `addons/sourcemod/translations/bhop.phrases.txt`. With both plugins loaded, every command answers twice, and Umbrella Bhop writes a warning to the error log if it finds `bhop.smx` loaded.
2. Install Umbrella Bhop as above.
3. Keep `cfg/sourcemod/bhop.plugin.cfg`: Umbrella Bhop reads the same file and the same ConVars.

What changes:

- The new ConVars `sm_bhop_map_prefixes`, `sm_bhop_nofalldamage` and `sm_bhop_cooldown` are not in an old config file. They use their defaults until you add them by hand, or delete the file so it is generated again. Note that the default for `sm_bhop_map_prefixes` is `bhop_`: on other maps the plugin is off until you add them.
- Removed: `sm_bhop_autobhop` and `!autobhop` (use `sv_autobunnyhopping`), and `sm_bhop_msg_show` with the join and leave messages. These lines can stay in the old config file: they are ignored without errors.
- `sm_bhop_damageslowdown` now works. In 1.2b it did nothing unless set to `2`.
- `sm_bhop_landslowdown` and `sm_bhop_damageslowdown` are off by default in a new config file (they were on in 1.2b). An existing file keeps its values.
- `sm_bhop_noblock` works as before and is on by default. Set it to `0` if the server already runs a noblock plugin.
- A checkpoint survives a reconnect on the same map.
- `!scout`, `!lowgrav`, `!normal`, `!bhop`, `!bhophelp` and the help explanations have a short cooldown (`sm_bhop_cooldown`).
- `!t` stops you at the checkpoint instead of keeping your speed, and brings you back crouched if you saved crouched.
- `!scout` replaces your primary weapon instead of dropping the new scout on the ground, and doesn't use up the limit if you already have a scout.
- The `!bhop` reminder shows once per map, on your first spawn, instead of on every spawn.
- Commands say why they can't do something (low gravity disabled, scout disabled, and so on) instead of staying silent. When the plugin is off they stay silent, as before.

## ConVars

| ConVar | Default | Description |
| --- | --- | --- |
| `sm_bhop_enabled` | `1` | `1` turns the plugin on, `0` turns it completely off. |
| `sm_bhop_map_prefixes` | `bhop_` | Comma-separated map name prefixes where the plugin works. Empty = every map. |
| `sm_bhop_nofalldamage` | `1` | `1` removes the damage taken when landing from a fall. |
| `sm_bhop_landslowdown` | `0` | `1` removes the slowdown caused by landing. |
| `sm_bhop_damageslowdown` | `0` | `1` removes the slowdown caused by taking damage. |
| `sm_bhop_gravity` | `1` | `1` allows `!lowgrav` and `!normal`. |
| `sm_bhop_gravity_value` | `0.6` | Gravity given by `!lowgrav`, from `0.1` to `1` (`1` is normal gravity). |
| `sm_bhop_noblock` | `1` | `1` lets alive players walk through each other. Set it to `0` if another plugin already does noblock. |
| `sm_bhop_max_scout` | `2` | Scouts per life with `!scout`, from `0` to `100`. `0` disables `!scout`. |
| `sm_bhop_cooldown` | `2` | Seconds before a player can use `!scout`, `!lowgrav`, `!normal`, `!bhop`, `!bhophelp` or a help explanation again, each on its own. Decimals allowed, up to `10`. `0` = no cooldown. |
| `sm_version_bhop` | | Plugin version, read only. |

ConVars are written to `cfg/sourcemod/bhop.plugin.cfg` on first run. Every ConVar can be changed at any time, without a map change. Values out of range are moved to the nearest limit.

When the plugin is turned off (or the map stops matching the prefixes), everything it applied is undone at once: players get normal gravity and collisions back, and fall damage and slowdowns are the game's again.

## Commands

| Command | Description |
| --- | --- |
| `sm_bhop` / `!bhop` | Opens the Bhop menu. You must be alive. |
| `sm_bhophelp` / `!bhophelp` | Opens the help menu, which explains each command. |
| `sm_scout` / `!scout` | Gives you a scout, up to `sm_bhop_max_scout` per life. |
| `sm_s` / `!s` | Saves a checkpoint where you stand. You must be on the ground. |
| `sm_t` / `!t` | Takes you back to your checkpoint. |
| `sm_lowgrav` / `!lowgrav` | Gives you low gravity. |
| `sm_normal` / `!normal` | Gives you normal gravity again. |

Checkpoints are kept when you die, change teams or a new round starts, and are deleted when the map changes. When a player disconnects, the checkpoint is saved with their SteamID and given back if they reconnect on the same map. Bots and players without a validated SteamID (for example `STEAM_ID_LAN`) don't get one saved.

If a command is used again before its cooldown ends, the player is told how many seconds are left, once; further tries during that wait get no answer. Picking scout, gravity or the help in the `!bhop` menu counts as using that command, and the explanations in the help menu share one cooldown.

## Map prefixes

`sm_bhop_map_prefixes` takes a comma-separated list, for example `"bhop_, kz_"`. Spaces around each prefix and empty entries are ignored, and the comparison is not case-sensitive. An empty list means every map.

On a map that doesn't match, the plugin does nothing at all: no effects, no menus, no reminder, and its commands don't answer. Another plugin with a command of the same name (for example `!s` on another game mode) keeps working.

The list in `server.cfg` or `bhop.plugin.cfg` is read when the map starts, before the first spawn.

## Translations

`umbrella_bhop.phrases.txt` has every message and menu in the 33 languages of SourceMod's `configs/languages.cfg`. Each player gets their own game language; a language that is not in the file falls back to the server language.

The languages other than English and Spanish have not been reviewed by native speakers yet: corrections are welcome.

## Building

Compile with SourceMod 1.12 or newer:

```text
spcomp addons/sourcemod/scripting/umbrella_bhop.sp -o umbrella_bhop.smx
```

Only the includes that come with SourceMod are needed.

## License

[GPLv3](LICENSE)

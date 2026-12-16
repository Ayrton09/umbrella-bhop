# Changelog

## 1.0.0

- First version, a drop-in replacement for the Bhop 1.2b plugin: same commands, ConVars and `bhop.plugin.cfg`.
- No fall damage from landing, while map triggers that use the fall damage type still hurt.
- Optional removal of the landing slowdown and of the damage slowdown, both off by default.
- Low gravity per player with `!lowgrav` and `!normal`, kept after dying.
- `!scout` with a limit per life; the scout replaces the primary weapon.
- Checkpoints with `!s` and `!t`: you arrive standing still, and crouched if the checkpoint was saved crouched. A checkpoint survives a reconnect on the same map.
- Optional noblock (`sm_bhop_noblock`), on by default.
- `!bhop` and `!bhophelp` menus.
- Per-command cooldown against spam (`sm_bhop_cooldown`, 2 seconds); `!s` and `!t` have none.
- Map prefix filter (`sm_bhop_map_prefixes`, `bhop_` by default): on other maps the plugin is completely off.
- Messages and menus in the 33 SourceMod languages.

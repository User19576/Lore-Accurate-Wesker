# Lore Accurate Wesker

[Project rules](AGENTS.md) · [Gameplay checks](docs/REFERENCE.md#regression-checks) · [Known bugs](docs/KNOWN_BUGS.md)

## Commands

- Build both ZIPs: `python3 build.py`.
- Check tracked releases: `python3 tests/check.py packages/v1.0`.
- Test a temporary build: `python3 tests/check.py`.
- Diagnostics: `diagnostics/lore_accurate_wesker_range_dump.lua` logs type methods under `[RD]`. Remove it from autorun after probing live classes.

## Current source

`src/lore_accurate_wesker_v1.0.lua` runs as Debug. Standard strips marked Debug blocks.
Both use native melee eligibility. Read `docs/REFERENCE.md` before behavior changes.

## Historical scripts (local only)

`archive/scripts/` contains legacy Lua scripts using `Hotkeys/Hotkeys`.
`archive/packages/` holds old ZIPs and RARs. Fresh clones omit both.

**Legacy v2.15:** `lore_accurate_wesker_legacy_fatal_warp_v2.15.lua` forced attacks and teleported Wesker.

1. Target detection (`UpdateBehavior`, every 4th tick): read enemies from `EnemyManager` (camera-inside refs first, then full enemy context list), keep nearest alive one in stun animation. Stun detected by matching current `MotionFsm2` node name against keywords (`Kneel`, `Stagger`, `BlowDown`).
2. Input (`UpdateHID`): if stunned target exists, Wesker >3 m away, and hotkey pressed, set `triggered` flag. Live distance re-checked here since scan runs less often.
3. Attack (`trigger_attack`, run from `UpdateBehavior` when `triggered` set): only starts from idle, walk, run, or aim states. Sets `AttackSignOwner` on player context, then forces FSM to node from `FATAL_NODES`. Node picked with seeded LCG so move varies between uses. Keep seed as is.
4. Warp (`execFatalWarp` hook): read target from `AttackSignOwner`; when distance >2.5 m, move Wesker to 1.2 m in front of target and turn him to face it. Warp start and end effects requested around move.

`is_attacking` (derived from current node name containing `ShiftH`, `Fatal`, or `BulletRush`) blocks new triggers while attack running.

**Status and UI.** `status` string, set by attack and scan code, shown in ImGui panel. Hotkey registered via `hk.setup_hotkeys` and `hk.hotkey_setter`. UI version string must be bumped when behavior changes.

**Variants.** `lore_accurate_wesker_legacy_shifth_mayhem_v1.0.lua` includes the Mayhem path. `lore_accurate_wesker_legacy_shifth_no_mayhem_v1.0.lua` omits it. Both force ShiftH directly: the animation plays without teleporting.

## Conventions that matter here

`AGENTS.md` holds full project rules, authoritative. Points most likely missed:

- Wrap every managed-object call in `pcall`, check `sdk.is_managed_object` before use. Unguarded call can crash game.
- `diagnostics/lore_accurate_wesker_range_dump.lua` must never be left in autorun.
- Behavior notes and "does not work" results belong in `docs/REFERENCE.md`. Update when behavior logic changes.

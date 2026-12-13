# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

There is no build, lint, or test tooling. Nothing runs from a shell: the `.lua` files only execute embedded in RE4 Remake under REFramework, which injects the `sdk`, `re`, `imgui`, and `log` globals.

- Test a change: copy the `.lua` file into REFramework's autorun/autoload folder (`<RE4R install>/reframework/autorun/`), launch the game, and check the "Wesker Infinite Melee" ImGui panel and the REFramework log.
- Diagnostics: `wesker_range_dump.lua` dumps type methods to the log under the `[RD]` prefix. Load it only to probe live classes, then remove it from autorun. It is very noisy.
- Release archives (`Wesker Infinite Melee v1.0*.zip/.rar`, `(No Mayhem) v1.0*.zip/.rar`) are generated deliverables and are stale relative to v2. Do not hand-edit them; re-archive after changing a shipped script.

## Architecture

The mod is a set of standalone REFramework Lua scripts. Each script is self-contained and no script requires another (except the shared `Hotkeys/Hotkeys` helper). Only `wesker_infinite_melee_v2.lua` (v2.15) is the current design; the other scripts are older variants kept for reference.

**Core idea (v2).** Native RE4R only allows melee at about 2–3 m because the position teleport inside `execFatalWarp` silently fails at longer range. v2 works around this by forcing the FSM into the native Fatal attack node and then, from a hook on `execFatalWarp`, teleporting Wesker to the target itself. The original function then runs for fine positioning. Read `REFERENCE.md` for the FSM path and the list of approaches that were already tried and failed before changing this logic.

**Control flow in `wesker_infinite_melee_v2.lua`:**

1. Target detection (`UpdateBehavior`, every 4th tick): reads enemies from `EnemyManager` (camera-inside refs first, then the full enemy context list) and keeps the nearest one that is alive and in a stun animation. Stun is detected by matching the current `MotionFsm2` node name against keywords (`Kneel`, `Stagger`, `BlowDown`).
2. Input (`UpdateHID`): if a stunned target exists, Wesker is more than 3 m away, and the hotkey is pressed, set a `triggered` flag. Live distance is re-checked here because the scan runs less often.
3. Attack (`trigger_attack`, run from `UpdateBehavior` when `triggered` is set): only starts from idle, walk, run, or aim states. It sets `AttackSignOwner` on the player context, then forces the FSM to a node from `FATAL_NODES`. The node is picked with a seeded LCG so the move varies between uses. Keep the seed as it is.
4. Warp (`execFatalWarp` hook): reads the target from `AttackSignOwner`, and when the distance is over 2.5 m, moves Wesker to 1.2 m in front of the target and turns him to face it. The warp start and end effects are requested around the move.

`is_attacking` (derived from the current node name containing `ShiftH`, `Fatal`, or `BulletRush`) blocks new triggers while an attack is running.

**Status and UI.** The `status` string, set by the attack and scan code, is shown in the ImGui panel. The hotkey is registered through `hk.setup_hotkeys` and `hk.hotkey_setter`. The version string in the UI must be bumped when behavior changes.

**Variants.** `wesker_infinite_melee.lua` is v1 with the ShiftH approach and the Mayhem path. `wesker_infinite_melee_no_mayhem.lua` is v1 without Mayhem. Both use the ShiftH direct-force method, which plays the animation but does not teleport, so new work should go into v2.

## Conventions that matter here

`AGENTS.md` holds the full project rules and is authoritative. The points most likely to be missed:

- Wrap every managed-object call in `pcall` and check `sdk.is_managed_object` before use. An unguarded call can crash the game.
- The `wesker_range_dump.lua` script must never be left in autorun.
- Behavior notes and "does not work" results belong in `REFERENCE.md`. Update it when behavior logic changes.

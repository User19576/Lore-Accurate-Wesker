# Wesker Infinite Melee (RE4R REFramework mod)

Drops a lore-accurate infinite-range melee onto Albert Wesker in RE4 Remake Mercenaries:
walk up to a *already-stunned* enemy at any distance, press the hotkey, and Wesker
warps to them and lands a Fatal kick / round kick. Reverses native RE4R classes via
the REFramework Lua SDK (`chainsaw.Ch6i5z0BodyUpdater`, `PlayerBaseContext`,
`CharacterManager`, `EnemyHeadUpdater`). Research/behavior notes live in
`REFERENCE.md` — read it before touching behavior logic.

## Repo layout

- `wesker_infinite_melee.lua`     — v1. ShiftH nodes (`ch0000_ShiftH_*`) + `Attack0-5`, pokes `_StateRedEye` field. Mayhem path included.
- `wesker_infinite_melee_no_mayhem.lua` — v1 variant, ShiftH nodes only, no Mayhem.
- `wesker_infinite_melee_v0.1.lua`   — CURRENT (v0.1). Correct approach: force FSM to `ch0_902_FATAL_KICK`/`ch0_902_FATAL_ROUND_KICK`, hook `execFatalWarp` to snap position at range. This is the file to extend.
- `wesker_range_dump.lua`          — diagnostic only. Dumps matching type methods/signatures to `log.info` (`[RD]` prefix). Load it in-game to probe live classes, then remove.
- `REFERENCE.md`                   — authoritative behavior + FSM path + "what does NOT work" notes.
- `packages/Wesker Infinite Melee v1.0*.zip/.rar`, `packages/Wesker Infinite Melee (No Mayhem) v1.0*.zip/.rar` — release archives, generated deliverables. Do not hand-edit.

## Dev environment

Not a standard project: no git repo, no package manager, no build/lint/test step.
The scripts only run embedded inside RE4R under REFramework (which injects the
`sdk`, `re`, `imgui`, `log` globals). Nothing here is runnable from a shell.

To test: copy the `.lua` into REFramework's script autoload dir (typically
`<RE4R install>/reframework/autorun/` or the `autoload` folder the framework
adds), launch the game, and observe the in-game ImGui panel (window title
"Wesker Infinite Melee", shows live `status`/version string) plus the logs.

## Conventions

- **Every** call into a managed object is wrapped in `pcall` and null/validity
  checked (`sdk.is_managed_object(...)`) — an unguarded call can crash the game.
  Follow this everywhere; it is the #1 rule of this codebase.
  Pattern: `local ok, x = pcall(function() return obj:call("...") end)` then `if not ok or not x ...`.
- Managed call style: `mgr:call("getPlayerContextRef")` / `get_*` property
  getters, explicit-ish `obj:call` rather than dot access.
- Lifecycle via `re.on_application_entry("UpdateHID"/"UpdateBehavior", ...)`;
  debug UI via `re.on_draw_ui` + `imgui.tree_node`. Hotkeys through the shared
  `require("Hotkeys/Hotkeys")` helper, default `F`. New features reused the
  `hk.setup_hotkeys` / `hk.check_hotkey` / `hk.hotkey_setter` trio.
- Naming: `local foo = x`, snake_case Lua files, `_no_mayhem` / `_v2` / `_range_dump`
  suffixes denote variants + tooling. Version is a hardcoded string in the UI
  `imgui.text("v2.15 ...")` — bump it there when behavior changes.
- Deterministic state where relevant: `lcg_pick(n)` selects the melee node so
  the move isn't always the same one; keep it seeded as-is.
- Diagnostics print via `log.info` with a prefix (e.g. `[RD]`).

## Pitfalls

- **`execFatalWarp` fails silently at extended range** — native `CharacterManager`
  teleport only works ~2-3 m. That's exactly why v2 exists: the warp must be
  forced inside the execFatalWarp hook (see REFERENCE.md "Correct Approach").
- Approaches that DON'T work (already tested, don't re-try blindly):
  `isEnableFatal` override alone, continuous `set_AttackSignOwner`, bare
  `playRunMotion`, no-arg `requestWarpMoveAttack()`, and direct ShiftH FSM force
  (plays but never teleports). v2's Fatal-node + execFatalWarp hook is the path.
- Target scanning only looks at camera-inside enemy refs, falling back to the
  enemy context list; an enemy out of scope reads as "not stunned". Mind this
  when the mod seems to ignore a target.
- `wesker_range_dump.lua` is a firehose — never leave it in autorun.
- The ZIP/RAR `v1.0` releases are stale relative to `wesker_infinite_melee_v2.lua`
  (`v2.15`); re-archive if you ship.
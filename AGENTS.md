# Lore Accurate Wesker (RE4 Remake Mercenaries)

- Extend `src/lore_accurate_wesker_v1.0.lua`, the shared source for Standard and Debug.
- Read `docs/REFERENCE.md` before behavior changes. Record in-game findings there; track unresolved issues in `docs/KNOWN_BUGS.md`. Changing `FatalWarp` lengths alone failed to extend prompt. Let game handle input, movement, animation, VFX.
- Load only one edition. Keep `diagnostics/` separate: the melee trace hooks the same method and the range dump floods logs.
- Track both release ZIPs in `packages/v1.0/`. Keep `archive/` local. Never package diagnostics or legacy scripts.

## Hook invariants

- Guard managed calls with `pcall`, nil checks, `sdk.is_managed_object`. In `UpdateBehavior`, identify Wesker by `chainsaw.Ch6i5z0BodyUpdater` on player body. Observed `id=200000` not verified player ID.
- Hook `chainsaw.FatalRangeUserdata.getRangeXZ` once. Resolve enum values at runtime. Pair pre/post hooks with `thread.get_hook_storage()`, check session identity so nested calls and toggles can't leak overrides.
- Extend only positive, shorter `FatalKick`, `FatalRoundKick`, `FatalNotice` results. Keep 0.2 m `outCheck` margin. Return original `retval` on errors, player changes, unrelated queries.

## Verification

- Syntax: `luac -p src/lore_accurate_wesker_v1.0.lua`. Offline tests: `python3 tests/check.py`.
- Release: run `python3 build.py`, then `python3 tests/check.py packages/v1.0`. Bump the ImGui version for behavior changes.
- Gameplay: test each edition separately with REFramework `5bae470`. See `docs/REFERENCE.md` for regression checks.
- Copy `src/lore_accurate_wesker_v1.0.lua` to `<RE4R>/reframework/autorun/` to test Debug. Select Wesker, then choose **Lore Accurate Wesker - Debug → Enable for Wesker**. Starts off; disables on player loss or change.
- Stun enemy beyond 10 m. Check prompt, travel, hit separately, including first attack of fresh match. `[WNE]` logs first override per type and exit flag; counter measures queries, not hits.
- Local Steam log (two spaces before `BIOHAZARD`): `rg -F '[WNE]' "$HOME/.local/share/Steam/steamapps/common/RESIDENT EVIL 4  BIOHAZARD RE4/re2_framework_log.txt"`.

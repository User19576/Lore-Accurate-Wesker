# Lore Accurate Wesker (RE4 Remake Mercenaries)

## One source, two editions

- `src/lore_accurate_wesker_v1.0.lua` runs as Debug. `build.py` strips `-- BEGIN DEBUG` / `-- END DEBUG` blocks for Standard. Keep shared fixes outside those blocks.
- Both ZIPs install the same autorun file. Load one edition. Keep `diagnostics/` out of autorun: melee trace hooks the same method; range dump floods logs.
- Before behavior changes, read [the reference](docs/REFERENCE.md). Record gameplay findings there and unresolved issues in [known bugs](docs/KNOWN_BUGS.md). `FatalWarp` length changes alone failed to extend the prompt.

## Hook invariants

- Guard managed calls with `pcall`, nil checks and `sdk.is_managed_object`. Identify Wesker in `UpdateBehavior` via `chainsaw.Ch6i5z0BodyUpdater` on the player body. `id=200000` is unverified.
- Hook `chainsaw.FatalRangeUserdata.getRangeXZ` once. Resolve enums at runtime. Pair callbacks through `thread.get_hook_storage()` and check session identity. Return `retval` on errors, player changes or unrelated queries.
- Extend only positive, shorter `FatalKick`, `FatalRoundKick` and `FatalNotice` ranges. Notice adds 3 m; `outCheck` adds 0.2 m. Leave input, targeting, movement, animation and effects to RE4.

## Verification

- From repo root: `python3 tests/check.py` builds temporary ZIPs and mocks REFramework. `lua tests/test_melee_reach.lua` isolates Debug collision and cleanup checks.
- `python3 build.py` overwrites both tracked ZIPs. Verify with `python3 tests/check.py packages/v1.0`.
- For behavior changes, bump the Lua filename, `local version` and `VERSION` in `build.py` together. Tests hardcode the version, paths and UI title. Update README links too.
- [In-game checks](docs/REFERENCE.md#regression-checks): keep REFramework `5bae470` for mod compatibility. Test the first dash beyond 10 m. Check prompt, travel and damage separately. Debug counts range queries, not hits.
- Local Steam log (two spaces before `BIOHAZARD`): `rg -F '[WNE]' "$HOME/.local/share/Steam/steamapps/common/RESIDENT EVIL 4  BIOHAZARD RE4/re2_framework_log.txt"`.

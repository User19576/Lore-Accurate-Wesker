# Repository Restructure Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Separate the playable mod, diagnostics, documentation and local archive.

**Architecture:** Keep the single Lua source and root build command. Use the source basename for both Fluffy packages.

**Tech Stack:** Lua, Python 3, Git, REFramework.

**Spec:** [Completed restructure](../../../TODO.md#done--v10), with the approved local archive layout below.

## Global Constraints

- Preserve uncommitted edits, installed mods, v1.0 ZIPs and all Lua payloads.
- Keep the three old scripts and six old packages local. Preserve Git history.

## Review Focus

- Both v1.0 archives must rebuild byte-for-byte without the local archive.
- No old scripts or packages in the Git index.
- No lost archive files or overwritten destinations.
- Direct Lua tests must still work from the repository root.
- Relative documentation links must survive the moves.

---

### Task 1: Separate files and verify both editions

**Files:** `build.py`, `tests/check.py`, `tests/test_melee_reach.lua`, `.gitignore`, root Lua and Markdown files, `packages/`.

**Interfaces:** `python3 build.py` reads `src/lore_accurate_wesker_v1.0.lua` and `docs/modinfo.ini`. Output remains `packages/v1.0/`.

- [x] Record SHA-256 values and run `python3 tests/check.py packages/v1.0` as a baseline.
- [x] Update both test paths. Confirm the new source location is required.
- [x] Move the source into `src/`, diagnostic scripts into `diagnostics/` and reference and bug notes into `docs/`. Update build input.
- [x] Ignore `/archive/`. Move legacy scripts to `archive/scripts/` and old ZIPs and RARs to `archive/packages/`. Untrack only archived scripts.
- [x] Update project guidance, links, changelog and General TODO.
- [x] Check hashes, Git exclusions, documentation links and `luac -p` for each Lua file. Run `lua tests/test_melee_reach.lua` and `python3 tests/check.py`. Rebuild without local files and compare both ZIPs.

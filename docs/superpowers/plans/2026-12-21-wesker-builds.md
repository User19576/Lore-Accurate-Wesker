# Wesker Infinite Melee editions implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan. Track steps using checkboxes.

**Goal:** Build two Fluffy Mod Manager ZIPs and install Standard locally.

**Architecture:** Keep `wesker_native_eligibility_test.lua` runnable as Debug. Omit marked Debug sections when packaging Standard. Use one script path and one range implementation.

**Tech Stack:** Lua, REFramework, Python 3 standard library.

**Spec:** [Approved design](../specs/2026-12-21-wesker-builds-design.md)

## Global Constraints

- Preserve the pinned REFramework build, existing mod files, legacy packages and native gameplay. No new collision experiments.
- Use `docs/modinfo.ini` and version 0.13. Credit UnseenXD as in the previous packages.

## Review Focus

- Character swaps must invalidate outstanding calls and resume only on Wesker.
- Saved disable must survive restarts. Malformed settings must not break loading.
- Distance changes must preserve the +3 m notice margin, +0.2 m exit margin and longer native checks.
- Debug experiments must remain manual, reversible and absent from Standard.
- Both ZIPs must have valid metadata and the same single autorun path.

### Task 1: Build and verify both editions

**Files:** `wesker_native_eligibility_test.lua`, `build.py`, `tests/editions.lua`, `tests/check.py`, `README.md`, `REFERENCE.md`.

**Interfaces:** `python3 build.py` reads the Lua source and INI template, writes `packages/` archives. `python3 tests/check.py` runs each archive under mocked REFramework callbacks.

- [x] Before packaging, run `lua tests/editions.lua wesker_native_eligibility_test.lua standard`. Expect the current manual-only script to fail automatic activation.
- [x] Implement Standard activation and JSON preferences, Debug controls and last-attack display. Package both with `modinfo.ini`.
- [x] Run `python3 tests/check.py`. Expect settings, role changes, range guards, archive contents, UI and hook checks to pass. Run the existing collision harness against Debug.
- [x] Document installation and contributor testing. Back up the current script, install verified Standard and compare all neighboring scripts and DLLs.

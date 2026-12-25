# Changelog

[Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/). Two-part versions. No formal SemVer policy.
Dates: package builds for 1.0 and 0.13; first recorded playtests for 0.1–0.12.

## Unreleased

### Added

- [MIT + No Claude (MITNC-1.0)](LICENSE) license in the repository and both Fluffy ZIPs.

### Changed

- Clarified [Fluffy installation](README.md#install-with-fluffy-mod-manager), edition switching and REFramework settings.
- Consolidated contributor instructions in [AGENTS.md](AGENTS.md). Local planning files stay out of Git.

## [1.0] - 2026-12-22

Both editions playtested in Mercenaries. [Long dashes can still miss](docs/KNOWN_BUGS.md#bug-002--melee-may-miss-after-a-long-dash).

### Added

- [Standard and Debug ZIPs](packages/v1.0/) now ship in the repository.

### Changed

- Renamed **Wesker Infinite Melee** to **Lore Accurate Wesker**. Gameplay and Standard settings carry over from 0.13.
- Both editions install `reframework/autorun/lore_accurate_wesker_v1.0.lua`.
  **Upgrade:** Disable the old package. Move manual copies of `wesker_native_eligibility_test.lua` out of `autorun/`. Enable one edition.
- Moved source to `src/`, tools to `diagnostics/`, reference and bug notes to `docs/`.

### Removed

- Retired three legacy scripts. Old scripts and packages stay local in `archive/`.

## [0.13] - 2026-12-21

### Added

- Separate Fluffy packages. Both require REFramework. No `_ScriptCore` dependency.
- **Standard** activates for Wesker and pauses for other characters. Saves toggle and range (10–100 m, default 100 m).
- **Debug** shows the last traced attack: distance, collision renewals and target hit callbacks.
- Offline tests for package contents, settings, character changes, collision cleanup.

### Changed

- Manual activation, temporary settings, experimental timing and collision controls stay in Debug. Standard changes only melee prompt range.

## [0.12] - 2026-12-21

### Changed

- Experimental radius of attack sphere 6 raised 1.15 → 1.30 m. 35.7 m dash still missed. Further reach experiments paused.

## [0.11] - 2026-12-21

### Changed

- Reach trial expanded to spheres 4, 5, 6, each 1.15 m. Logged distance from each sphere to target before restoring radius.

## [0.10] - 2026-12-21

### Changed

- Tested spheres 5 and 6 together at 1.15 m and 1.05 m. Measured distance to target while larger radii active.

## [0.9] - 2026-12-21

### Added

- Optional reach trial for long `ShiftH_500_Attack` dashes. Sphere 5 enlarged 15 cm during collision renewals, restored after physics updates.

## [0.8] - 2026-12-21

### Changed

- Collision diagnostics now include individual body colliders. Traces identify which damage shape registered first hit.

## [0.7] - 2026-12-21

### Added

- Measured 3D gap between Wesker attack and selected enemy damage shapes. Flagged incomplete readings.

## [0.6] - 2026-12-14

### Added

- Traced up to six attack shapes during long dashes, counted collision checks on selected enemy separate from bystanders.

## [0.5] - 2026-12-14

### Added

- Tracked original target health and hit events even when game cleared or changed selection.

## [0.4] - 2026-12-14

### Added

- Logged Wesker position and first attack shape during dash to compare hits vs misses.

## [0.3] - 2026-12-14

### Fixed

- Fixed attack request detection. Renewals now run. Long dashes can still miss.

## [0.2] - 2026-12-14

### Added

- Optional 200 ms trial to renew attack collision requests on long dashes. First implementation detected no eligible requests.

## [0.1] - 2026-12-14

### Changed

- Replaced the hotkey and forced animations with the native melee prompt. Extended Wesker’s regular melee range check to 100 m.
- Override limited to Wesker. Switching characters disabled it.

[1.0]: README.md#install-with-fluffy-mod-manager
[0.13]: docs/REFERENCE.md#v013-standard-and-debug
[0.12]: docs/REFERENCE.md#bug-002-v012-sphere-6-trial
[0.11]: docs/REFERENCE.md#bug-002-v011-three-sphere-trial
[0.10]: docs/REFERENCE.md#bug-002-v010-paired-sphere-trial
[0.9]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.8]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.7]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.6]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.5]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.4]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.3]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.2]: docs/REFERENCE.md#bug-002-temporary-200-ms-trial
[0.1]: docs/REFERENCE.md#native-eligibility-experiment-2026-12-14

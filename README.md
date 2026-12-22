# Lore Accurate Wesker v1.0

**Resident Evil 4 Remake · The Mercenaries** — Set Wesker’s regular melee range to **10–100 m**.
Stun an enemy. Use the usual melee prompt. Native targeting, movement, animation and effects stay intact.

| Download one ZIP | Activation | Settings |
|---|---|---|
| [Standard v1.0](packages/v1.0/Lore%20Accurate%20Wesker%20-%20Standard%20v1.0.zip) | Automatic for Wesker | Saved range and toggle |
| [Debug v1.0](packages/v1.0/Lore%20Accurate%20Wesker%20-%20Debug%20v1.0.zip) | Manual | Temporary settings, attack traces, collision experiments |

**Long dashes can miss.** Wesker may reach the target without dealing damage.
Lower the range to limit long dashes. No confirmed safe distance.
[Mayhem range remains unconfirmed](docs/KNOWN_BUGS.md#mayhem-mode--range-extension-unconfirmed).

[Changelog](CHANGELOG.md) · [Known issues](docs/KNOWN_BUGS.md) · [Roadmap](ROADMAP.md)

## Install with Fluffy Mod Manager

Requires REFramework. Tested with `5bae470`. No `_ScriptCore` needed.

1. Close RE4. Disable older Wesker melee mods.
2. Move manual copies of `wesker_native_eligibility_test.lua` and `lore_accurate_wesker_v1.0.lua` out of `reframework/autorun/`.
3. Select RE4 Remake in Fluffy. Drag in **one ZIP** and enable it.
4. Launch Mercenaries as Wesker. Open REFramework’s **Script Generated UI** for settings.

**Switching editions:** Close RE4. Disable the current edition first. Both install the same Lua file.

### Standard

**Lore Accurate Wesker** starts enabled at **100 m**. Range checks only.

- **Max melee distance:** 10–100 m. Longer native ranges stay intact.
- **Waiting for Wesker:** Other characters keep native range. Return to Wesker to resume.
- **Reset to defaults:** Enable at 100 m.
- **Settings:** `reframework/data/WeskerInfiniteMelee.json`.

### Debug (developer edition)

Open **Lore Accurate Wesker - Debug**. Check **Enable for Wesker**.
Switching characters disables Debug. Standard settings stay untouched.

- **Range overrides:** Counts modified range queries. Hits tracked separately.
- **Extend attack window (+200 ms):** Traces attacks and renews eligible collision requests during long dashes.
- **Expand attack spheres (500 only):** Enable the attack window first. Adds 15 cm to spheres 4–5 and 30 cm to sphere 6.
- **Last traced attack:** Move, displacement, renewals, target hit callbacks. `?` means missing data. Check HP to confirm damage.

Both experiments default off. They can affect nearby enemies.
If `[WNE]` reports `cleanup failed`, save the log and restart RE4.

## Report a bug

Save `re2_framework_log.txt` before restarting. Include edition, version, REFramework build, map, settings and distance.
Report prompt, travel and damage separately. For Debug, include `[WNE]` lines.

## Build and test

From repo root. Requires Python 3 and Lua 5.3+ (`lua`, `luac`).

```sh
python3 build.py
python3 tests/check.py packages/v1.0
```

- [Shared source](src/lore_accurate_wesker_v1.0.lua) runs as Debug. Standard strips `BEGIN DEBUG` / `END DEBUG` blocks.
- [Release ZIPs](packages/v1.0/) contain `modinfo.ini` from [the template](docs/modinfo.ini) and `reframework/autorun/lore_accurate_wesker_v1.0.lua`.
- `python3 tests/check.py` builds and tests temporary ZIPs. Tests mock REFramework. [Verify gameplay separately](docs/REFERENCE.md#v10-standard-and-debug).
- Keep `diagnostics/` out of `autorun/` during play. Builds need no local `archive/`.

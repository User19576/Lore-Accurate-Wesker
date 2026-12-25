# Lore Accurate Wesker v1.0

Give Wesker a regular melee range of **10–100 m** in Resident Evil 4 Remake's Mercenaries mode. Stun an enemy and use the usual melee prompt; the game still handles targeting, movement, animation and effects.

Choose one edition:

| Download | Activation | Settings |
|---|---|---|
| [Standard v1.0](packages/v1.0/Lore%20Accurate%20Wesker%20-%20Standard%20v1.0.zip) | Automatic for Wesker | Saves your range and toggle |
| [Debug v1.0](packages/v1.0/Lore%20Accurate%20Wesker%20-%20Debug%20v1.0.zip) | Manual | Temporary settings, attack traces and collision experiments |

**The first dash usually misses.** Wesker may reach an enemy without dealing damage. Lowering the range limits those long dashes, but there isn't a confirmed safe distance. [Mayhem range is still unconfirmed](docs/KNOWN_BUGS.md#mayhem-mode--range-extension-unconfirmed).

[Changelog](CHANGELOG.md) · [Known issues](docs/KNOWN_BUGS.md) · [Roadmap](ROADMAP.md) · [License](#license)

## Install with Fluffy Mod Manager

You'll need REFramework. This version was tested with `5bae470` and has no other dependencies.

1. Download the **Standard** or **Debug** ZIP from the table above.
2. Drag and drop the ZIP into Fluffy Mod Manager (FMM). No need to extract it.
3. Enable the mod in FMM.
4. Launch RE4 and open **Script Generated UI** in REFramework to adjust the settings.

To switch editions, close RE4 and disable the current edition before enabling the other. Both install the same Lua file.

### Standard

**Lore Accurate Wesker** starts enabled at **100 m** and only changes range checks.

Use **Max melee distance** to set the range between 10–100 m. Native ranges that are already longer stay unchanged. Other characters keep their native range too: the panel shows **Waiting for Wesker** until you switch back to him.

**Reset to defaults** enables the mod at 100 m. Standard saves your settings in `reframework/data/WeskerInfiniteMelee.json`.

### Debug (developer edition)

Open **Lore Accurate Wesker - Debug** and check **Enable for Wesker**. Switching characters disables Debug, and its settings are temporary. It leaves your Standard settings alone.

The panel includes these counters and experiments:

- **Range overrides** counts modified range queries, not hits. Hits are tracked separately.
- **Extend attack window (+200 ms)** traces attacks and renews eligible collision requests during long dashes.
- **Expand attack spheres (500 only)** adds 15 cm to spheres 4–5 and 30 cm to sphere 6. Enable the attack window first.
- **Last traced attack** shows the move, displacement, renewals and target hit callbacks. A `?` means data is missing. Check the enemy's HP to confirm damage.

Both experiments start off and can affect nearby enemies. If `[WNE]` reports `cleanup failed`, save the log and restart RE4.

## Report a bug

Save `re2_framework_log.txt` before restarting. Include your edition, version, REFramework build, map, settings and distance from the target.

Describe whether the prompt appeared, whether Wesker reached the enemy and whether he dealt damage. For Debug reports, include the `[WNE]` lines too.

## Build and test

If you use an AI coding agent, you can instruct it to run these commands from the repo root. You'll need Python 3 and Lua 5.3+ (`lua`, `luac`). Alternatively you can just make a `.zip` or `.rar` archive yourself with your software of choice.

```sh
python3 build.py
python3 tests/check.py packages/v1.0
```

The [shared source](src/lore_accurate_wesker_v1.0.lua) runs as Debug. The Standard build strips the `BEGIN DEBUG` / `END DEBUG` blocks. Each [release ZIP](packages/v1.0/) contains `LICENSE`, `modinfo.ini` from [the template](docs/modinfo.ini) and `reframework/autorun/lore_accurate_wesker_v1.0.lua`.

You can also run `python3 tests/check.py` to build and test temporary ZIPs. These tests mock REFramework, so [check gameplay separately](docs/REFERENCE.md#v10-standard-and-debug).

Keep `diagnostics/` out of `autorun/` during play. You don't need the local `archive/` directory to build either edition.

## License

Copyright © 2026 User19576. [MIT + No Claude (MITNC-1.0)](LICENSE).

This source-available license grants MIT-style permissions with an exclusion for Anthropic and related parties defined in Section 2. Include `LICENSE` when redistributing the mod.

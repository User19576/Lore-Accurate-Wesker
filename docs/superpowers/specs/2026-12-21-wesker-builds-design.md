# Wesker Infinite Melee: Standard and Debug

## Standard

Players install one Lua script. **Wesker Infinite Melee** shows the version,
current status, **Enable for Wesker**, **Max melee distance** (10–100 m,
default 100 m) and **Reset to defaults**. Both settings persist. At 10 m
the game keeps its usual 10 m kick and 13 m notice checks. The script never
shortens longer native ranges.

The default is enabled. Wait for a verified Wesker player body, activate
without opening the UI, stop on player loss or change, and resume when
Wesker returns. A manual disable survives character changes and restarts.
Preserve the 3 m notice allowance and 0.2 m exit margin. Leave timing,
collision, targeting, movement and animation to the game. Explain the
known long-distance miss in the panel and installation notes.

## Debug

**Wesker Infinite Melee — Debug** starts off. Keep the existing order:
manual range toggle, distance, status and range-query count, then separate
controls for the experimental 200 ms window and larger attack spheres.
Show the sphere option only with the window active. Keep experiments
session-only. Show a short last-attack summary and retain `[WNE]` logs
for contributors. Distinguish missing observations from zero hits. Debug
must leave Standard's saved settings alone.

## Approaches and scope

Standard uses the selected range-only approach. Automatic renewal or a
saved renewal option would expose unresolved collision behavior to players.
Keep those trials in Debug. Build two mutually exclusive ZIPs from the
existing eligibility script, using one autorun filename so switching
editions replaces the script. Sharing the range hook avoids divergent fixes.
Exclude the diagnostic and physics code from the Standard package.
Each Fluffy Mod Manager ZIP contains a root `modinfo.ini` populated from
`docs/modinfo.ini` and the script under `reframework/autorun/`.

Keep the pinned REFramework build, no new game dependencies, and preserve
the v0.12 script for rollback. Verify both packages offline and install
Standard locally for gameplay testing. No new collision experiments, Mayhem
claims, publishing or changes to the legacy archives.

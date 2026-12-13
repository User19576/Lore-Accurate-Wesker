# Wesker Infinite Melee — Reference

## Character Behavior (RE4R Mercenaries)

Wesker runs to stunned enemies, at a very high speed.
This is lore-accurate — Wesker's superhuman speed manifests as near-instant movement.

Sources: RE Wiki, Game8 Wesker guide, YouTube gameplay footage.

## Native range experiment (2026-12-13)

`wesker_melee_trace.lua` captured native `ShiftH_500_Attack` on clear and
obstructed paths. Over the first 40 update intervals the horizontal paths were
4.19 m and 7.17 m, respectively, with 0.04 m and 1.56 m maximum deviation
from the straight line. The approach is not a single position change.

On `ShiftH_700_Attack`, `chainsaw.Ch6i5z0BehaviorTreeAction_MFSM_FatalWarp`
had `LengthMax=5`, `LengthMaxInScreen=7`, `_DisableNavLengthRate=2`,
`_Speed=100` and both warp flags enabled. The observed `execFatalWarp` signature
is `(via.vec3 Position, via.Quaternion Rotation)`. No valid `AttackSignOwner`
position appeared in any of the three traces. Earlier assumptions about a
2–3 m limit and target ownership below are not established for vanilla attacks.

`wesker_native_range_test.lua` is a standalone, default-off experiment. Use it
without the forced melee scripts. In Mercenaries as Wesker, enable **100 m**
before stunning an enemy. Compare the native prompt at the same distance with
the toggle off and on. `[WNR]` logs distinguish live actions from templates;
arm **Wesker Melee Trace** to verify the two live values during a normal melee.
Disable the toggle to restore the saved values.

**30 m result:** Both `ShiftH_500_Attack` and `ShiftH_700_Attack` templates
read back 30/30 before approaching. The subsequent live `ShiftH_500_Attack`
also read back 30/30. Neither the prompt nor input worked outside normal range.
Changing these fields alone is insufficient. Their effect on a long-range
approach remains untested because no long-range attack started.

**100 m result (Village):** Both templates and both live actions read back
100/100. Neither the prompt nor input extended. Maximum horizontal displacement
from the first Fatal tick was 9.57 m (`ShiftH_700_Attack`) and 8.36 m
(`ShiftH_500_Attack`). These are player displacements, not target distances.
The trace did not find the selector on the head or body. `get_IsInAttackSign`
sampled false before both attacks; this is not a reliable prompt indicator.

The type dump shows `FatalRangeUserdata.getRangeXZ(CharacterKindID id,
CharacterFatalRange.Type type, Boolean outCheck)` returning `System.Single`.
`CharacterFatalRange` has `_Notice`, `_Kick`, and `_RoundKick` records with
separate `_Range` values. Check actual calls for `FatalNotice`, `FatalKick`
and `FatalRoundKick` before assuming which one controls eligibility. The
metadata alone does not establish that Wesker uses this method.

**Trace v4:** Leave the range experiment off for the baseline. Arming a trace
registers read-only observers on both `getRangeXZ` methods once per script
session. They record only while armed and return the original result. At stop
or cancellation, `[WMT]` reports up to 64 distinct groups with call counts
and first/last ticks. `id` is the raw character kind argument, not necessarily
Wesker. `range` is the game's return value, not measured enemy distance.
`phase=before` means before the first sampled Fatal node. An empty trace
doesn't establish whether the game inlined or bypassed these methods.

**v4 baseline (three attacks):** Both `getRangeXZ` methods returned the
same values in all three captures. The outer `FatalRangeUserdata` call
had `id=200000`; the meaning of this ID is unconfirmed. No dropped groups
or decode errors. All three used `ShiftH_500_Attack`.

| Type | `outCheck=false` | `outCheck=true` |
|---|---:|---:|
| `FatalKick` | 10.0 | 10.2 |
| `FatalNotice` | 13.0 | 13.2 |
| `StealthKill` | 2.0 | 2.2 |

On the tip-range attempt `FatalKick` returned 10.0 on ticks 76–205, then
10.2 on ticks 206–211. `FatalNotice` returned 13.2 on tick 212 and the
Fatal node began on tick 213. Maximum horizontal player displacement was
8.34 m. These are query values, not proof of the exact prompt threshold.
No `FatalRoundKick` calls were observed.

## Native Melee System

### Attack types on stunned enemies
- `FATAL_KICK` — thrust punch (head stun)
- `FATAL_ROUND_KICK` — chikyo chagi / spinning side kick (leg stun)
- Wesker has 6 total melee moves (2 per stun type: head, leg, parry)

### Native FSM path (confirmed via in-game dump)
```
Fatal.FatalAttack.ch0_902_FATAL_KICK.ch0000_ShiftH_500_Attack
Fatal.FatalAttack.ch0_902_FATAL_ROUND_KICK.[ShiftH node]
```
- `ch0_902_FATAL_KICK` = entire attack animation (approach warp + strike as one clip)
- `ch0000_ShiftH_*` = the actual hit sub-state within the animation
- FSM reports the same node name during BOTH the approach and the strike phases

### execFatalWarp
- Method on `chainsaw.Ch6i5z0BodyUpdater`
- Handles the POSITION teleport during the animation
- Reads `AttackSignOwner` from player context to know the target
- At native range (~2-3m): works correctly, instantly places Wesker at attack position
- At extended range: fails silently — Wesker plays animation in place
- **Fix**: hook `execFatalWarp`, force position teleport ourselves at any range, then let original run

## Key Types

| Type | Purpose |
|---|---|
| `chainsaw.Ch6i5z0BodyUpdater` | Wesker body updater, has `execFatalWarp`, `requestWarpMoveAttack`, `playRunMotion` |
| `chainsaw.PlayerBaseContext` | Player context, has `set_AttackSignOwner`, `get_IsInAttackSign` |
| `chainsaw.CharacterManager` | Singleton, `getPlayerContextRef()`, `get_EnemyManager()` |
| `chainsaw.EnemyHeadUpdater` | Enemy component, has `isEnableFatal(chainsaw.CharacterContext)` |

## What Does NOT Work (tested)

- `isEnableFatal` override alone → no prompt, game has spatial pre-filter
- `set_AttackSignOwner` continuous → does not show native prompt from range
- `playRunMotion` call → broken animation (needs NavMesh velocity context)
- `requestWarpMoveAttack()` no-arg → fires but does nothing
- Direct ShiftH FSM force (`ch0000_ShiftH_*`) → works but no teleport (bypasses execFatalWarp parent states), requires manual slide

## Correct Approach

1. Set `AttackSignOwner` = stunned target
2. Force FSM to `ch0_902_FATAL_KICK` or `ch0_902_FATAL_ROUND_KICK`
3. Hook `execFatalWarp` pre → manually teleport Wesker to attack position if range > threshold
4. Let original `execFatalWarp` run for fine positioning
5. Animation plays natively (warp + strike), no slide, no glide

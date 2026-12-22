# Lore Accurate Wesker — Reference

[Install](../README.md#install-with-fluffy-mod-manager) · [Source](../src/lore_accurate_wesker_v1.0.lua) · [Known bugs](KNOWN_BUGS.md)

## v1.0 Standard and Debug

Both editions hook `FatalRangeUserdata.getRangeXZ`. RE4 handles targeting, input, movement, animation and effects.
[Regular melee confirmed](#native-eligibility-experiment-2026-12-14). [Long dashes can miss](KNOWN_BUGS.md#bug-002--melee-may-miss-after-a-long-dash).

- `FatalKick`, `FatalRoundKick`: 10–100 m. `FatalNotice`: range +3 m. Exit checks: +0.2 m.
- Preserve nonpositive and longer native ranges. Player changes invalidate pending overrides.
- **Standard:** Saves toggle and distance. Resumes for Wesker if enabled. No collision experiments.
- **Debug:** Starts disabled. Temporary settings. Retains [v0.12 experiments](#bug-002-v012-sphere-6-trial).

**2026-12-22:** Both editions playtested. Individual checks below remain unconfirmed.

### Regression checks

1. Standard: start a fresh match as Wesker. Leave UI closed. Check first prompt, travel and damage separately.
2. Set 25 m. Switch characters, then return to Wesker. Check automatic resume.
3. Restart. Verify 25 m persists. Disable, restart again, verify it stays off.
4. Switch to Debug. Test with experiments off. Enable tracing. Compare **Last traced attack** with `[WNE]`.

## v0.13 Standard and Debug

The first two Fluffy editions shipped as **Wesker Infinite Melee**. Both installed `wesker_native_eligibility_test.lua`.
Version 1.0 renamed the script and panels. The range logic and Standard settings file stayed the same.
When upgrading a manual install, remove the old script from `reframework/autorun/` to prevent duplicate hooks.

## Character Behavior (RE4R Mercenaries)

Wesker runs to stunned enemies at very high speed.
Lore-accurate — Wesker's superhuman speed = near-instant movement.

Sources: RE Wiki, Game8 Wesker guide, YouTube gameplay footage.

## Native range experiment (2026-12-13)

The [melee trace](../diagnostics/lore_accurate_wesker_melee_trace.lua) captured native `ShiftH_500_Attack` on clear and
obstructed paths. Over first 40 update intervals horizontal paths were
4.19 m and 7.17 m, max deviation from straight line 0.04 m and 1.56 m.
Approach not single position change.

On `ShiftH_700_Attack`, `chainsaw.Ch6i5z0BehaviorTreeAction_MFSM_FatalWarp`
had `LengthMax=5`, `LengthMaxInScreen=7`, `_DisableNavLengthRate=2`,
`_Speed=100`, both warp flags enabled. Observed `execFatalWarp` signature
is `(via.vec3 Position, via.Quaternion Rotation)`. No valid `AttackSignOwner`
position in any of three traces. Earlier assumptions below (2–3 m limit,
target ownership) not established for vanilla attacks.

The [FatalWarp range test](../diagnostics/lore_accurate_wesker_fatal_warp_range_test.lua) is a standalone, default-off experiment. Use
without forced melee scripts. In Mercenaries as Wesker, enable **100 m**
before stunning enemy. Compare native prompt at same distance, toggle off vs on.
`[WNR]` logs distinguish live actions from templates;
arm **Wesker Melee Trace** to verify two live values during normal melee.
Disable toggle to restore saved values.

**30 m result:** `ShiftH_500_Attack` and `ShiftH_700_Attack` templates
read back 30/30 before approach. Next live `ShiftH_500_Attack`
also 30/30. Prompt and input failed outside normal range.
These fields alone insufficient. Effect on long-range approach untested —
no long-range attack started.

**100 m result (Village):** Both templates, both live actions read back
100/100. Prompt and input not extended. Max horizontal displacement
from first Fatal tick: 9.57 m (`ShiftH_700_Attack`), 8.36 m
(`ShiftH_500_Attack`). Player displacements, not target distances.
Trace found no selector on head or body. `get_IsInAttackSign`
sampled false before both attacks; not reliable prompt indicator.

Type dump shows `FatalRangeUserdata.getRangeXZ(CharacterKindID id,
CharacterFatalRange.Type type, Boolean outCheck)` returning `System.Single`.
`CharacterFatalRange` has `_Notice`, `_Kick`, `_RoundKick` records, each with
own `_Range`. Check actual calls for `FatalNotice`, `FatalKick`,
`FatalRoundKick` before assuming which controls eligibility.
Metadata alone doesn't prove Wesker uses this method.

**Trace v4:** Keep range experiment off for baseline. Arming trace
registers read-only observers on both `getRangeXZ` methods once per script
session. Record only while armed, return original result. On stop
or cancel, `[WMT]` reports up to 64 distinct groups with call counts,
first/last ticks. `id` = raw character kind arg, not necessarily
Wesker. `range` = game's return value, not measured enemy distance.
`phase=before` = before first sampled Fatal node. Empty trace
doesn't show whether game inlined or bypassed these methods.

**v4 baseline (three attacks):** Both `getRangeXZ` methods returned
same values in all three captures. Outer `FatalRangeUserdata` call
had `id=200000`; ID meaning unconfirmed. No dropped groups
or decode errors. All three used `ShiftH_500_Attack`.

| Type | `outCheck=false` | `outCheck=true` |
|---|---:|---:|
| `FatalKick` | 10.0 | 10.2 |
| `FatalNotice` | 13.0 | 13.2 |
| `StealthKill` | 2.0 | 2.2 |

Tip-range attempt: `FatalKick` returned 10.0 ticks 76–205, then
10.2 ticks 206–211. `FatalNotice` returned 13.2 tick 212; Fatal
node began tick 213. Max horizontal player displacement
8.34 m. Query values, not proof of exact prompt threshold.
No `FatalRoundKick` calls observed.

## Native eligibility experiment (2026-12-14)

Run `wesker_native_eligibility_test.lua` alone. After selecting Wesker
in Mercenaries, open **Wesker Native Eligibility Test**, check **Enable
100 m melee**. Script starts off, disables itself if Wesker's body
changes or becomes unavailable. Turning off restores native query results;
writes no game fields.

Hook runs original `FatalRangeUserdata.getRangeXZ`, extends
positive shorter results: `FatalKick` and `FatalRoundKick` to 100 m,
`FatalNotice` to 103 m. `outCheck` adds 0.2 m. Guard = active
player's Wesker body component, not unverified `id=200000`.
`[WNE]` logs first override per type and exit flag. Panel counts
changed queries, not successful attacks.

**In-game result:** Player confirmed extended range for regular melee
with native prompt, animation, VFX. Mayhem Mode range unconfirmed.
First attempt missed; later attacks connected. Log
confirmed `FatalKick` 10/10.2 → 100/100.2, `FatalNotice` 13/13.2 →
103/103.2. No `FatalRoundKick` recorded; actual hit distance not measured.

**First-melee follow-up:** Player reported most first attempts
missed, one or two connected. On miss, Wesker visibly reached
enemy, struck, no apparent damage. First logged `FatalKick` override
was 100 m in each of three activations that recorded overrides.
Log can't link queries to individual hits/misses. See
[BUG-002](KNOWN_BUGS.md#bug-002--melee-may-miss-after-a-long-dash).

**Village recording (`Evidence.webm`, 2026-12-14):** Times = video
timestamps. First visible melee prompt flash = common start
point, not engine event. Matching log shows one hook install
and same first `FatalKick` and `FatalNotice` overrides before and after
toggle.

| Prompt flash | Visible result |
|---|---|
| 31.148 s | Still approaching at 31.548 s. By 31.648 s Wesker beside marked enemy, arm raised. No visible impact or score change. |
| 32.848 s | Close retry, same enemy, no extra shot. Impact at 33.431 s; combo reaches 1. |
| 38.415 s | Two kills during dash. First on bystander; kill count reaches 3 at 38.848 s. |
| 46.248 s | First melee after toggle off/on at 41.2–41.7 s. Impact and fourth kill visible at 46.648 s. |

At 31.631 s (+483 ms) Wesker still in running pose. At 31.648 s
(+500 ms) arm already raised. Two later dashes showed kills
by +433 ms and +400 ms. Player also reports shorter
approaches beyond native range connect. Video doesn't measure distance,
active collision window, or enemy HP.

**Character-switch tests:** Wesker → Krauser → Wesker
completed without crash in two runs: script absent, and
enabled as Wesker. Enabled run: three toggle attempts as
Krauser logged `Off: Wesker unavailable`. Overrides resumed after
switching back to Wesker and re-enabling mod. See
[BUG-001](KNOWN_BUGS.md#bug-001--crash-returning-to-the-mercenaries-menu-after-switching-characters)
for crash investigation.

### BUG-002: temporary +200 ms trial

Same panel: enable **100 m melee**, then **Test +200 ms melee
window**. Second checkbox starts off each session. Compare long
Village opener trial off vs on. Note prompt, travel, hit
reaction, extra hits separately.

Installed game's type metadata exposes `HitController.registerRequestSet`
and `RequestSetCollider.isRegisteredRequestSet`. No writable damage-duration
field found. Trial re-requests same attack collision
only while in regular `ShiftH_500_Attack` or `ShiftH_700_Attack` after
>10.2 m observed horizontal displacement. Excludes
separate `_WarpMoveAttackCollisionID`. Renewals stop 200 ms after
update that began last observed native request interval, or earlier
on leaving move. Request budget, not measured hit window.

**v0.2 result (20:05–20:06 UTC):** Both options active. Player
reported no damage on long dash. `HitController.registerRequestSet`
observer matched zero requests on all four completed traces: 35.7 m and
35.8 m opening dashes, 1.3 m and 0.9 m retries. No renewal ran;
can't tell whether extending window helps.

**v0.3 trial:** Installed executable directly calls underlying
two-ID `via.physics.RequestSetCollider.registerRequestSet`, bypassing
managed wrapper. Observe that overload, native collider as
first arg. `[WNE] Trial end` distinguishes total calls, matching
player requests, warp requests, attack requests, renewal attempts.
Zero renewals = extension not tested. `registered` =
immediate readback after first renewal, not damage confirmation.

**v0.3 result (20:13 UTC, after script reset):** Player reported
first `ShiftH_500_Attack` missed. 36 player requests: 28
warp, 8 attack. First renewal of `0:7` read back `registered=true` at
31.4 m, 458 ms after first sampled attack node. Dash ended at
35.8 m displacement, 12 renewals. Two later attacks (2.0 m,
7.3 m) zero renewals. 7.3 m attack used same `ShiftH_500_Attack`
node, also 8 attack requests. Registration alone didn't fix
miss.

**v0.4 diagnostic:** Both checkboxes on: `[WNE] Trial sample`
records up to seven observations per move before current tick's renewal.
`native` = matching attack request observed, `tail` =
200 ms budget still open, `expired` = elapsed. Short moves
can log `tail` without renewal. Compare player and live `FatalWarp`
target positions, target HP if available, attack enablement, first
transformed collision shape. `?` = unavailable. Shape position alone
doesn't prove contact.

**v0.4 result (20:18–20:19 UTC):** Player reported long hit, then
another miss. Both `ShiftH_500_Attack` traces: first of six
capsules disabled just before first renewal at 459 ms, attack
enabled. Registration read back true at 32.1 m and 31.6 m.
By 533 ms and 532 ms sampled capsule enabled near Wesker in
both. Both reached player coords `(6.6, 0.1, 1.2)` by 606 ms.
Every target sample returned `?`. First dash finished with 12 renewals;
second trace stops at 633 ms sample, no end summary.

**v0.5 diagnostic:** +200 ms budget unchanged. Read Wesker's
`FatalTargetEnemyContext` at dash start and on samples. If selection
clears or changes, find original context in live enemy list.
`Trial end` matches Wesker's `onHitAttackCheck` and `onHitAttack` callbacks
to observed attack userdata. `accepted` counts checks returning true;
`hits` counts matching hit callbacks, bystanders included. `targetHits`
needs exact target body match. `firstTarget` uses preceding
update time. `other` counts callbacks for other attack data. `incomplete`
flags missing hooks, decode errors, overflow. Compare with known
hit before interpreting zero counts. Check HP separately.

**v0.5 result (20:26 UTC):** Both `ShiftH_500_Attack` traces completed.
Each: one hit callback matching selected enemy body, measured
HP drop 12 → 0.

| Displacement | Renewals | Accepted / checks | Hit callbacks | First target callback | First sample at 0 HP |
|---|---:|---:|---:|---:|---:|
| 35.7 m | 12 | 2/2 | 2 | ~525 ms | 539 ms |
| 2.6 m | 0 | 1/1 | 1 | ~329 ms | 347 ms |

At 462 ms, just before first long-dash renewal, target
still 12 HP. First renewal of `0:7` registered at 32.0 m
displacement. Selected enemy hit during renewal interval,
~63 ms after first renewal. Only one of two hit callbacks
matched selected body. Confirms damage during trial, but
doesn't prove renewal caused hit or explain misses.

**v0.5 repeat runs (20:28–20:30 UTC, same game process):** All six
extra selected targets reached 0 HP, matching player's
report. Five moves exceeded 10.2 m, triggered renewals. Times below
relative to first sampled attack node, not input.

| Start UTC | ShiftH | End displacement | Initial HP | First renewal | First sample at 0 HP | Target callbacks |
|---|---|---:|---:|---:|---:|---:|
| 20:28:43 | 500 | — | 12 | 469 ms | 543 ms | — |
| 20:29:09 | 500 | 35.7 m | 12 | 459 ms | 610 ms | 1 |
| 20:29:37 | 500 | 35.7 m | 312 | 464 ms | 543 ms | 1 |
| 20:30:07 | 700 | 35.8 m | 312 | 813 ms | 684 ms | 2 |
| 20:30:47 | 700 | 26.6 m | 712 | 795 ms | 609 ms | 2 |
| 20:30:51 | 500 | — | 12 | none observed | 343 ms | — |

Two missing summaries still had HP samples. First move already
traveled 32.3 m at first renewal. All four long `500` trials
incl. 20:26: HP positive just before renewal,
zero during extension. Both long `700` targets already
zero before renewal. Two callbacks ≠ two damage events.
No matched trial-off control or fresh process restart.

**v0.5 fresh launch (20:34 UTC):** Both options active, five
Village openers. Attempts 1 and 4 (`700`) hit 0 HP before renewal.
Attempts 2 and 3 (`500`) started 312 HP, hit 0 during renewal
by 604 and 535 ms. Both lacked end summaries.

Attempt 5 (`500`, 20:38:22 UTC) missed. 35.8 m dash recorded eight
attack requests, 12 renewals. First renewal registered at 462 ms.
Target HP stayed 312 through 642 ms expiry sample. One check
accepted, one hit callback matched attack data, none matched
selected body. Fifth opener, not first after launch.

At 530–543 ms first capsule's nearer endpoint ~1.5–1.6 m
horizontally from selected enemy's position on six
successful long `500` traces, vs 1.9 m on miss at 540 ms.
Rounded positions at different instants, not distances between
collision surfaces. Five of six shapes and intervening frames absent.

**v0.6 diagnostic:** During long `500` renewal interval only, sample
up to six transformed attack shapes with radii per update (max 20
updates). `Trial expiry` captures callback counts before possible early
restart. `targetChecks` and `targetAccepted` need selected body;
`unknownChecks` counts checks lacking both body identities. Compare
miss vs hit at arrival. Renewal budget still 200 ms.

**v0.6 Village openers (2026-12-14, 20:43–20:45 UTC):** All five
moves logged `Trial end`. Both `700` moves and the first two `500`
moves registered hits on the selected body. The successful `500`
moves each logged one accepted target check and a target hit at
~514 ms (35.7 m) and ~518 ms (35.8 m). The fifth opener (`500`,
35.8 m) registered its first renewal at 31.5 m displacement. After
12 renewals, both expiry and end summaries showed one accepted check
and hit for the attack set, zero target checks, zero unknown checks
and zero target hits. The callback never evaluated the selected body.
Only summaries remain for this comparison.

**Separate v0.6 session (2026-12-17, 00:21 UTC):** The opening `500`
ended at 31.5 m displacement with the same callback counts and 12
renewals. Target HP stayed at 312 through 633 ms. All six attack shapes
were disabled immediately before renewal at 462 ms, then enabled in
all 11 samples from 478 to 619 ms. The nearest sampled shape edge was
~0.7 m horizontally from the target's position, using the logged centers
or capsule segments and radii. Enemy collision shapes and motion between
samples were not recorded. This distance cannot establish overlap.
The 1.4 m retry logged an accepted target check and hit at ~334 ms;
HP fell from 312 to 0 by 350 ms without renewals.

**v0.7 collision reach trial (2026-12-21):**
Keep both options enabled. Compare a long `500` hit and miss on the
same approach. A close retry provides a native hit for comparison. Let
each attack finish. Preserve the session log before restarting RE4.

The first native `500` sample and up to 20 long `500` renewal samples
compare enabled attack shapes with the selected body's enabled damage
shapes. The probe reads transformed spheres and capsules from the default
enemy collider resource. It scans at most six attack shapes, 64 target
request sets and 64 damage shapes. No shape, movement or timing changes.

- `gap` is the minimum 3D distance between shape axes minus both radii,
  in metres. Positive means separation, negative means overlap, and
  `?` means no usable pair. A sphere's axis is its center.
- `pair` identifies the attack shape (one-based) and the enemy's
  request set and shape indices (zero-based). `active` counts usable
  attack and damage shapes. `damageSets` counts recognized damage sets
  over total sets. `partial` flags capped, missing or unsupported data.
- Compare samples before the first HP drop with `targetChecks`,
  `targetAccepted` and `targetHits`. The probe does not reproduce swept
  collisions, layer filtering, or additional collider resources. A
  positive sampled gap cannot rule out contact between updates.

**v0.7 result (01:48–01:49 UTC):** Both targets started at 12 HP.
The first move (`700`, 35.7 m) registered its first target hit around
738 ms and reached 0 HP by 760 ms, before renewal. The second (`500`,
35.6 m) registered its first renewal at 480 ms. Five renewals ran.
Target HP stayed at 12 through 632 ms. No matching target check or hit
was observed. All five samples with enabled attack shapes reported
`active=6:0 damageSets=0/29`. The probe found no recognized damage
metadata on the request sets. There is no measured gap for either move.

**v0.8 diagnostic:** Also inspect the
selected body's `via.physics.Colliders` through its hit controller or
component, and read individual collider metadata when a request set
lacks a specific label. Check generic wrappers for parent damage data.
The two sources share a 64-collider scan limit. The first native sample
now covers `700` as well. Detailed renewal samples remain `500` only.

`Trial collider types` lists observed metadata types once per move.
`C<n>` denotes a zero-based body collider index; `i:j` identifies a
request set and shape. `contact` matches the first selected-body hit's
damage collider to an observed label by address within this move, followed
by the collider's metadata type. `?` means unavailable. A matching label
helps verify coverage even when the target is dead by the next sample.
Use `active` and `gap` to interpret a reading; `damageSets` counts only
set-level labels.

**v0.8 result (2026-12-21, 01:58–01:59 UTC):** Player reported four
attempts with the last one missing. The completed session log contains
two `500` traces. Both recorded eight native attack requests and 12
renewals. Each numeric sample covered six attack shapes and 16 enabled
damage shapes, flagged `partial`. Individual collider labels yielded
usable pairs even though `damageSets` stayed at `0/29`.

| Displacement | Last positive-HP sample near closest approach | Next sample | Selected-body result |
|---|---|---|---|
| 35.7 m | 520 ms: +0.150 m, 12 HP | 535 ms: −0.064 m, 0 HP | One accepted check and hit, `contact=2:8` |
| 35.8 m | 527 ms: +0.110 m, 12 HP | 542 ms: +0.577 m, 12 HP | Zero checks and hits; still 12 HP at 645 ms |

The closest sampled pair on the miss was sphere 5 and enemy shape `2:8`,
the same shape index recorded by the successful hit callback. The hit's
minimum sampled gap involved sphere 6 and `2:0` after HP reached zero.
This supports a reach hypothesis; it does not identify which attack
shape caused damage or exclude filtering between samples.

Offline, increasing sphere 5's radius by 0.15 m at the missed 527 ms
pose changes the estimated gap from +0.110 m to −0.040 m. A 0.10 m
increase leaves +0.010 m. These estimates hold the poses fixed. No
radius change was applied in v0.8.

**v0.9 sphere 5 trial:** Enable **100 m
melee**, **Test +200 ms melee window**, then **Test +15 cm on sphere 5
(500 only)**. The third option starts off. Uncheck it to run the v0.8
comparison with the same renewal timing.

On a `500` renewal beyond 10.2 m of horizontal displacement, the script
checks the observed six-shape `0:7` layout. It changes the fifth local
sphere from 1.00 to 1.15 m before registration. RE4 still updates the
pose. At `EndPhysics` the script reads the transformed radius and restores
the radii it changed, preserving current centers. It also attempts cleanup
on cancellation, reset, errors, or a skipped physics callback. A layout
mismatch or failed cleanup disables the radius option and logs `Reach off`.
If cleanup fails, restart RE4 before further trials.

`Reach ... worldR=1.150 restored=1.000` means the enlarged world sphere
was visible at cleanup. `worldR=1.000` leaves propagation unconfirmed.
The existing `Trial sample` gap is taken **before** the current renewal.
Compare long Village openers using `targetChecks`, `targetHits` and HP.
Watch for bystander hits and repeated damage. Check a short retry and
`700` for absence of radius writes. Preserve the log before restarting.

**v0.9 result (2026-12-21, first 13 completed moves through 02:21:34 UTC):**
Twelve selected targets registered one hit callback each and reached 0 HP.
Eight of nine `500` moves with renewals connected, including two of three
35.7–35.8 m openers. All 100 renewals logged `worldR=1.150 restored=1.000`.
The four shorter moves (including both `700` moves) had no renewals or
radius writes. No duplicate selected-body hits appeared. Other bodies
registered hits; the log cannot attribute those to the radius change.

The reported miss was move 12 (`500`, 35.7 m, 11 renewals). The target
stayed at 312 HP through 630 ms with zero target checks. One hit matched
the attack data on another body. The closest sampled pair was sphere 6
and damage shape `2:0` at 539 ms, separated by 0.007 m. By 556 ms the
minimum gap was 0.588 m. The 0.9 m `700` retry registered a target hit
around 589 ms and reached 0 HP by 605 ms.

Coverage was partial. Samples used restored radii before renewal, so
the log cannot establish whether enlarged sphere 5 overlapped the target
during physics. Both successful openers registered `contact=2:8`, even
though sphere 6 and `2:0` were closest in the second opener at 531 ms.

### BUG-002: v0.10 paired sphere trial

Select Wesker in Mercenaries. In **Wesker Native Eligibility Test**,
confirm **v0.10** and enable these options in order:

1. **Enable 100 m melee**
2. **Test +200 ms melee window**
3. **Test sphere 5 +15 cm / sphere 6 +5 cm (500 only)**

The third option starts off and replaces the v0.9 sphere 5 checkbox.
It sets the two 1.00 m radii to 1.15 m and 1.05 m only when renewing
the six-shape `0:7` attack on `ShiftH_500_Attack` after more than 10.2 m
horizontal displacement. Native requests, short approaches and `700`
keep their original radii. Unchecking the third option keeps the
200 ms renewal trial active. No additional library is required.

`Trial sample` still measures before renewal. At `EndPhysics`, the first
20 renewals per move share one selected-body scan per renewal between
the two spheres. Each `Reach` line identifies the renewal time and sphere:

- `worldR` is the transformed radius before cleanup. Expect `1.150` for
  sphere 5 and `1.050` for sphere 6, with `restored=1.000` for both.
- `gap` is the nearest signed surface distance in metres for that sphere
  before either radius is restored. Negative means sampled overlap.
  `enemy` identifies the nearest damage shape. `damage` counts usable
  damage shapes; `partial` flags incomplete coverage. `gap=?` means no
  usable measurement. A sample alone cannot prove a registered hit.
- A failed edit triggers cleanup of both spheres. If the log reports
  `Reach off: cleanup failed`, restart RE4 before testing again.

Repeat the Village opener five times. Let each animation finish and
note misses, nearby enemies hit and repeated damage. Include a short
retry after a miss. Preserve the log before relaunching. Compare the
paired gaps with HP, `targetChecks`, `targetAccepted` and `targetHits`.
The v0.9 miss's 7 mm separation would become 43 mm of overlap at the
same pose with sphere 6 enlarged. This is an offline estimate.

**v0.10 result (2026-12-21, 02:34:31 UTC):** The first Village opener
(`500`, 35.8 m) missed. The point-blank follow-up is excluded. All 11
renewals showed both enlarged radii and restoration to 1.00 m. The
selected enemy stayed at 12 HP through 631 ms with zero target checks
or hits. Two hit callbacks matched the attack data but neither matched
the selected body.

| Sampling phase | Sphere | Closest gap | Enemy shape | Renewal time |
|---|---:|---:|---|---:|
| Before registration, original radius | 4 | +0.069 m | `2:0` | 539 ms |
| EndPhysics, enlarged radius | 5 | +0.363 m | `2:0` | 616 ms |
| EndPhysics, enlarged radius | 6 | +0.622 m | `2:8` | 523 ms |

Both enlarged spheres remained separated in every sample. Each scan
covered 16 damage shapes and reported partial coverage. Sphere 4 was
closest in the pre-renewal samples; its gap at `EndPhysics` was not
measured. The closest sampled sphere has varied across misses: 5 in
v0.8, 6 in v0.9 and 4 in v0.10.

### BUG-002: v0.11 three-sphere trial

Select Wesker in Mercenaries. In **Wesker
Native Eligibility Test**, confirm **v0.11** and enable these in order:

1. **Enable 100 m melee**
2. **Test +200 ms melee window**
3. **Test +15 cm on spheres 4, 5, 6 (500 only)**

The third option starts off. It raises all three radii from 1.00 to
1.15 m during `ShiftH_500_Attack` renewals of `0:7` after more than
10.2 m horizontal displacement. The first three shapes, native requests,
short approaches, `700` and the renewal deadline are unchanged. Turn off
the third option for a comparison with the +200 ms window alone.

At `EndPhysics`, the first 20 renewals each use one selected-body scan
to measure all three gaps before cleanup. Check each sphere's `Reach`
line for `worldR=1.150 restored=1.000`. Compare `gap` and `enemy` with
target HP, `targetChecks` and `targetHits`. A negative gap means sampled
overlap. `partial` indicates incomplete coverage; `gap=?` is unknown.
If cleanup fails, restart RE4 before testing again.

Repeat the Village opener five times. Let each animation finish. Record
misses, bystander hits and repeated damage. Exclude point-blank retries
from the opener count. Preserve the session log before restarting.

**v0.11 result (2026-12-21, 02:44:36 UTC):** One `500` opener missed
after 35.7 m of displacement. The target stayed at 312 HP through
626 ms. No checks or hits matched the attack data. All 10 renewals
reported `worldR=1.150 restored=1.000` for each of the three spheres.
Each scan covered 16 enabled damage shapes and flagged partial coverage.

| Sphere | Minimum gap before cleanup | Enemy shape | Renewal time |
|---|---:|---|---:|
| 4 | +0.355 m | `2:0` | 519 ms |
| 5 | +0.377 m | `2:0` | 607 ms |
| 6 | +0.119 m | `2:8` | 519 ms |

Sphere 6's gap widened to 0.828 m on the next renewal (536 ms).
None of the 30 readings showed overlap. Contact between samples or
with unmeasured shapes remains possible. At the closest recorded pose,
a 1.30 m radius on sphere 6 would give 0.031 m of overlap. This is
a fixed-pose estimate.

### BUG-002: v0.12 sphere 6 trial

Select Wesker in Mercenaries and confirm
**v0.12** under **Wesker Native Eligibility Test**. Enable in order:

1. **Enable 100 m melee**
2. **Test +200 ms melee window**
3. **Test spheres 4/5 +15 cm, 6 +30 cm (500 only)**

Compared with v0.11, only sphere 6 grows another 15 cm. The third option
starts off and applies only during `0:7` renewals on `ShiftH_500_Attack`
after more than 10.2 m of horizontal displacement. Check `Reach` lines
for `worldR=1.150` on spheres 4 and 5, `worldR=1.300` on sphere 6 and
`restored=1.000` on all three. Restart RE4 if cleanup fails.

Repeat the Village opener five times. Let each animation finish and
exclude point-blank retries. Note misses, bystander hits and duplicate
damage. Preserve the log before restarting. Compare the three gaps
before cleanup with `targetChecks`, `targetHits` and target HP.

**v0.12 result (2026-12-21, 02:48:28 UTC):** After the v0.12 activation
in the same session as v0.11, one `500` opener missed at 35.7 m. All
nine renewals showed radii of 1.15, 1.15 and 1.30 m and restoration
to 1.00 m. The closest gaps before cleanup were +0.384, +0.376 and
+0.572 m for spheres 4, 5 and 6 respectively. Coverage was partial.
Two hit callbacks matched the attack data. Neither matched the selected
body, which had zero checks and remained at 312 HP through 639 ms.
BUG-002 remains open. Further collision experiments are paused.

## Native Melee System

### Attack types on stunned enemies
- `FATAL_KICK` — thrust punch (head stun)
- `FATAL_ROUND_KICK` — chikyo chagi / spinning side kick (leg stun)
- Wesker has 6 melee moves (2 per stun type: head, leg, parry)

### Native FSM path (confirmed via in-game dump)
```
Fatal.FatalAttack.ch0_902_FATAL_KICK.ch0000_ShiftH_500_Attack
Fatal.FatalAttack.ch0_902_FATAL_ROUND_KICK.[ShiftH node]
```
- `ch0_902_FATAL_KICK` = whole attack animation (approach warp + strike, one clip)
- `ch0000_ShiftH_*` = actual hit sub-state in animation
- FSM reports same node name during BOTH approach and strike

### execFatalWarp (earlier forced-animation experiment)
- Method on `chainsaw.Ch6i5z0BodyUpdater`
- Forcing animation at extended range sometimes played in place.
- Eligibility experiment works without intercepting this method.

## Key Types

| Type | Purpose |
|---|---|
| `chainsaw.Ch6i5z0BodyUpdater` | Wesker body updater, has `execFatalWarp`, `requestWarpMoveAttack`, `playRunMotion` |
| `chainsaw.PlayerBaseContext` | Player context, has `set_AttackSignOwner`, `get_IsInAttackSign` |
| `chainsaw.CharacterManager` | Singleton, `getPlayerContextRef()`, `get_EnemyManager()` |
| `chainsaw.EnemyHeadUpdater` | Enemy component, has `isEnableFatal(chainsaw.CharacterContext)` |

## What Does NOT Work (tested)

- `isEnableFatal` override alone → no prompt, game has spatial pre-filter
- `set_AttackSignOwner` continuous → no native prompt from range
- `playRunMotion` call → broken animation (needs NavMesh velocity context)
- `requestWarpMoveAttack()` no-arg → fires, does nothing
- Direct ShiftH FSM force (`ch0000_ShiftH_*`) → works but no teleport (bypasses execFatalWarp parent states), needs manual slide

## Historical workaround (superseded)

1. Set `AttackSignOwner` = stunned target
2. Force FSM to `ch0_902_FATAL_KICK` or `ch0_902_FATAL_ROUND_KICK`
3. Hook `execFatalWarp` pre → manually teleport Wesker to attack position if range > threshold
4. Let original `execFatalWarp` run for fine positioning
5. Animation plays natively (warp + strike), no slide, no glide

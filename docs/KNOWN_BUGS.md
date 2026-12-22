# Known bugs — Lore Accurate Wesker

First reported 2026-12-14 with `wesker_native_eligibility_test.lua` v0.1.

- [Long dash misses](#bug-002--melee-may-miss-after-a-long-dash): lower **Max melee distance** to limit long approaches. No confirmed fix.
- [Character switch crash](#bug-001--crash-returning-to-the-mercenaries-menu-after-switching-characters): one report. Save log and dump before restarting.
- [Mayhem Mode](#mayhem-mode--range-extension-unconfirmed): extended range unverified.

## BUG-001 · Crash returning to the Mercenaries menu after switching characters

**Open.** One crash returning to the Mercenaries menu after switching from Wesker to Krauser and trying the toggle. Cause unknown.

- **Dump:** `reframework_crash.dmp` (2026-12-14 00:24:51 UTC) null read (`0xC0000005`) at `re4.exe+0x39DF033`. Reconstructed stack: managed-object release during `UpdateScene`. No range hook or Lua callback on faulting stack. Earliest full log starts 00:25:51 UTC, after crash.
- **Compatibility constraint:** Keep REFramework `5bae470` (March 2025) fixed during testing. Player uses it because Dodge Roll, Sprint, other mods broke on newer builds. [Later upstream fix](https://github.com/praydog/REFramework/pull/1912) addresses similar crashes, not linked to this report.
- **Script absent (19:17–19:22 UTC):** Wesker → Krauser → Wesker, back to Mercenaries menu, no crash. Log: no eligibility script load, no `[WNE]` entries, normal shutdown. Original dump unchanged.
- **Script enabled (19:25–19:34 UTC):** Repeated switch, toggle try as Krauser. Log: one `getRangeXZ` hook install. Three tries 19:30:33–35 logged `Off: Wesker unavailable`, no activation between. Back to Wesker, mod reactivated, overrode 494 queries. Normal REFramework shutdown. No new dump.
- **Assessment:** Neither run reproduced crash. Toggle tries alone didn't trigger it. Intermittent interaction still possible. If recurs, save `re2_framework_log.txt` + `reframework_crash.dmp` before relaunch. Note character + menu transition, compare fault address to original dump.

## BUG-002 · Melee may miss after a long dash

**Investigation paused after v0.12.** Wesker can reach a stunned enemy and finish the strike without dealing damage.
Shorter approaches can connect. [Report prompt, travel and damage separately](../README.md#report-a-bug).

- **Log (19:25 UTC launch):** One hook install, four activations. Three recorded overrides; first `FatalKick` override in each 10 m → 100 m. Other recorded zero. Range queries, not attack attempts or hit results.
- **Evidence gap:** Neither eligibility log nor earlier movement trace records collision event or enemy health change. Visual overlap can't prove game registered contact.
- **Village recording:** Opener missed; same enemy stayed marked, close retry killed it. First dash after re-enable in same match killed target. See [video timestamps](REFERENCE.md#native-eligibility-experiment-2026-12-14). Re-enable alone didn't reproduce miss.
- **Leading hypothesis:** Travel may outlast strike damage window. On miss, Wesker still running 483 ms after prompt flash. Both hits by 433 ms. Video timings, not measured damage cutoff.
- **v0.2 result:** Long melee still missed, both options on. Observer matched zero requests on both long dashes + both close retries. +200 ms extension never ran.
- **v0.3 result:** 35.8 m opener missed despite 12 renewal attempts. First renewal read `registered=true` at 31.4 m. Confirms registration, not collider following player or dealing damage.
- **v0.4 result:** Long hit + later miss both showed first attack capsule enabled near Wesker by 533 ms. Warp action gave no target readings. Renewing request alone unreliable.
- **v0.5 result:** 35.7 m opener hit selected enemy ~525 ms, during renewals. 2.6 m attack hit ~329 ms, no renewals. Both targets 12 HP → 0. See [callback comparison](REFERENCE.md#bug-002-temporary-200-ms-trial).
- **v0.5 repeats:** Six more targets 0 HP, five long approaches. Both batches: all four long `500` targets died during renewals. Both long `700` targets died before renewals.
- **v0.5 after restart:** Four of five openers connected. Fifth (`500`, 35.8 m) left target 312 HP despite 12 renewals. One hit callback matched attack data, not selected body. All v0.5 long trials: `500` 6/7, `700` 4/4.
- **v0.6:** Four of five openers registered target hits. 35.8 m `500` miss: zero selected-body checks through animation end, despite 12 renewals. Separate 31.5 m miss: all six attack shapes enabled during renewal, target HP unchanged. See [v0.6 observations](REFERENCE.md#bug-002-temporary-200-ms-trial).
- **v0.7:** `700` opener killed before renewal. `500` miss left target 12 HP despite five renewals. Probe recognized no damage sets among 29 on target, so gap unavailable.
- **v0.8:** Four reported attempts, two `500` traces logged. Hit confirmed `contact=2:8`. Miss: sphere 5 within 0.110 m of `2:8` at 527 ms. Gap widened by 542 ms despite renewals. Partial coverage. See [reach comparison](REFERENCE.md#bug-002-temporary-200-ms-trial).
- **v0.9:** All 100 sphere 5 radius changes + restorations read back correctly. Two of three 35.7–35.8 m openers hit. Miss left 312 HP, zero target checks. Sphere 6 within 7 mm of `2:0` before renewal. See [v0.9 results](REFERENCE.md#bug-002-temporary-200-ms-trial).
- **[v0.10](REFERENCE.md#bug-002-v010-paired-sphere-trial):** 35.8 m `500` opener missed, 11 verified paired renewals. Enlarged spheres 5 + 6 separated in all samples. Sphere 4 within 6.9 cm before renewal. Gap during physics unknown. Point-blank follow-up excluded.
- **[v0.11](REFERENCE.md#bug-002-v011-three-sphere-trial):** One 35.7 m `500` opener missed. All three radii reached 1.15 m, reset across 10 renewals. Sphere 6 closest, +0.119 m from `2:8`. No sampled overlap or target check; HP stayed 312. Partial coverage.
- **[v0.12](REFERENCE.md#bug-002-v012-sphere-6-trial):** 35.7 m `500` opener missed despite nine verified renewals. Spheres 4/5 reached 1.15 m, sphere 6 1.30 m. No sampled overlap or selected-target checks; HP stayed 312. Cause unresolved.

## Mayhem Mode · Range extension unconfirmed

Initial report withdrawn. Regular melee confirmed. [Planned Mayhem test](../ROADMAP.md#mayhem-mode): compare attacks at the same distance with the mod off and on.

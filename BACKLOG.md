# Backlog

Work to pick from. One line per item: `- [ ] P3 **Title:** what and why (source)`; P0-P5 as in the global priority levels, untagged = P3.

## Inbox

## Next

- [ ] P1 **Screenshot sitting, Thursday 2026-12-31 10:30 AM:** `cooldowns.png` (AH cooldown notice) and `settings.png` (What to do), about 5 minutes. Steps and ticks: https://claude.ai/artifact/SSzotkPYQFk1qR2vXM89LZ. Needs a dev build (screenshot mode isn't in the CurseForge zip). `market.png` waits for the faction decision on PR #29.
- [ ] P3 **Tour shows only made-up data:** tooltips and notices in `/opp demo` use the tour's made-up items, never real ones (PR #23, built, not yet played; needs a rebase on main).
- [ ] P4 **Author line:** show ViperXpyro as the addon's author (PR #19).
- [ ] P4 **Settings during a fight:** `/opp` does nothing in combat and leaves an ADDON_ACTION_BLOCKED entry, which counts against a Beta. In `ns.OpenSettings` (Settings.lua), if `InCombatLockdown()`: one chat line, wait for PLAYER_REGEN_ENABLED (`ns.RegisterEvents`), then open; the tour's settings step uses it too. As in Goal Getter's and Draft Pick's Settings.lua. Verify: `/opp` while fighting a mob gives one chat line, no BugSack entry, and the page opens when the fight ends. Ride along with the next code change, no release of its own (Perf Tuning row 46).

## Later

## Done

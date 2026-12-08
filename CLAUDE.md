# Opportunist

WoW **Forever** addon (interface 16001, modern `C_TradeSkillUI` API). It watches chat for players asking for something
this character can do right now (a craft, a profession cooldown, a mage portal or water, a lockpick), checks the
conditions (in a city, not grouped except with a customer, close by, cooldown ready), compares the offered tip with
the market rate it has observed, and reacts: a popup with Send, or a guarded automatic whisper.

Pipeline: `.devroutine/pipeline.json`, run with the dev-routine skill. Follow the wow-mod-dev skill for everything else.

## Layout

- `Opportunist/Core/*.lua`: pure logic with no WoW API (parsing, catalog, market, rules), tested by
  `Opportunist/Tests/Core/*_spec.lua`.
- `Opportunist/*.lua`: the WoW side (events, recipes, conditions, popup, sending, settings).
- `node tools/run.js` runs the bracket check, the specs and the smoke scenarios (`tools/smoke.lua` against
  `tools/wowstub.lua`); it must say GREEN. Setup once: `(cd tools && npm install)`.

## Rules

- **Services only:** follow skills for hire (crafting, cooldowns, portals, enchants, lockpicking), never goods changing
  hands. "Crafting mooncloth robe" counts; "WTS mooncloth robe" is a stretch; "WTS [Arcanist's Belt]" never counts.
  `Match.Service` decides; the market records only "service".

- **Botting line:** automatic whispers only through `Send.lua`'s guards (master switch off by default, not AFK, input
  within the presence window, solo, nearby, rate limits, once per customer). Never cast, trade or target for the user:
  casts go through a button the user presses, one press per action.
- Register events through `ns.RegisterEvents`; check chat strings with `ns.IsSecret` before using them.
- Never store or log other players' names beyond what a feature needs (recent customers, muted players), and never in
  the journal.

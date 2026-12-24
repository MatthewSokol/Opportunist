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
- **One market per ruleset:** read and write through `ns.MarketStore()` (`db.markets[ruleset]`), never a saved table directly.
  The ruleset comes from `C_GameRules`: Forever returns blank realm names.
- Register events through `ns.RegisterEvents`; check chat strings with `ns.IsSecret` before using them.
- Never store or log other players' names beyond what a feature needs (recent customers, muted players), and never in
  the journal.

## Demo

`/opp demo` (`Demo.lua`) tours the features in README order. `ns.DB()`/`ns.CharDB()` hand out in-memory copies while
`ns.demo` is set (default settings, a made-up market and a made-up mage alchemist); `ns.DemoBlocks` guards every
whisper (`ns.Whisper`, card Edit), addon message (`Share.lua` Send) and Waterboy order. Real chat, auto-send, sharing
and the AH reminder pause. `/opp demo shots [step]` (dev-only `DemoShots.lua`) hides the DEMO marks and the panel, at that step; `/opp demo shots off` ends it.

| Step | Shows | Screenshot |
| --- | --- | --- |
| `cards` | An at-market arcanite ask: a card with Send, Edit, Mute | The card |
| `counter` | A 2g ask, 66% under market: Counter appears | Two stacked cards |
| `auto` | An over-market ask with auto-send on: "not sent: the tour never sends" | - |
| `market` | The market window on a month of made-up arcanite, mooncloth, water and enchanting tips | Market window with graph |
| `tips` | `/opp tip` and `/opp tip arcanite suggest` in chat | - |
| `deals` | A water ask, then the "said yes" notice | Notice |
| `cooldowns` | The AH notices and `/opp cd`, on made-up AH prices | - |
| `settings` | The settings page (defaults), and how to start for real | Settings |
| `whatsnew` (not a tour step) | The What's new popup | What's new |

Demo tooltips are built with `ns.DemoTooltip` (SetText, AddLine), never SetItemByID, SetSpellByID, SetHyperlink or
SetBagItem; the `demo` smoke scenario fails if one is called. The tour never reads bags (`ns.WaterStacks` is 0).

Welcome and What's new: `Core/WhatsNew.lua` holds the highlights (add a version's lines at its candidate, from CHANGELOG;
checked by `whatsnew_spec.lua`), `WhatsNewPopup.lua` shows them. `OpportunistDB.lastSeenVersion` is written on close.

# Release testing checklist
- 2.3.7.5 [beta] [P1] On your level 25 mage: `/opp test wtb 2 stacks of mage water and food please, (55)` and `/opp test wtb MAGE WATER` make no card; `/opp why` says "level 55 water" and "theirs isn't known" for the second. A level 22 in view asking "LF mage water" still gets a card.

The standing checklist for the next release. Every row starts with an outline id so you can point at it, and a tier
tag: **[beta]** rows must pass before a CurseForge Beta, **[release]** rows before promoting it to Release,
**[backlog]** never blocks. Every in-game action is your own click or key press.

**Build under test:** `<commit>` (`<git describe>`).

## 1 Automated

- 1.1 [backlog] [P3] `node tools/run.js` says GREEN (bracket check, 44+ specs, 7 smoke scenarios). *auto executed, auto validated*
- 1.2 [backlog] [P3] Installed copy matches the repo (`install.js --verify`). *auto executed, auto validated*

## 2 In game

### 2.1 Smoke

- [x] 2.1.1 [beta] Full game restart (new addon): no Lua errors at login; `/opp help` lists the commands.
- 2.1.2 [backlog] [P3] `/opp` opens Esc > Options > AddOns > Opportunist; every section shows, every dropdown opens and saves.
- 2.1.3 [backlog] [P3] `/opp log` shows your level unchanged; set it to basic or verbose if it says off.

### 2.2 First version (unit 0.1.0: PRs parse, market, conditions, react, waterboy, settings, docs)

- 2.2.1 [backlog] [P3] Open each profession window once; `/opp recipes` lists them, with cooldowns (Arcanite, Mooncloth...). *journal: recipes-read*
  - [x] 2.2.1.fix [backlog] Found in play: recipes were saved without their profession (Forever's GetTradeSkillLine returns the name first) and every rescan was journaled. Fixed in PR #8. *auto executed*
  - 2.2.1.retest [backlog] [P1] Open your profession windows again: `/opp recipes` now names the professions ("alchemy 15"), not "?". *journal: recipes-read*
- [x] 2.2.2 [beta] `/opp test LF arcanite 5g tip` on a character with the cooldown ready: a card shows the request, "no market yet" or the market comparison, Send/Edit/Mute; Send prints "(test, not sent)".
- 2.2.3 [backlog] [P3] Card buttons: drag to move (stays after `/reload`), X dismisses, Edit opens `/w Testplayer ...` in the chat box, Mute hides that player.
- 2.2.4 [backlog] [P2] In Orgrimmar or another city for 15 minutes: real Trade requests for things you can do show as cards and chat highlights; ads ("LFW", "WTS") never do. *journal: opportunity*
- 2.2.5 [backlog] [P2] Send on a real card whispers the customer the offer text. *journal: sent*
- 2.2.6 [backlog] [P3] `/opp market` lists tips seen, with suggested minimums; `/opp tip arcanite suggest` sets one.
- 2.2.7 [backlog] [P3] Only cooldowns on: a craft request gives nothing, a cooldown request still gives a card.
- 2.2.8 [backlog] [P3] Join a group with a friend: requests stop. A customer grouping with you after a whisper doesn't stop them.
- 2.2.9 [backlog] [P3] Leave the city: requests stop (with "Only in a city" on).
- 2.2.10 [backlog] [P3] A cooldown on cooldown: no card; `/opp why` says "on cooldown (Xh left)".
- 2.2.11 [backlog] [P3] Below-market offer: the card says "N% below market (Xg)" and shows Counter; Counter whispers the going rate.
- 2.2.12 [backlog] [P3] Auto-send on, Over market = Send by itself, Only when this close = Nearby: a nearby over-market ask is whispered by itself, the card says "Sent automatically." *journal: auto-sent*
- 2.2.13 [backlog] [P3] Auto-send guards: AFK, or 3 minutes without touching mouse or keyboard: the card says why it didn't send.
- 2.2.14 [backlog] [P3] Mage: "LF water" ask, Send, customer says yes: a notice on screen, and Waterboy's goal grows when it supports `WaterboyReimaginedAPI`. *journal: deal-agreed*
- 2.2.15 [backlog] [P4] Mage with Rune of Portals: "port to UC" ask gives a card; yes gives "invite them, then cast Portal to Undercity".
- 2.2.16 [backlog] [P4] Rogue with Thieves' Tools: "LF lockpick" ask gives a card.
- 2.2.17 [backlog] [P4] Key bindings (Esc > Key Bindings > AddOns > Opportunist): Send newest and Dismiss newest work.

### 2.3 Market trends and sharing (next unit: PRs trends, sharing)

- [x] 2.3.1 [beta] `/reload` with your existing market: no Lua errors; `/opp market` opens the market window (nothing printed in chat) listing what you had. Esc closes it; it drags. *journal: login*
- 2.3.2 [backlog] [P3] In the window: pick a service; its icon shows (hover: tooltip, shift-click: link in chat), with market price, buyers (WTB), sellers (WTS), range and a suggested minimum. The 24h, 7d, 30d and 1y buttons change the graph (gold bars, green and red ticks).
- 2.3.2.1 [backlog] [P3] "Buyer's mats" and "Seller's mats" switch the numbers; the line under the stats shows the other one. Search and "Sort: biggest moves" work; `/opp market trend` opens it sorted by moves.
- 2.3.2.2 [backlog] [P3] After an evening in a city: a cooldown with both WTB and WTS seen shows a market price between the two, and WTS bars like "WTS arcanite 55g" land under Seller brings mats.
- 2.3.2.4 [backlog] [P3] The market window lists recipes, spells and professions by their game names with icons ("Transmute: Arcanite", "Portal: Undercity", "Conjure Water"); the header says what a recipe makes.
- 2.3.2.6 [backlog] [P3] The graph draws lines (gold market price, green WTB, red WTS) with a dot per period that has data; the mats buttons read "Buyer's mats" and "Seller's mats" with a tooltip.
- 2.3.2.7 [backlog] [P3] Tick "Only what this character can do": only your cooldowns, recipes, class spells and professions stay; it's still ticked after `/reload`; on another character the list changes to theirs.
- 2.3.2.8 [backlog] [P3] The market list is grouped under profession headers (then Mage or Rogue); a general ask reads "Blacksmithing (general)" with "N asks" instead of a price, and its detail calls the tip a rough guide.
- 2.3.2.9 [backlog] [P3] The market window's period and mats are radio buttons; the one in use is filled in. `/opp test WTB arcanite xmute 5g` then `/opp market`: it lands under Mats from: Buyer.
- 2.3.3.1 [backlog] [P3] With Auctionator (or TSM) and AH data: open your profession window once, then `/opp cd` lists each cooldown with ready or hours left, and its AH profit against the trade tip (or why not: no prices, can't pay). *journal: recipes-read*
- 2.3.3.2 [backlog] [P3] In a city with a cooldown ready, the money for its mats and an AH profit that beats the trade tip by your threshold: a screen notice says what to buy, what to post and at what price; it doesn't repeat for 4 hours. *journal: cd-profit*
- 2.3.3.3 [backlog] [P4] Settings > Cooldowns for the AH: unticking stops the notice; a higher threshold (like 100g) stops it too.
- 2.3.6.1 [backlog] [P3] Settings > How far out of your way: "Furthest away" reads "This city (anyone known to be here, Trade included)". On a character whose setting was "Any city", it moves to this city once after the update.
- 2.3.6.2 [backlog] [P3] In a city with Trade busy: a Trade ask from someone who also spoke in this city's General (or is standing in view, or is a friend or guildie here) gets a card; one from someone nobody has placed doesn't, and `/opp why` says "too far: trade".
- 2.3.2.10 [backlog] [P3] The market graph's x axis has five labels: hours for 24h, days for 7d and 30d, months for 1y, "now" at the right; the color key sits below them.
- 2.3.2.11 [backlog] [P3] `/opp market`: "Total data points: N (last 7d)" shows under the list, and the detail says how many data points the selected thing has. Hover a dot on the graph: the tooltip gives that period's time span, the market price "from N data points", and the bid and ask with their counts; an empty period says "No data points".
- 2.3.2.12 [backlog] [P3] Prices in the market window, the cards and the {market} whisper text are rounded to 3 figures: an arcanite transmute reads like "16g 50s", never down to the copper.
- [x] 2.3.7.1 [beta] On a mage below 60: `/opp test WTB lvl 55 water` makes no card, and `/opp why` says "they want level 55 water; you make up to level N". `/opp test LF water` (no level) and an ask for the best water you know still make cards.
- [x] 2.3.7.4 [beta] `/opp test anyone need mage water` makes no card (an offer); `/opp test need mage water pls` does. On an enchanter: `/opp test LF enchant boots greater stamina` gives no card for a plain or chest Stamina enchant you know.
- 2.3.7.2 [backlog] [P2] On a mage below 50, in a city: a high-level player in view says "LF mage water" (no level): no card, and with logging on verbose the skip says "they're level N, so level M water". A low-level player asking the same gets a card.
- 2.3.7.3 [backlog] [P2] On your level 25 mage: `/opp test LF water 55`, `/opp test WTB 55+ water` and `/opp test need water for 55` make no card; `/opp why` says "they want level 55 water; you make up to level 15". `/opp test LF mage water` still makes one.
- 2.3.2.5 [backlog] [P3] After an evening in Trade: no plain item sales ("WTS [some gear] 50g") show in the market window; crafting asks do.
- 2.3.2.3 [backlog] [P3] A card for "LF arcanite bar 50g, no mats" says "offers 50g with your mats" and compares it with the seller's-mats market, not the tip.
- 2.3.3 [backlog] [P3] `/opp share` says "send to Friends and guild, accept from Friends and guild"; the settings page has a Market sharing section with both dropdowns, and a change there shows in `/opp share`.
- 2.3.4 [backlog] [P4] Log another character on the same ruleset: `/opp market` shows the first character's observations.
- 2.3.5 [backlog] [P4] Two players with this build in one guild (or friends): one sees an ask in Trade; within a minute the other's `/opp share` count of observations from other players goes up. No chat lines appear for either. *journal: none, check with /opp share*
- 2.3.6 [backlog] [P4] `/opp share everyone everyone`: no "OpportunistMarket" channel appears in your chat windows; `/opp share off off` stops it.

### 2.5 Demo tour and popups (unit 0.2.0: PRs demo tour, What's new)

- 2.5.20.1 [backlog] [P2] `/opp demo`, then Next through all 8 steps: each step's panel sits beside its card, market window or settings (top center for tips and cooldowns), says DEMO, and the same lines show in chat; End tour closes it. Dragging the panel keeps it where you put it.
- 2.5.20.2 [backlog] [P3] During the tour, Send, Counter, Edit, `/opp send` and the Send key binding whisper nobody: chat says "Not in the tour" with the text it would send. After End tour, `/opp market`, `/opp` settings and `/opp log` show your own data and level, unchanged.
- 2.5.21.1 [backlog] [P3] After the full game restart with this build: a "What's new in Opportunist" popup shows once (icon, version, highlights, Take the tour, Close); Take the tour starts step 1 of 8. After `/reload` it doesn't come back; `/opp whatsnew` shows it again.
- 2.6.1 [beta] [P1] With LagLens installed: `/reload`, then `/laglens api` lists Opportunist with enabled, cards, share_queued and share_outbox. After a minute in a city with Trade, `/laglens snap test` then `/laglens`: the seconds before show Opportunist's `chat` counts, and no names or chat text anywhere.
- 2.6.2 [beta] [P1] `/opp demo market`, then hover the icon beside the service's name: a short tooltip ends "Tour: made-up market data" with no lines from other addons. `/opp demo whatsnew` shows the What's new popup. `/opp demo off`.
- 2.7.1 [beta] [P1] On a PvE character, `/reload`, then `/opp market`: the title says "(PvE)" and chat said once that the older data is set aside. `/opp test LF arcanite transmute 5g tip` adds to it. Then a PvP character's `/opp market` says "(PvP)" and doesn't show it.
- 2.7.2 [release] [P2] `/opp claim market` on one ruleset brings the older data into that market only; a second `/opp claim market` says nothing is set aside.

### 2.4 Gate

- 2.4.1 [backlog] [P3] After the game exits: no Lua errors from Opportunist this session; journal entries for this build. *auto executed, auto validated*

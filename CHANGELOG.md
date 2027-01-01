# Changelog

All notable changes to Opportunist. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [SemVer](https://semver.org/).

## [Unreleased]

### Added

- **A market per ruleset:** PvE, PvP and each other ruleset keep their own tips and prices, since their players and prices differ. The market window's title says which one you're looking at. Shared data is marked with its ruleset, and another ruleset's is refused. Data saved before this version mixed all your characters, so it's set aside: `/opp claim market` adds it to the ruleset you're on, and `/opp forget market` now clears only that ruleset.
- **LagLens reports:** with LagLens installed, Opportunist tells it how much chat it read, how many asks matched, market observations, recipe scans and shared market messages, and its state (cards on screen, sharing queue), so a hitch can be traced. No names or chat text go to LagLens. Without LagLens nothing changes.

### Fixed

- **The tour shows only made-up data:** hovering the market window's icon during `/opp demo` shows a plain tooltip (other addons no longer add your own counts or prices to it), and the water step no longer reads your bags. `/opp demo whatsnew` shows the What's new popup.
- **Water you can't make:** a water ask that says no level, from someone whose level the game doesn't show, is now read as the top water (level 55), so a low-level mage no longer gets cards for it. A level written last ("water and food please, (55)") counts too.

## [1.0.0] - 2026-12-21

The first full release: the same addon as the 0.3.0 Beta, now on CurseForge's Release channel.

### Known issues

These haven't been checked in play yet; report anything you see in the comments.

- Real Trade requests in a city during a long session (cards and chat highlights, ads ignored), and Send on a real card.
- A mage below 50 seeing no card when a high-level player in view asks for water without a level.
- `/opp demo`: where each step's panel sits beside its card, window or settings.
- `/opp recipes` should name each profession ("alchemy 15") after you open its window; older saves may still show "?" until then.

## [0.3.0] - 2026-12-19

### Added

- **Water for their level:** a water ask that names no level is read as the best water the asker can drink (a level 48 wants level 45 water, 55 and up level 55), when the game shows their level: in view, seen in view in the last 10 minutes, or on your friends list or guild roster. You're only told when you can conjure it. No /who: the game allows that only on a key press.

### Fixed

- **Offers aren't asks:** "anyone need mage water", "who wants a port" and the like are someone offering, so they no longer make a card.
- **The enchant they linked:** a linked recipe or enchant is matched by what it is, not by the words in its name: "[Enchant Boots - Greater Stamina]" no longer matches your Enchant Chest - Stamina. Asks naming "greater" (or lesser, minor...) or another slot don't match a plain one either.
- **More ways to ask for water by level:** "LF water 55", "WTB 55+ water", "LF 55 mage water", "water (55)" and "water for 55" now count as level 55 water, so a mage who can't make it isn't told. "LF 60 water" is still 3 stacks.

## [0.2.0] - 2026-12-12

### Fixed

- **Said-yes notices are readable:** when a customer says yes, their card goes away, so the big on-screen notice isn't hidden behind it.
- **One ask:** a general ask seen once reads "1 ask" in the market list, not "1 asks".

### Added

- **Take the tour:** `/opp demo` walks you through every feature in eight steps, on made-up requests, prices and recipes, in the real cards, market window and settings: a panel beside each one says what you're looking at, with Back, Next and End tour. Everything is marked DEMO, nothing is whispered or shared, and none of your data or settings change.
- **Welcome and What's new:** a short welcome after a fresh install, and the highlights of each new version after an upgrade, once, each with a Take the tour button. `/opp whatsnew` shows them again.
- **Water you can make:** a water ask with a level ("lvl 55 water", "55 water", "water for my lvl 30"), a name ("crystal water") or a linked water only counts when you know the rank of Conjure Water that makes it. A level 25 mage isn't told about level 55 water; `/opp test` says why.
- **How much data:** the market window shows the total data points in the period under the list, and each thing's own count in its detail. Hover the graph: each period's tooltip gives its market price, bid and ask, and how many data points went into each.

### Changed

- **Rounder prices:** market estimates show 3 significant figures (16g 50s, not 16g 47s 23c), in the market window, cards and whispers. Tips you type stay exact.

## [0.1.2] - 2026-12-08

### Changed

- **This city by default:** "Furthest away" starts at this city, and this city now includes Trade: a Trade post counts when its poster is known to be here (they spoke in this city's General, say or yell, or were visible, in the last 10 minutes, or the friends list or guild roster puts them here). Kept in memory only. Saved settings on the old default (any city) move to this city once.
- **Dated graph axis:** the market graph labels its x axis with times or dates (hours for 24h, days for 7d and 30d, months for 1y), with faint lines up from each.

## [0.1.1] - 2026-12-08

### Added

- **Cooldowns for the AH:** in a city, when a cooldown is ready (Arcanite, Mooncloth, the Salt Shaker...) and buying its mats, crafting it and posting what it makes beats a customer's trade tip for it by your threshold (5g by default, after the AH's 5% cut), and you have the gold for the missing mats, Opportunist tells you what to buy, what to post and at what price. It reminds you again after 4 hours (configurable). Prices come from Auctionator or TSM. `/opp cd` lists every cooldown with its numbers. It only tells you: buying, crafting and posting stay yours.

### Changed

- **Clearer market controls:** the period and the mats are radio buttons ("Period: 24h 7d 30d 1y", "Mats from: Buyer Seller"), so the one in use is plain to see.

### Fixed

- **Asking for the work means the buyer's mats:** "WTB arcanite xmute 5g" or "WTS transmutes 3g" is a fee on the buyer's mats, not a full price; only buying or selling the thing itself (with no word of the work) is on the seller's.

## [0.1.0] - 2026-12-08

### Added

- **Opportunist addon:** saved settings, `/opp` and `/opportunist` commands, and chat logging (off, basic or verbose; off by default).
- **Reads chat requests:** tells a customer ("LF arcanite, 3g tip") from another crafter's ad ("LFW transmutes"), reads the tip or price, item and enchant links and stack counts, and matches profession cooldowns, your recipes, mage portals and water, and lockpicking.
- **Market rates:** every tip and price seen in chat, for any profession or service, builds a 30-day market rate. `/opp market` lists them with a suggested minimum tip; a player repeating the same ask counts once.
- **Only when it's convenient:** an opportunity counts only when you're in a city, solo (a customer grouping or trading with you for a moment doesn't count as a group), not in combat or an instance, close enough (nearby, same city, Trade, or anywhere: your choice), and able to do it now (cooldown ready, portal known with a Rune of Portals, Pick Lock with Thieves' Tools).
- **Only cooldowns:** a switch that ignores everything but profession cooldowns (Arcanite, Mooncloth, Cured Rugged Hide, salt, transmutes); water, portals and lockpicking keep their own switches.
- **Minimum tips:** separate minimums for cooldowns, crafts, water, portals and lockpicking, plus per-item overrides. `/opp tip arcanite suggest` takes the market's suggestion.
- **Your recipes:** read from each profession window when you open it, with their cooldowns. `/opp recipes` lists them.
- **Opportunity cards:** a popup per request with who wants what, their offer against the market ("25% below market (4g)"), how close they are, and Send, Counter (below market: names the going rate), Edit, Mute and dismiss. Also as key bindings and `/opp send`, `/opp counter`, `/opp dismiss`. Every request is highlighted in chat too.
- **Reactions per market band:** over, at, under market, no amount said, and under your minimum each get their own reaction: send by itself, card, chat line or ignore.
- **Guarded auto-send** (off by default): sends by itself only when the rules say so, you're nearby and solo, not AFK, you've touched the mouse or keyboard in the last 2 minutes, at most once per customer an hour and 3 times per 10 minutes. Otherwise the card says why it didn't.
- **`/opp test [message]`** runs a message through as if someone nearby said it, without sending anything; **`/opp why`** says what happened to the last few requests.
- **After they say yes:** a whisper back ("sure!", "yes pls") or a trade from the customer tells you the next step on screen: invite and cast the portal, trade for the box, or meet up.
- **Water with Waterboy Reimagined:** when a customer agrees to water, their stacks are added to Waterboy's goal for a while, and if your bags are short you're told to start conjuring. Without Waterboy, you just get the reminder.
- **Settings page** (Esc > Options > AddOns > Opportunist, or `/opp`): what to look for, how far out of your way, which channels, minimum tips, the reaction for each market band, auto-send and its guards, and the whisper texts.
- **Market trends:** the market now keeps a year of tips (older than a month folded into weekly medians), and `/opp market` shows each service's median over 24 hours, 7 days, 30 days and a year, each with its change against the period before. `/opp market trend [24h, 7d, 30d or 1y]` lists the biggest movers. Every character on your account adds to the same market.
- **Market window:** `/opp market` opens a window instead of printing to chat: every service seen, a search, sorting by most seen or biggest moves, and for the chosen one its icon (hover for the tooltip, shift-click to link it), the market price with its change, what buyers bid and sellers ask, the range, a suggested minimum tip, and a graph over 24 hours, 7 days, 30 days or a year.
- **Market list by profession:** entries are grouped under their profession (Alchemy, Tailoring...), then Mage and Rogue, then crafted items whose profession isn't known; the detail says which ("Alchemy cooldown, makes [Arcanite Bar]"). A general ask is "Blacksmithing (general)" and shows how many asks were seen rather than a price, with its typical tip marked as a rough guide.
- **Market window, cleaner:** the graph is three lines (market price, buyers' bids, sellers' asks); the mats buttons are just "Buyer's mats" and "Seller's mats" (hover for what they mean); and "Only what this character can do" narrows the list to its recipes, spells, class and professions (remembered).
- **Services only:** Opportunist follows skills for hire, not goods changing hands. "LF someone crafting a mooncloth robe", "LF arcanite transmute, 3g tip" and "WTS transmutes, your mats" count; "WTS [Arcanist's Belt] 50g" and "WTB arcanite bar 50g" are item trades and are left out of the market and never make a card. A bare "LF arcanite 5g" can still make a card but doesn't count toward the market. Items saved by earlier builds are cleared once.
- **Real names in the market window:** each entry shows as the recipe ("Transmute: Arcanite", with what it makes), the spell ("Portal: Undercity", "Conjure Water", "Pick Lock"), the profession or the crafted item, with its icon.
- **Buyer's mats or seller's mats:** every tip and price is filed by who brings the materials: the buyer (a fee for the work) or the seller (a full price). Said outright ("have mats", "your mats", "mats included", "w/o mats", read the right way round for a customer or a crafter) or guessed (a tip is on the buyer's mats; WTB or WTS for the thing itself is a full price). Each has its own market, and an offer is judged against the market for the same mats. Minimum tips apply to the buyer's mats only.
- **Market price from both sides of chat:** WTB posts are what buyers will pay and WTS posts what sellers would like, so the market price sits between the two, weighted toward the side with fewer posts (a micro-price: many buyers and few sellers pulls it up). Suggested minimum tips come from what buyers offer.
- **Market sharing:** Opportunist players can pool what they see, through hidden addon messages (nothing appears in chat). Choose who you send to and who you accept from: nobody, friends, guild, friends and guild (the default), or everyone (a shared channel). Only the service, tip and time travel, never the asker's name; what arrives is checked, limited per player, and marked as shared. At login it asks for what you missed. `/opp share [send to] [accept from]` shows or changes it.

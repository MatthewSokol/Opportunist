# Changelog

All notable changes to Opportunist. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [SemVer](https://semver.org/).

## [Unreleased]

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
- **Buyer's mats or seller's mats:** every tip and price is filed by who brings the materials: the buyer (a fee for the work) or the seller (a full price). Said outright ("have mats", "your mats", "mats included", "w/o mats", read the right way round for a customer or a crafter) or guessed (a tip is on the buyer's mats; WTB or WTS for the thing itself is a full price). Each has its own market, and an offer is judged against the market for the same mats. Minimum tips apply to the buyer's mats only.
- **Market price from both sides of chat:** WTB posts are what buyers will pay and WTS posts what sellers would like, so the market price sits between the two, weighted toward the side with fewer posts (a micro-price: many buyers and few sellers pulls it up). Suggested minimum tips come from what buyers offer.
- **Market sharing:** Opportunist players can pool what they see, through hidden addon messages (nothing appears in chat). Choose who you send to and who you accept from: nobody, friends, guild, friends and guild (the default), or everyone (a shared channel). Only the service, tip and time travel, never the asker's name; what arrives is checked, limited per player, and marked as shared. At login it asks for what you missed. `/opp share [send to] [accept from]` shows or changes it.

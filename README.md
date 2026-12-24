# Opportunist (Crafter Alerts)

Earn gold as a crafter without going out of your way. Opportunist watches chat in the city you're in for players
asking for a craft, a profession cooldown (Arcanite, Mooncloth, Cured Rugged Hide...), a portal, water or a lockpick
that **this character can do right now**. It checks the tip they offer against the market rate it has seen, and lets
you answer with one click.

For WoW Forever.

## What makes Opportunist different

- **Only what's convenient right now.** In a city, solo (a customer grouping with you for a moment doesn't count),
  close by, cooldown ready, portal known. You choose how far out of your way is too far.
- **It knows the going rate.** Every tip seen in chat, for any profession, builds a market rate. Each request shows how
  its offer compares ("25% below market (4g)"), and `/opp market` suggests minimum tips.
- **Your rules for each kind of offer.** Over market, at market, under market, no amount said and under your minimum
  each get their own reaction: send by itself, a card with Send, a chat line, or nothing.
- **Cooldowns and class services too.** An "only cooldowns" switch, plus separate controls for water, portals and
  lockpicking. Water deals go straight into Waterboy Reimagined's goal.

## Features

- **Opportunity cards:** who wants what, their offer against the market, how close they are, and **Send**,
  **Counter** (under market: names the going rate), **Edit**, **Mute** and dismiss. Key bindings and `/opp send`,
  `/opp counter`, `/opp dismiss` do the same.
- **Guarded auto-send** (off by default): sends by itself only when your rules say so, you're nearby and solo,
  you're not AFK, you've used the mouse or keyboard in the last 2 minutes, at most once per customer an hour and 3 times
  per 10 minutes. Otherwise the card says why it didn't.
- **Market window:** `/opp market` shows each service's price with the buyer's mats or the seller's, what buyers
  bid (WTB) and sellers ask (WTS), and a graph over 24 hours, 7 days, 30 days or a year. All your characters on the same ruleset (PvE, PvP...) share one market, and you can pool prices with friends, your guild or every
  Opportunist player (your choice; never the asker's name, never visible in chat).
- **Minimum tips:** for cooldowns, crafts, water, portals and lockpicking, plus per-item overrides:
  `/opp tip arcanite 3g`, or `/opp tip arcanite suggest` for the market's suggestion.
- **After they say yes:** their "sure!" or a trade tells you the next step on screen: invite and cast the portal,
  trade for the box, or start conjuring because you're a stack short.
- **Your recipes:** read from each profession window when you open it, cooldowns included (`/opp recipes`).

## Screenshots

![A card for an arcanite transmute ask, at market, with Send, Edit and Mute](docs/screenshots/cards.png)

![Two asks: one at market, one well under it with Counter](docs/screenshots/counter.png)

![The market window: tips seen in chat, grouped by profession, with a line graph of the market price, buyers' bids and sellers' asks](docs/screenshots/market.png)

![Hover the graph: each period's market price and how many data points went into it](docs/screenshots/market-hover.png)

![When they say yes: what to do next](docs/screenshots/deals.png)

![What's new after an update, with Take the tour](docs/screenshots/whatsnew.png)

## How to use it

New here? Type `/opp demo` for a two-minute tour of every feature, with made-up requests and prices (nothing is sent or
saved).

1. Open each of your profession windows once, so Opportunist knows your recipes.
2. Type `/opp` to pick what to look for, how far out of your way, minimum tips and what to do for each kind of offer.
3. Stand in a city. When someone asks for something you can do, a card pops up: press **Send**.
4. Try it any time with `/opp test LF arcanite 5g tip` (nothing is sent), and ask `/opp why` when a request didn't
   show.

## Commands

| Command | What it does |
| --- | --- |
| `/opp` | Settings |
| `/opp help` | Every command |
| `/opp demo` | A two-minute tour of every feature (`next`, `back`, `off`, or a step: `market`, `cooldowns`...) |
| `/opp whatsnew` | What's new in this version, with a button for the tour |
| `/opp send`, `/opp counter`, `/opp dismiss` | Answer the newest card |
| `/opp market [word]` | The market window: prices with buyer's or seller's mats, WTB and WTS, a graph |
| `/opp market trend` | The market window, biggest moves first |
| `/opp claim market` | Add the market data from before 1.1.0 (all rulesets mixed) to this ruleset's market |
| `/opp share [send to] [accept from]` | Market sharing: off, friends, guild, friendsguild or everyone |
| `/opp tip [thing] [amount, suggest or clear]` | Minimum tips |
| `/opp recipes` | What this character can do |
| `/opp cd` | Your cooldowns: ready or not, and whether crafting for the AH beats a trade tip |
| `/opp test [message]`, `/opp why` | Try a message; see why a request was skipped |
| `/opp on`, `/opp off` | Start or stop watching |
| `/opp log off, basic or verbose` | Chat logging (off by default) |

## Within the rules

Opportunist reads chat and shows you what it finds. It never casts, invites, trades or opens a box for you: those
stay your own presses. The only thing it can do by itself is whisper a customer, and only when you've switched that on
and you're at the keyboard.

## Bugs and ideas

Leave a comment on the CurseForge page, with what you did and what you saw. If you got a Lua error, include its text.

## License

MIT

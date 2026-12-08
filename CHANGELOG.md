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

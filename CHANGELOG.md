# Changelog

All notable changes to Opportunist. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [SemVer](https://semver.org/).

## [Unreleased]

### Added

- **Opportunist addon:** saved settings, `/opp` and `/opportunist` commands, and chat logging (off, basic or verbose; off by default).
- **Reads chat requests:** tells a customer ("LF arcanite, 3g tip") from another crafter's ad ("LFW transmutes"), reads the tip or price, item and enchant links and stack counts, and matches profession cooldowns, your recipes, mage portals and water, and lockpicking.
- **Market rates:** every tip and price seen in chat, for any profession or service, builds a 30-day market rate. `/opp market` lists them with a suggested minimum tip; a player repeating the same ask counts once.

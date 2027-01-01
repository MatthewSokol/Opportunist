-- The market database's WoW side: record what chat offers (ns.Observe, called for every parsed message)
-- and the commands around it (/opp market opens MarketWindow.lua). Every character on the same ruleset (PvE,
-- PvP...) shares one market, for every profession and service, not only yours: db.markets[ruleset].
local _, ns = ...
local Market, Catalog, Scope = ns.Market, ns.Catalog, ns.Scope

ns.DEFAULTS.markets = {}
ns.DEFAULTS.marketBand = 0.1 -- an offer within 10% of the median counts as "at market"

local function Now() return time() end

-- The ruleset the game reports, or nil when this client can't say. Forever returns blank realm names, so
-- this is the main source there. Read each time, never saved: the rules may not be ready at the first login.
local function GameRuleset()
  local rules = rawget(_G, "C_GameRules")
  local enum = rawget(_G, "Enum") and Enum.GameRule
  if not (rules and rules.IsGameRuleActive and enum and enum.PvPRuleset) then return nil end
  local function on(rule) return rule and rules.IsGameRuleActive(rule) end
  local pvp, rp = on(enum.PvPRuleset), on(enum.RPRuleset)
  if on(enum.HardcoreRuleset) then return "HC" end
  return pvp and rp and "RPPvP" or pvp and "PvP" or rp and "RP" or "PvE"
end
function ns.MarketScope()
  local realm = rawget(_G, "GetRealmName")
  return Scope.Key(realm and realm() or "", GameRuleset())
end
-- The market of the ruleset you're playing on.
function ns.MarketStore() return Scope.Store(ns.DB().markets, ns.MarketScope()) end

-- Record a tip or price from one message. Only a message naming exactly one thing counts: with two,
-- nobody can tell which the amount is for. Every character on this ruleset adds to the same market.
function ns.Observe(p, matches, sender)
  if not (p and p.role and p.amount and p.amount > 0) or #matches ~= 1 then return false end
  -- Only services: "LF someone to craft X" counts, "WTS [X] 50g" or a bare "LF X 5g" doesn't.
  if ns.Match.Service(p, matches[1]) ~= "service" then return false end
  local key, hash, now = matches[1].key, Market.Hash(sender or ""), Now()
  local mode = p.mode == "price" and "price" or "tip"
  local ok = Market.Observe(ns.MarketStore(), key, mode, p.role, p.amount, hash, now)
  if ok then
    ns.LagCount("observe")
    ns.Log("verbose", "market: %s %s %s (%s)", key, mode, ns.Money(p.amount), p.role)
    if ns.ShareObservation then ns.ShareObservation(key, mode, p.role, p.amount, hash, now) end
  end
  return ok
end

-- Builds before services-only kept linked items bought and sold in Trade: drop them once.
ns.DEFAULTS.marketServicesOnly = false
ns.OnLogin(function()
  local db = ns.DB()
  if db.marketServicesOnly or not db.market then db.marketServicesOnly = true; return end
  local dropped = 0
  for key in pairs(db.market) do if key:find("^item:") then db.market[key] = nil; dropped = dropped + 1 end end
  db.marketServicesOnly = true
  if dropped > 0 then ns.Log("basic", "market: dropped %d items that were trades, not services", dropped) end
end)

-- Builds before 1.1.0 kept one market for every character, whatever its ruleset, and nothing in an
-- observation says which it came from. That data is set aside, unused, until the player claims it.
ns.OnLogin(function()
  local db = ns.DB()
  if not db.market then return end
  local n = Scope.Count(db.market)
  if n > 0 then
    db.marketMixed = db.marketMixed or {}
    Scope.Merge(db.marketMixed, db.market)
    ns.Print("Each ruleset (PvE, PvP...) now has its own market. The %d tips and prices seen before can't be told apart, so they're set aside. If all your characters play one ruleset, /opp claim market brings them back.", n)
  end
  db.market = nil
end)

ns.AddCommand("claim", function(arg)
  local db = ns.DB()
  if arg ~= "market" then ns.Print("/opp claim market adds the tips and prices saved before markets were kept per ruleset to this one (%s).", ns.MarketScope()); return end
  if not db.marketMixed then ns.Print("Nothing is set aside: the older market data was claimed or cleared."); return end
  local n = Scope.Merge(ns.MarketStore(), db.marketMixed)
  db.marketMixed = nil
  ns.Print("%d older tips and prices added to the %s market.", n, ns.MarketScope())
end, "/opp claim market - add the market data from before 1.1.0 (all rulesets mixed) to this ruleset's market")

function ns.MarketStats(key, mode, window) return Market.Stats(ns.MarketStore(), key, mode or "tip", Now(), window) end

-- "4g (12 seen, 3g-5g)" or "no market yet (2 seen)".
function ns.MarketText(stats)
  if not stats then return "no market yet" end
  if stats.n < Market.MIN_N then return ("no market yet (%d seen)"):format(stats.n) end
  return ("%s (%d seen, %s-%s)"):format(ns.Rough(stats.price), stats.n, ns.Rough(stats.p25), ns.Rough(stats.p75))
end

-- /opp market opens the market window (MarketWindow.lua); a word searches it, "trend" sorts by biggest moves.
ns.AddCommand("market", function(arg)
  arg = (arg or ""):lower()
  local first, rest = arg:match("^(%S*)%s*(.-)$")
  if first == "trend" or first == "trends" then ns.ShowMarket(rest, "moves"); return end
  ns.ShowMarket(arg)
end, "/opp market [word], /opp market trend - the market window: prices, buyers and sellers, trends")

ns.AddCommand("forget", function(arg)
  if arg ~= "market" then ns.Print("/opp forget market clears every tip and price seen on this ruleset (%s).", ns.MarketScope()); return end
  ns.DB().markets[ns.MarketScope()] = nil
  ns.Print("%s market data cleared.", ns.MarketScope())
end, "/opp forget market - clear this ruleset's market data")

-- Minimum tips: per category, and per item overrides. "suggest" takes the market's suggestion.
local CATEGORIES = { cd = "Cooldowns", craft = "Crafts", generic = "Plain profession asks", water = "Water", ports = "Portals", lockpick = "Lockpicking" }
local function Amount(word)
  if word == "clear" or word == "suggest" then return word end
  local c = ns.Parse.Money(" " .. word .. " ")
  if not c and tonumber(word) then c = tonumber(word) * 10000 end
  return c
end

local function ListTips()
  local db = ns.DB()
  ns.Print("minimum tips. Change one with /opp tip <cd, craft, water, ports, lockpick or an item> <amount, suggest or clear>:")
  for cat, label in pairs(CATEGORIES) do DEFAULT_CHAT_FRAME:AddMessage(("  %s (%s): %s"):format(label, cat, ns.Money(db.minTip[cat] or 0))) end
  for key, c in pairs(db.tipOverrides) do
    DEFAULT_CHAT_FRAME:AddMessage(("  %s: %s; market %s"):format(Catalog.Label(key, ns.CharDB().recipes), ns.Money(c), ns.MarketText(ns.MarketStats(key))))
  end
end

ns.AddCommand("tip", function(arg)
  local thing, word = (arg or ""):match("^(.-)%s*(%S+)$")
  if not word or word == "" then ListTips(); return end
  local amount = Amount(word:lower())
  if not amount then ns.Print("Give an amount (2g, 50s), suggest or clear: /opp tip arcanite 3g"); return end
  local db = ns.DB()
  thing = (thing or ""):lower()
  if CATEGORIES[thing] then
    if amount == "clear" then amount = 0 end
    if amount == "suggest" then ns.Print("suggest works for one item: /opp tip arcanite suggest"); return end
    db.minTip[thing] = amount
    ns.Print("Minimum tip for %s: %s.", CATEGORIES[thing]:lower(), ns.Money(amount))
    return
  end
  local p = ns.Parse.Message(thing)
  local m = ns.Match.Find(p, ns.Known())[1]
  if not m then ns.Print("I don't know \"%s\". Try a cooldown (arcanite), a recipe name, water or port to uc.", thing); return end
  if amount == "clear" then db.tipOverrides[m.key] = nil; ns.Print("%s uses its category minimum again.", m.label); return end
  if amount == "suggest" then
    amount = ns.Market.Suggest(ns.MarketStats(m.key))
    if not amount then ns.Print("Not enough market data for %s yet.", m.label); return end
  end
  db.tipOverrides[m.key] = amount
  ns.Print("Minimum tip for %s: %s (market %s).", m.label, ns.Money(amount), ns.MarketText(ns.MarketStats(m.key)))
end, "/opp tip [thing] [amount, suggest or clear] - minimum tips, per category or per item")

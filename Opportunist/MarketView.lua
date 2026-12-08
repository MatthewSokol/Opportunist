-- The market database's WoW side: record what chat offers (ns.Observe, called for every parsed message)
-- and show it (/opp market). The data is account-wide, for every profession and service, not only yours.
local _, ns = ...
local Market, Catalog = ns.Market, ns.Catalog

ns.DEFAULTS.market = {}
ns.DEFAULTS.marketBand = 0.1 -- an offer within 10% of the median counts as "at market"

local function Now() return time() end

-- Record a tip or price from one message. Only a message naming exactly one thing counts: with two,
-- nobody can tell which the amount is for. The market is account-wide: every character adds to it.
function ns.Observe(p, matches, sender)
  if not (p and p.role and p.amount and p.amount > 0) or #matches ~= 1 then return false end
  local key, hash, now = matches[1].key, Market.Hash(sender or ""), Now()
  local mode = p.mode == "price" and "price" or "tip"
  local ok = Market.Observe(ns.DB().market, key, mode, p.role, p.amount, hash, now)
  if ok then
    ns.Log("verbose", "market: %s %s %s (%s)", key, mode, ns.Money(p.amount), p.role)
    if ns.ShareObservation then ns.ShareObservation(key, mode, p.role, p.amount, hash, now) end
  end
  return ok
end

function ns.MarketStats(key, mode, window) return Market.Stats(ns.DB().market, key, mode or "tip", Now(), window) end

-- "4g (12 seen, 3g-5g)" or "no market yet (2 seen)".
function ns.MarketText(stats)
  if not stats then return "no market yet" end
  if stats.n < Market.MIN_N then return ("no market yet (%d seen)"):format(stats.n) end
  return ("%s (%d seen, %s-%s)"):format(ns.Money(stats.median), stats.n, ns.Money(stats.p25), ns.Money(stats.p75))
end

-- "+12%" in green, "-5%" in red, "" without enough data.
local function Change(change)
  if not change then return "" end
  local pct = math.floor(change * 100 + (change >= 0 and 0.5 or -0.5))
  if pct == 0 then return " (steady)" end
  return (" (%s%+d%%|r)"):format(pct > 0 and "|cff40ff40" or "|cffff6060", pct)
end

-- "24h 4g 50s (+12%), 7d 4g (+3%), 30d 4g, 1y 3g 80s" for the windows that have data.
function ns.TrendText(key)
  local parts, db = {}, ns.DB().market
  for _, w in ipairs(Market.WINDOWS) do
    local cur, change = Market.Trend(db, key, "tip", Now(), w.secs)
    if cur then parts[#parts + 1] = ("%s %s%s"):format(w.key, ns.Money(cur.median), Change(change)) end
  end
  return table.concat(parts, ", ")
end

local function WindowFor(word)
  for _, w in ipairs(Market.WINDOWS) do if w.key == word then return w end end
end

local function ShowTrends(word)
  local w = WindowFor(word ~= "" and word or "7d")
  if not w then ns.Print("Trend windows: 24h, 7d, 30d or 1y."); return end
  local db, rows = ns.DB().market, {}
  for key in pairs(db) do
    local cur, change = Market.Trend(db, key, "tip", Now(), w.secs)
    if change then rows[#rows + 1] = { key = key, cur = cur, change = change } end
  end
  if #rows == 0 then ns.Print("Not enough data for %s trends yet: each needs 3 tips in the last %s and 3 in the %s before.", w.key, w.key, w.key); return end
  table.sort(rows, function(a, b) return math.abs(a.change) > math.abs(b.change) end)
  ns.Print("biggest moves, last %s against the %s before:", w.key, w.key)
  for i = 1, math.min(10, #rows) do
    local r = rows[i]
    DEFAULT_CHAT_FRAME:AddMessage(("  %s: %s%s"):format(Catalog.Label(r.key, ns.CharDB().recipes), ns.Money(r.cur.median), Change(r.change)))
  end
end

ns.AddCommand("market", function(filter)
  filter = (filter or ""):lower()
  local first, rest = filter:match("^(%S*)%s*(.-)$")
  if first == "trend" or first == "trends" then ShowTrends(rest); return end
  local rows = Market.Keys(ns.DB().market, Now(), 365 * 86400)
  local recipes = ns.CharDB().recipes
  local shown = 0
  for _, row in ipairs(rows) do
    local label = Catalog.Label(row.key, recipes)
    if filter == "" or label:lower():find(filter, 1, true) or row.key:find(filter, 1, true) then
      if shown == 0 then ns.Print("market tips over 30 days (median, seen, middle half), then each window and its change:") end
      shown = shown + 1
      local month = ns.MarketStats(row.key)
      local suggest = Market.Suggest(month)
      DEFAULT_CHAT_FRAME:AddMessage(("  %s: %s%s"):format(label, ns.MarketText(month),
        suggest and (", suggested minimum " .. ns.Money(suggest)) or ""))
      DEFAULT_CHAT_FRAME:AddMessage("      " .. ns.TrendText(row.key))
      if shown >= 15 then break end
    end
  end
  if shown == 0 then ns.Print(filter == "" and "No tips seen yet. Spend some time in a city with Trade chat." or "Nothing seen for \"%s\".", filter) end
end, "/opp market [word], /opp market trend [24h, 7d, 30d or 1y] - tips seen in chat, trends, suggested minimums")

ns.AddCommand("forget", function(arg)
  if arg ~= "market" then ns.Print("/opp forget market clears every observed tip and price."); return end
  ns.DB().market = {}
  ns.Print("Market data cleared.")
end, "/opp forget market - clear the market data")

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

-- The market database's WoW side: record what chat offers (ns.Observe, called for every parsed message)
-- and show it (/opp market). The data is account-wide, for every profession and service, not only yours.
local _, ns = ...
local Market, Catalog = ns.Market, ns.Catalog

ns.DEFAULTS.market = {}
ns.DEFAULTS.marketBand = 0.1 -- an offer within 10% of the median counts as "at market"

local function Now() return time() end

-- Record a tip or price from one message. Only a message naming exactly one thing counts: with two,
-- nobody can tell which the amount is for.
function ns.Observe(p, matches, sender)
  if not (p and p.role and p.amount and p.amount > 0) or #matches ~= 1 then return false end
  local key = matches[1].key
  local ok = Market.Observe(ns.DB().market, key, p.mode, p.role, p.amount, Market.Hash(sender or ""), Now())
  if ok then ns.Log("verbose", "market: %s %s %s (%s)", key, p.mode, ns.Money(p.amount), p.role) end
  return ok
end

function ns.MarketStats(key, mode) return Market.Stats(ns.DB().market, key, mode or "tip", Now()) end

-- "4g (12 seen, 3g-5g)" or "no market yet (2 seen)".
function ns.MarketText(stats)
  if not stats then return "no market yet" end
  if stats.n < Market.MIN_N then return ("no market yet (%d seen)"):format(stats.n) end
  return ("%s (%d seen, %s-%s)"):format(ns.Money(stats.median), stats.n, ns.Money(stats.p25), ns.Money(stats.p75))
end

ns.AddCommand("market", function(filter)
  filter = (filter or ""):lower()
  local rows = Market.Keys(ns.DB().market, Now())
  local recipes = ns.CharDB().recipes
  local shown = 0
  for _, row in ipairs(rows) do
    local label = Catalog.Label(row.key, recipes)
    if filter == "" or label:lower():find(filter, 1, true) or row.key:find(filter, 1, true) then
      if shown == 0 then ns.Print("market tips (median, observations, middle half), last 30 days:") end
      shown = shown + 1
      local suggest = Market.Suggest(row.stats)
      DEFAULT_CHAT_FRAME:AddMessage(("  %s: %s%s"):format(label, ns.MarketText(row.stats),
        suggest and (", suggested minimum " .. ns.Money(suggest)) or ""))
      if shown >= 25 then break end
    end
  end
  if shown == 0 then ns.Print(filter == "" and "No tips seen yet. Spend some time in a city with Trade chat." or "Nothing seen for \"%s\".", filter) end
end, "/opp market [word] - tips seen in chat, with suggested minimums")

ns.AddCommand("forget", function(arg)
  if arg ~= "market" then ns.Print("/opp forget market clears every observed tip and price."); return end
  ns.DB().market = {}
  ns.Print("Market data cleared.")
end, "/opp forget market - clear the market data")

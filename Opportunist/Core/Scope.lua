-- Core/Scope: which market a character trades in. A PvP realm and a PvE realm have different players and
-- prices, so each ruleset keeps its own market. No WoW API calls: MarketView.lua passes in what the game says.
local _, ns = ...
ns = ns or _G.ns
local Scope = {}
ns.Scope = Scope

-- Forever names its realms by ruleset ("Testrealm 3 PvE", or "Testrealm3PvE" without spaces). Longest
-- suffix first, so "RPPvP" isn't read as "PvP".
local SUFFIXES = { { "RPPVP", "RPPvP" }, { "HARDCORE", "HC" }, { "PVP", "PvP" }, { "PVE", "PvE" }, { "RP", "RP" }, { "HC", "HC" } }

function Scope.Ruleset(realm)
  local up = (realm or ""):gsub("[%s%-]", ""):upper()
  for _, s in ipairs(SUFFIXES) do if up:sub(-#s[1]) == s[1] then return s[2] end end
end

-- The market's key: the ruleset in the realm's name, else the one the game reports, else the realm itself
-- (a client whose realms have plain names), else "unknown".
function Scope.Key(realm, gameRuleset)
  local plain = (realm or ""):gsub("[^%w]", "")
  return Scope.Ruleset(realm) or gameRuleset or (plain ~= "" and plain) or "unknown"
end

-- The market of `key` in saved `markets`, made when it's new.
function Scope.Store(markets, key)
  markets[key] = markets[key] or {}
  return markets[key]
end

-- Add every observation of `from` to `into` (claiming the data saved before markets were kept apart).
function Scope.Merge(into, from)
  local n = 0
  for key, entry in pairs(from) do
    local dest = into[key] or {}
    into[key] = dest
    for field, list in pairs(entry) do
      dest[field] = dest[field] or {}
      for _, o in ipairs(list) do table.insert(dest[field], o); n = n + (o.n or 1) end
      table.sort(dest[field], function(a, b) return (a.t or a.w) < (b.t or b.w) end)
    end
  end
  return n
end

function Scope.Count(store)
  return Scope.Merge({}, store or {})
end

return Scope

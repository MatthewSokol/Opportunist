-- Core/Rules: given one matched request and the world around it, decide what to do. No WoW API calls.
-- Actions: "auto" (whisper by itself, still subject to Send.lua's guards), "popup" (a card with Send),
-- "chat" (one highlighted chat line), "ignore". nil action = not an opportunity (with `why`).
local _, ns = ...
ns = ns or _G.ns
local Rules = {}
ns.Rules = Rules
local Market = ns.Market

-- How far out of your way: nearby (you can see them), zone (same city), trade (any city's Trade), world.
Rules.TIERS = { "nearby", "zone", "trade", "world" }
Rules.TIER_RANK = { nearby = 1, zone = 2, trade = 3, world = 4 }
Rules.ACTIONS = { "auto", "popup", "chat", "ignore" }

Rules.DEFAULTS = {
  onlyCooldowns = false,
  watch = { cd = true, craft = true, generic = false, water = true, ports = true, lockpick = true },
  where = { requireCity = true, maxTier = "trade", requireSolo = true, requireReady = true },
  minTip = { cd = 0, craft = 0, generic = 0, water = 0, ports = 0, lockpick = 0 },
  tipOverrides = {},
  react = { above = "auto", at = "popup", below = "popup", unknown = "popup", underMin = "ignore" },
  auto = { enabled = false, maxTier = "nearby", needSolo = true, presence = 120, perCustomer = 3600, perTenMin = 3 },
}

-- The settings group a match belongs to: cd, craft, generic, water, ports or lockpick.
function Rules.Category(m)
  if m.kind == "service" then return m.service end
  if m.kind == "cd" or m.kind == "craft" or m.kind == "generic" then return m.kind end
end

function Rules.MinTip(s, m)
  local o = s.tipOverrides and s.tipOverrides[m.key]
  if o then return o, true end
  return (s.minTip or {})[Rules.Category(m)] or 0, false
end

-- o = { match, offer, fullPrice (the seller's mats), noTip, stats, tier, solo, ready, readyWhy, inCity, busy }, s = the settings.
function Rules.Decide(o, s)
  local m = o.match
  local function no(why) return { why = why } end
  if not m.mine then return no("you can't do it") end
  local cat = Rules.Category(m)
  if not cat or not (s.watch or {})[cat] then return no((cat or "this") .. " is switched off") end
  if s.onlyCooldowns and (cat == "craft" or cat == "generic") then return no("only cooldowns") end
  if o.busy then return no(o.busy) end
  local where = s.where or {}
  if where.requireCity and not o.inCity then return no("you're not in a city") end
  if (Rules.TIER_RANK[o.tier] or 4) > (Rules.TIER_RANK[where.maxTier] or 3) then return no("too far: " .. tostring(o.tier)) end
  if where.requireSolo and not o.solo then return no("you're in a group") end
  if where.requireReady and not o.ready then return no(o.readyWhy or "not ready") end

  local d = { tier = o.tier }
  d.minTip = Rules.MinTip(s, m)
  local offer = o.noTip and 0 or o.offer
  d.band, d.diff = Market.Band(offer, o.stats, s.marketBand or 0.1)
  d.underMin = offer ~= nil and not o.fullPrice and offer < d.minTip -- minimums are fees on the buyer's mats
  local react = s.react or {}
  d.action = d.underMin and (react.underMin or "ignore") or (react[d.band] or "popup")
  if d.action == "auto" then
    local a = s.auto or {}
    if not a.enabled then d.action, d.autoWhy = "popup", "auto-send is off"
    elseif (Rules.TIER_RANK[o.tier] or 4) > (Rules.TIER_RANK[a.maxTier] or 1) then d.action, d.autoWhy = "popup", "not close enough to send by itself"
    elseif a.needSolo and not o.solo then d.action, d.autoWhy = "popup", "grouped"
    end
  end
  return d
end

-- "25% below market (4g)", "at market (4g)", "no market yet".
function Rules.Describe(d, stats, money)
  money = money or tostring
  if d.band == "unknown" then return "no market yet" end
  local pct = math.floor(math.abs(d.diff or 0) * 100 + 0.5)
  if d.band == "at" then return ("at market (%s)"):format(money(stats.price)) end
  return ("%d%% %s market (%s)"):format(pct, d.band, money(stats.price))
end

return Rules

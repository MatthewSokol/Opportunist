-- Core/Market: the going rate for every opportunity, from tips and prices seen in chat (any profession,
-- not only yours). No WoW API calls. Senders are kept only as a short hash, so a player repeating the
-- same ask counts once.
--   store[key] = { tip = { { t = time, c = copper, r = "ask"|"ad", h = senderHash } ... }, price = { ... } }
local _, ns = ...
ns = ns or _G.ns
local Market = {}
ns.Market = Market

Market.MAX_PER_KEY = 60          -- observations kept per key and mode
Market.MAX_AGE = 30 * 86400      -- older ones are dropped
Market.REPEAT = 6 * 3600         -- the same sender within this time replaces their earlier observation
Market.MIN_N = 3                 -- fewer observations than this: no market rate yet

-- A small, stable hash of a name: enough to spot repeats, not enough to keep the name.
function Market.Hash(name)
  local h = 5381
  for i = 1, #(name or "") do h = (h * 33 + name:byte(i)) % 1000003 end
  return h
end

function Market.Observe(store, key, mode, role, copper, hash, now)
  if not (store and key and copper and copper > 0) then return false end
  mode = mode == "price" and "price" or "tip"
  store[key] = store[key] or {}
  local list = store[key][mode] or {}
  store[key][mode] = list
  for i = #list, 1, -1 do
    local o = list[i]
    if (hash and o.h == hash and now - o.t < Market.REPEAT) or now - o.t > Market.MAX_AGE then table.remove(list, i) end
  end
  list[#list + 1] = { t = now, c = copper, r = role, h = hash }
  while #list > Market.MAX_PER_KEY do table.remove(list, 1) end
  return true
end

local function Quantile(sorted, q)
  local pos = 1 + (#sorted - 1) * q
  local lo, hi = math.floor(pos), math.ceil(pos)
  return sorted[lo] + (sorted[hi] - sorted[lo]) * (pos - lo)
end

-- { n, median, p25, p75, low, high, asks } for key and mode, or nil with no recent observations.
function Market.Stats(store, key, mode, now)
  local list = store and store[key] and store[key][mode or "tip"]
  if not list then return nil end
  local values, asks = {}, 0
  for _, o in ipairs(list) do
    if now - o.t <= Market.MAX_AGE then
      values[#values + 1] = o.c
      if o.r == "ask" then asks = asks + 1 end
    end
  end
  if #values == 0 then return nil end
  table.sort(values)
  return { n = #values, median = Quantile(values, 0.5), p25 = Quantile(values, 0.25), p75 = Quantile(values, 0.75),
    low = values[1], high = values[#values], asks = asks }
end

-- Where an offer sits against the market: "above", "at" (within pct, e.g. 0.1 = 10%), "below", or
-- "unknown" (no offer, or too few observations). Also the difference as a fraction of the median.
function Market.Band(offer, stats, pct)
  if not offer or not stats or stats.n < Market.MIN_N or stats.median <= 0 then return "unknown" end
  local diff = (offer - stats.median) / stats.median
  if diff > (pct or 0.1) then return "above", diff end
  if diff < -(pct or 0.1) then return "below", diff end
  return "at", diff
end

-- A suggested minimum tip: the 25th percentile (you'd take about three offers in four), rounded to 10 silver.
function Market.Suggest(stats)
  if not stats or stats.n < Market.MIN_N then return nil end
  return math.max(0, math.floor(stats.p25 / 1000 + 0.5) * 1000)
end

-- Every key with tip observations, most observed first: { { key, stats } }.
function Market.Keys(store, now)
  local out = {}
  for key in pairs(store or {}) do
    local s = Market.Stats(store, key, "tip", now)
    if s then out[#out + 1] = { key = key, stats = s } end
  end
  table.sort(out, function(a, b) if a.stats.n ~= b.stats.n then return a.stats.n > b.stats.n end return a.key < b.key end)
  return out
end

return Market

-- Core/Market: the going rate for every opportunity, from tips and prices seen in chat (any profession,
-- not only yours), kept a year, with trends. No WoW API calls. Senders are kept only as a short hash, so a
-- player repeating the same ask counts once.
--   store[key] = { tip = { raw observations }, tipOld = { weekly buckets }, price = {...}, priceOld = {...} }
--   raw:    { t = time, c = copper, r = "ask"|"ad", h = senderHash, s = true when shared by another player }
--   bucket: { w = week start, c = median copper, n = observations } (raw older than RAW_AGE are folded in)
local _, ns = ...
ns = ns or _G.ns
local Market = {}
ns.Market = Market

local DAY = 86400
Market.MAX_PER_KEY = 300        -- raw observations kept per key and mode
Market.RAW_AGE = 30 * DAY       -- older raw observations fold into weekly buckets
Market.MAX_AGE = 365 * DAY      -- older than this is dropped
Market.REPEAT = 6 * 3600        -- the same sender within this time replaces their earlier observation
Market.MIN_N = 3                -- fewer observations than this: no market rate yet
Market.WINDOWS = { { key = "24h", secs = DAY }, { key = "7d", secs = 7 * DAY }, { key = "30d", secs = 30 * DAY },
  { key = "1y", secs = 365 * DAY } }
Market.DEFAULT_WINDOW = 30 * DAY

-- A small, stable hash of a name: enough to spot repeats, not enough to keep the name.
function Market.Hash(name)
  local h = 5381
  for i = 1, #(name or "") do h = (h * 33 + name:byte(i)) % 1000003 end
  return h
end

local function Median(values)
  table.sort(values)
  local n = #values
  if n == 0 then return nil end
  if n % 2 == 1 then return values[(n + 1) / 2] end
  return (values[n / 2] + values[n / 2 + 1]) / 2
end

-- Fold raw observations older than RAW_AGE into weekly buckets, and drop anything older than MAX_AGE.
function Market.Compact(entry, mode, now)
  local raw, old = entry[mode], entry[mode .. "Old"] or {}
  local weeks = {}
  for i = #(raw or {}), 1, -1 do
    local o = raw[i]
    if now - o.t > Market.RAW_AGE then
      table.remove(raw, i)
      if now - o.t <= Market.MAX_AGE then
        local w = o.t - o.t % (7 * DAY)
        weeks[w] = weeks[w] or {}
        table.insert(weeks[w], o.c)
      end
    end
  end
  for w, values in pairs(weeks) do
    local b
    for _, x in ipairs(old) do if x.w == w then b = x end end
    if b then -- merge into the existing week, weighting its median by its count
      local added = #values
      for _ = 1, math.min(b.n, 20) do values[#values + 1] = b.c end
      b.c, b.n = Median(values), b.n + added
    else
      old[#old + 1] = { w = w, c = Median(values), n = #values }
    end
  end
  for i = #old, 1, -1 do if now - old[i].w > Market.MAX_AGE then table.remove(old, i) end end
  if #old > 0 then entry[mode .. "Old"] = old end
end

-- Add one observation. `shared` marks one received from another player; `at` its time (default now).
-- Returns false for a duplicate or an unusable one.
function Market.Observe(store, key, mode, role, copper, hash, now, shared, at)
  if not (store and key and copper and copper > 0) then return false end
  mode = mode == "price" and "price" or "tip"
  at = at or now
  if at > now + 300 or now - at > Market.MAX_AGE then return false end
  store[key] = store[key] or {}
  local entry = store[key]
  local list = entry[mode] or {}
  entry[mode] = list
  for i = #list, 1, -1 do
    local o = list[i]
    if o.t == at and o.c == copper and o.h == hash then return false end -- already have it (sharing)
    if hash and o.h == hash and math.abs(at - o.t) < Market.REPEAT then
      if at < o.t then return false end -- a newer one from the same player is kept
      table.remove(list, i)
    end
  end
  list[#list + 1] = { t = at, c = copper, r = role, h = hash, s = shared or nil }
  table.sort(list, function(a, b) return a.t < b.t end)
  while #list > Market.MAX_PER_KEY do table.remove(list, 1) end
  Market.Compact(entry, mode, now)
  return true
end

-- Weighted quantile of { { c, w } } sorted by c.
local function Quantile(pairsList, total, q)
  if total == #pairsList then -- all weight 1: interpolate between neighbours
    local pos = 1 + (total - 1) * q
    local lo, hi = math.floor(pos), math.ceil(pos)
    return pairsList[lo][1] + (pairsList[hi][1] - pairsList[lo][1]) * (pos - lo)
  end
  local target, cum = q * total, 0
  for _, p in ipairs(pairsList) do
    cum = cum + p[2]
    if cum >= target then return p[1] end
  end
  return pairsList[#pairsList][1]
end

-- { n, median, p25, p75, low, high, asks, shared } over the last `window` seconds (default 30 days)
-- before `upto` (default now), or nil with nothing in it.
function Market.Stats(store, key, mode, now, window, upto)
  local entry = store and store[key]
  if not entry then return nil end
  mode = mode or "tip"
  upto = upto or now
  local from = upto - (window or Market.DEFAULT_WINDOW)
  local list, total, asks, shared = {}, 0, 0, 0
  for _, o in ipairs(entry[mode] or {}) do
    if o.t > from and o.t <= upto then
      list[#list + 1] = { o.c, 1 }; total = total + 1
      if o.r == "ask" then asks = asks + 1 end
      if o.s then shared = shared + 1 end
    end
  end
  for _, b in ipairs(entry[mode .. "Old"] or {}) do
    if b.w + 7 * DAY > from and b.w <= upto then list[#list + 1] = { b.c, b.n }; total = total + b.n end
  end
  if total == 0 then return nil end
  table.sort(list, function(a, b) return a[1] < b[1] end)
  return { n = total, median = Quantile(list, total, 0.5), p25 = Quantile(list, total, 0.25), p75 = Quantile(list, total, 0.75),
    low = list[1][1], high = list[#list][1], asks = asks, shared = shared }
end

-- The window's stats, and its change against the window before it (a fraction, nil without enough data).
function Market.Trend(store, key, mode, now, window)
  local cur = Market.Stats(store, key, mode, now, window)
  local prev = Market.Stats(store, key, mode, now, window, now - window)
  local change
  if cur and prev and cur.n >= Market.MIN_N and prev.n >= Market.MIN_N and prev.median > 0 then
    change = (cur.median - prev.median) / prev.median
  end
  return cur, change, prev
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

-- Every key with tip observations in the window, most observed first: { { key, stats } }.
function Market.Keys(store, now, window)
  local out = {}
  for key in pairs(store or {}) do
    local s = Market.Stats(store, key, "tip", now, window)
    if s then out[#out + 1] = { key = key, stats = s } end
  end
  table.sort(out, function(a, b) if a.stats.n ~= b.stats.n then return a.stats.n > b.stats.n end return a.key < b.key end)
  return out
end

return Market

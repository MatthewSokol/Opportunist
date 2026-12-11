-- Offline specs for Core/Market (`node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Market")
local Market = _G.ns.Market
local G = 10000

local function fill(values, now)
  local store = {}
  for i, g in ipairs(values) do Market.Observe(store, "cd:arcanite", "tip", "ask", g * G, Market.Hash("p" .. i), now) end
  return store
end

describe("Market.Observe", function()
  it("counts a repeated ask from the same player once", function()
    local store = {}
    Market.Observe(store, "cd:arcanite", "tip", "ask", 3 * G, Market.Hash("A"), 100)
    Market.Observe(store, "cd:arcanite", "tip", "ask", 4 * G, Market.Hash("A"), 200)
    assert.equals(1, #store["cd:arcanite"].tip)
    assert.equals(4 * G, store["cd:arcanite"].tip[1].c)
  end)
  it("keeps tips and prices apart, and ignores zero", function()
    local store = {}
    Market.Observe(store, "k", "price", "ad", 30 * G, 1, 100)
    Market.Observe(store, "k", "tip", "ask", 0, 2, 100)
    assert.equals(1, #store.k.price); assert.is_nil(store.k.tip and store.k.tip[1])
  end)
  it("drops old observations and caps the list", function()
    local store = {}
    Market.Observe(store, "k", "tip", "ask", G, 1, 0)
    Market.Observe(store, "k", "tip", "ask", G, 2, Market.MAX_AGE + 10)
    assert.equals(1, #store.k.tip)
    for i = 1, Market.MAX_PER_KEY + 5 do Market.Observe(store, "k", "tip", "ask", G, 100 + i, Market.MAX_AGE + 10) end
    assert.equals(Market.MAX_PER_KEY, #store.k.tip)
  end)
  it("never stores a name", function()
    local store = {}
    Market.Observe(store, "k", "tip", "ask", G, Market.Hash("Grimbold Stonebrook"), 1)
    assert.equals("number", type(store.k.tip[1].h))
  end)
end)

describe("Market.Stats and Band", function()
  local store = fill({ 2, 3, 4, 5, 6 }, 1000)
  local s = Market.Stats(store, "cd:arcanite", "tip", 1000)
  it("gives the median and quartiles", function()
    assert.equals(5, s.n); assert.equals(4 * G, s.median); assert.equals(3 * G, s.p25); assert.equals(5 * G, s.p75)
  end)
  it("bands an offer", function()
    assert.equals("above", (Market.Band(5 * G, s, 0.1)))
    assert.equals("at", (Market.Band(4.2 * G, s, 0.1)))
    assert.equals("below", (Market.Band(2 * G, s, 0.1)))
    local _, diff = Market.Band(3 * G, s, 0.1)
    assert.is_near(-0.25, diff, 0.001)
  end)
  it("says unknown without an offer or enough data", function()
    assert.equals("unknown", Market.Band(nil, s, 0.1))
    assert.equals("unknown", Market.Band(G, Market.Stats(fill({ 2, 3 }, 1), "cd:arcanite", "tip", 1), 0.1))
  end)
  it("suggests the 25th percentile, rounded", function()
    assert.equals(3 * G, Market.Suggest(s))
    assert.is_nil(Market.Suggest(nil))
  end)
  it("lists keys, most observed first", function()
    Market.Observe(store, "svc:water", "tip", "ask", G, 9, 1000)
    local keys = Market.Keys(store, 1000)
    assert.equals("cd:arcanite", keys[1].key); assert.equals("svc:water", keys[2].key)
  end)
end)

describe("Market history and trends", function()
  local DAY = 86400
  it("folds month-old observations into weekly buckets and keeps them a year", function()
    local store, now = {}, 400 * DAY
    for i = 1, 4 do Market.Observe(store, "k", "tip", "ask", i * G, 10 + i, now - 60 * DAY + i) end
    Market.Observe(store, "k", "tip", "ask", 9 * G, 99, now)
    assert.equals(1, #store.k.tip)
    assert.equals(4, store.k.tipOld[1].n)
    local year = Market.Stats(store, "k", "tip", now, 365 * DAY)
    assert.equals(5, year.n)
    assert.equals(1, Market.Stats(store, "k", "tip", now, 30 * DAY).n)
  end)
  it("drops what's older than a year", function()
    local store, now = {}, 800 * DAY
    Market.Observe(store, "k", "tip", "ask", G, 1, now - 400 * DAY)
    Market.Observe(store, "k", "tip", "ask", G, 2, now)
    assert.is_nil(store.k.tipOld)
  end)
  it("accepts a shared observation once, at its own time", function()
    local store, now = {}, 10 * DAY
    assert.is_true(Market.Observe(store, "k", "tip", "ask", 3 * G, 7, now, true, now - DAY))
    assert.is_false(Market.Observe(store, "k", "tip", "ask", 3 * G, 7, now, true, now - DAY))
    assert.is_true(store.k.tip[1].s)
    assert.is_false(Market.Observe(store, "k", "tip", "ask", 3 * G, 8, now, true, now + 3600)) -- from the future
  end)
  it("gives each window and its change against the window before", function()
    local store, now = {}, 100 * DAY
    for i = 1, 3 do Market.Observe(store, "k", "tip", "ask", 4 * G, i, now, false, now - 10 * DAY + i) end
    for i = 1, 3 do Market.Observe(store, "k", "tip", "ask", 5 * G, 10 + i, now, false, now - DAY + i) end
    local week, change = Market.Trend(store, "k", "tip", now, 7 * DAY)
    assert.equals(5 * G, week.median)
    assert.is_near(0.25, change, 0.001)
    local day, dayChange = Market.Trend(store, "k", "tip", now, DAY)
    assert.equals(3, day.n); assert.is_nil(dayChange)
  end)
end)

describe("Market price from bids and offers", function()
  local DAY = 86400
  local function book(bids, offers, now)
    local store, h = {}, 0
    for _, g in ipairs(bids) do h = h + 1; Market.Observe(store, "k", "tip", "ask", g * G, h, now, false, now - h) end
    for _, g in ipairs(offers) do h = h + 1; Market.Observe(store, "k", "tip", "ad", g * G, h, now, false, now - h) end
    return Market.Stats(store, "k", "tip", now), store
  end
  it("sits between what buyers bid and sellers ask, nearer the thin side", function()
    local s = book({ 3, 3, 3 }, { 5 }, 10 * DAY)
    assert.equals(3 * G, s.bid); assert.equals(5 * G, s.offer)
    assert.equals(3, s.bidN); assert.equals(1, s.offerN)
    assert.equals(math.floor(4.5 * G), s.price) -- three buyers to one seller: toward the seller's price
    s = book({ 3 }, { 5, 5, 5 }, 10 * DAY)
    assert.equals(math.floor(3.5 * G), s.price) -- three sellers to one buyer: toward the bid
  end)
  it("uses the one side it has", function()
    assert.equals(3 * G, book({ 3, 3, 3 }, {}, 10 * DAY).price)
    assert.equals(6 * G, book({}, { 6, 6 }, 10 * DAY).price)
  end)
  it("suggests from what buyers bid", function()
    local s = book({ 2, 3, 4, 5 }, { 9, 9, 9, 9 }, 10 * DAY)
    assert.equals(Market.Suggest(s), math.floor(s.bidP25 / 1000 + 0.5) * 1000)
    assert.truthy(Market.Suggest(s) < 4 * G)
  end)
  it("keeps bids and offers apart in old weekly buckets", function()
    local store, now = {}, 200 * DAY
    for i = 1, 3 do Market.Observe(store, "k", "tip", "ask", 3 * G, i, now - 60 * DAY) end
    for i = 1, 3 do Market.Observe(store, "k", "tip", "ad", 7 * G, 10 + i, now - 60 * DAY) end
    Market.Observe(store, "k", "tip", "ask", 3 * G, 99, now)
    local s = Market.Stats(store, "k", "tip", now, 365 * DAY)
    assert.equals(3 * G, s.bid); assert.equals(7 * G, s.offer); assert.equals(7, s.n)
  end)
  it("cuts a window into a series", function()
    local _, store = book({ 3, 3, 3 }, { 5 }, 10 * DAY)
    local series = Market.Series(store, "k", "tip", 10 * DAY, 7 * DAY, 7)
    assert.equals(7, #series)
    assert.truthy(series[7].stats); assert.is_nil(series[1].stats)
  end)
end)

describe("Market.Round", function()
  it("keeps 3 significant figures", function()
    assert.equals(165000, Market.Round(164723)) -- 16g 47s 23c -> 16g 50s
    assert.equals(42400, Market.Round(42350))   -- 4g 23s 50c -> 4g 24s
    assert.equals(1250000, Market.Round(1253300)) -- 125g 33s -> 125g
    assert.equals(5000, Market.Round(5000))     -- 50s stays
    assert.equals(87, Market.Round(87))         -- small amounts stay exact
  end)
  it("takes other precisions and leaves nothing alone", function()
    assert.equals(160000, Market.Round(164723, 2))
    assert.is_nil(Market.Round(nil)); assert.equals(0, Market.Round(0))
  end)
end)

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

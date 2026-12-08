-- Offline specs for Core/Profit (`node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Profit")
local Profit = _G.ns.Profit
local G = 10000
local arcanite = { output = 12360, makes = 1, mats = { { id = 12363, n = 1 }, { id = 12359, n = 1 } } }
local prices = { [12360] = 60 * G, [12363] = 30 * G, [12359] = 2 * G }
local function price(id) return prices[id] end

describe("Profit.For", function()
  it("sells after the AH cut, with every mat at AH price", function()
    local r = Profit.For(arcanite, price, function() return 0 end, 100 * G)
    assert.equals(57 * G, r.revenue); assert.equals(32 * G, r.cost); assert.equals(25 * G, r.profit)
    assert.equals(32 * G, r.buy); assert.equals(2, #r.shopping); assert.is_true(r.afford)
  end)
  it("only buys what the bags don't have", function()
    local r = Profit.For(arcanite, price, function(id) return id == 12363 and 1 or 0 end, 5 * G)
    assert.equals(2 * G, r.buy); assert.equals(1, #r.shopping); assert.is_true(r.afford)
    assert.equals(25 * G, r.profit) -- a crystal in your bags still counts at its AH price
  end)
  it("says why without prices or recipe details", function()
    local _, why = Profit.For({ output = 1 }, price, function() return 0 end, 0)
    assert.truthy(why:find("profession window"))
    prices[12359] = nil
    local r2, why2 = Profit.For(arcanite, price, function() return 0 end, 0)
    assert.is_nil(r2); assert.truthy(why2:find("reagent"))
    prices[12359] = 2 * G
  end)
end)

describe("Profit.Worth", function()
  local r = Profit.For(arcanite, price, function() return 0 end, 100 * G)
  it("has to beat the trade tip by the threshold", function()
    assert.is_true((Profit.Worth(r, 5 * G, 10 * G)))        -- 25g vs 10g tip: 15g better
    assert.is_false((Profit.Worth(r, 20 * G, 10 * G)))       -- only 15g better
    assert.is_true((Profit.Worth(r, 20 * G, nil)))           -- no trade rate: profit alone
  end)
  it("needs the money for the missing mats", function()
    local poor = Profit.For(arcanite, price, function() return 0 end, 10 * G)
    local ok, why = Profit.Worth(poor, 0, nil)
    assert.is_false(ok); assert.truthy(why:find("pay"))
  end)
end)

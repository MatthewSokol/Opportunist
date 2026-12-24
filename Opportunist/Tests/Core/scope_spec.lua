-- Offline specs for Core/Scope (`node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Scope")
local Scope = _G.ns.Scope

describe("Scope", function()
  it("reads the ruleset from a realm name", function()
    assert.equals("PvE", Scope.Ruleset("Testrealm 7 PvE"))
    assert.equals("PvP", Scope.Ruleset("Testrealm8PvP"))
    assert.equals("RPPvP", Scope.Ruleset("Testrealm 2 RP-PvP"))
    assert.is_nil(Scope.Ruleset("Testrealm"))
    assert.is_nil(Scope.Ruleset(nil))
  end)
  it("falls back to the game's ruleset, then the realm, then unknown", function()
    assert.equals("PvP", Scope.Key("Testrealm 8 PvP", "PvE"))
    assert.equals("HC", Scope.Key("Testrealm", "HC"))
    assert.equals("Testrealm", Scope.Key("Test'realm", nil))
    assert.equals("unknown", Scope.Key("", nil))
  end)
  it("keeps each market apart", function()
    local m = {}
    Scope.Store(m, "PvP").x = 1
    assert.is_nil(Scope.Store(m, "PvE").x)
    assert.equals(1, Scope.Store(m, "PvP").x)
  end)
  it("merges and counts, weekly buckets by their count", function()
    local into = { a = { tip = { { t = 5, c = 1 } } } }
    local from = { a = { tip = { { t = 3, c = 2 } }, tipOld = { { w = 1, c = 3, n = 4 } } }, b = { price = { { t = 9, c = 9 } } } }
    assert.equals(6, Scope.Count(from))
    assert.equals(6, Scope.Merge(into, from))
    assert.equals(3, into.a.tip[1].t); assert.equals(5, into.a.tip[2].t)
    assert.equals(4, into.a.tipOld[1].n); assert.equals(9, into.b.price[1].c)
  end)
end)

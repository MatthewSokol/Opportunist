-- Offline specs for Core/Rules (`node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Market"); require("Core.Rules")
local Rules = _G.ns.Rules
local G = 10000

local function settings(change)
  local function copy(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and copy(v) or v end return c end
  local s = copy(Rules.DEFAULTS)
  if change then change(s) end
  return s
end
local market = { n = 5, median = 4 * G, price = 4 * G, p25 = 3 * G, p75 = 5 * G }
local function ctx(o)
  local c = { match = { key = "cd:arcanite", kind = "cd", mine = true }, offer = 5 * G, stats = market,
    tier = "nearby", solo = true, ready = true, inCity = true }
  for k, v in pairs(o or {}) do c[k] = v end
  return c
end

describe("Rules.Decide conditions", function()
  it("skips what you can't do", function()
    assert.equals("you can't do it", Rules.Decide(ctx({ match = { key = "cd:arcanite", kind = "cd", mine = false } }), settings()).why)
  end)
  it("only cooldowns skips crafts but not cooldowns or services", function()
    local s = settings(function(s) s.onlyCooldowns = true end)
    assert.equals("only cooldowns", Rules.Decide(ctx({ match = { key = "craft:1", kind = "craft", mine = true } }), s).why)
    assert.is_not_nil(Rules.Decide(ctx(), s).action)
    assert.is_not_nil(Rules.Decide(ctx({ match = { key = "svc:water", kind = "service", service = "water", mine = true } }), s).action)
  end)
  it("water and ports have their own switches", function()
    local s = settings(function(s) s.watch.ports = false end)
    assert.equals("ports is switched off", Rules.Decide(ctx({ match = { key = "port:uc", kind = "service", service = "ports", mine = true } }), s).why)
    assert.is_not_nil(Rules.Decide(ctx({ match = { key = "svc:water", kind = "service", service = "water", mine = true } }), s).action)
  end)
  it("needs a city, closeness, no group and readiness", function()
    assert.equals("you're not in a city", Rules.Decide(ctx({ inCity = false }), settings()).why)
    assert.equals("too far: world", Rules.Decide(ctx({ tier = "world" }), settings()).why)
    assert.equals("you're in a group", Rules.Decide(ctx({ solo = false }), settings()).why)
    assert.equals("on cooldown", Rules.Decide(ctx({ ready = false, readyWhy = "on cooldown" }), settings()).why)
    assert.equals("in combat", Rules.Decide(ctx({ busy = "in combat" }), settings()).why)
  end)
end)

describe("Rules.Decide reactions", function()
  it("over market, nearby and solo: auto, once auto-send is on", function()
    assert.equals("popup", Rules.Decide(ctx(), settings()).action)
    local on = settings(function(s) s.auto.enabled = true end)
    local d = Rules.Decide(ctx(), on)
    assert.equals("auto", d.action); assert.equals("above", d.band)
  end)
  it("auto falls back to a popup when not nearby", function()
    local on = settings(function(s) s.auto.enabled = true end)
    local d = Rules.Decide(ctx({ tier = "trade" }), on)
    assert.equals("popup", d.action); assert.equals("not close enough to send by itself", d.autoWhy)
  end)
  it("at or below market: popup with the difference", function()
    local d = Rules.Decide(ctx({ offer = 3 * G }), settings())
    assert.equals("popup", d.action); assert.equals("below", d.band)
    assert.equals("25% below market (4g)", Rules.Describe(d, market, function(c) return math.floor(c / G) .. "g" end))
    assert.equals("at", Rules.Decide(ctx({ offer = 4 * G }), settings()).band)
  end)
  it("under the minimum tip: the underMin reaction", function()
    local s = settings(function(s) s.minTip.cd = 4 * G end)
    local d = Rules.Decide(ctx({ offer = 2 * G }), s)
    assert.is_true(d.underMin); assert.equals("ignore", d.action)
    local c = ctx({ noTip = true }); c.offer = nil
    assert.equals("ignore", Rules.Decide(c, s).action)
  end)
  it("a per-item override beats the category minimum", function()
    local s = settings(function(s) s.minTip.cd = 4 * G; s.tipOverrides["cd:arcanite"] = G end)
    assert.equals(G, (Rules.MinTip(s, { key = "cd:arcanite", kind = "cd" })))
    assert.is_false(Rules.Decide(ctx({ offer = 2 * G }), s).underMin)
  end)
  it("no amount offered: the unknown reaction", function()
    local c = ctx(); c.offer = nil
    local d = Rules.Decide(c, settings())
    assert.equals("unknown", d.band); assert.equals("popup", d.action); assert.is_false(d.underMin)
  end)
end)

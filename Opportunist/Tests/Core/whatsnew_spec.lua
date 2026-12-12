-- Offline specs for Core/WhatsNew (`node tools/run.js specs`): the highlights table and which popup shows.
_G.ns = _G.ns or {}
require("Core.WhatsNew")
local W, list = _G.ns.WhatsNewLogic, _G.ns.WhatsNew

describe("the highlights table", function()
  it("is newest first, X.Y.Z, short lines", function()
    local bad = W.Check(list)
    assert.equals(0, #bad, table.concat(bad, "; "))
  end)
  it("catches a bad table", function()
    local bad = W.Check({ { v = "1.0.0", "a" }, { v = "1.2.0", ("x"):rep(91) }, { v = "v2" } }, "0.9.0")
    assert.equals(4, #bad) -- order, a long line, "v2", newer than the TOC
  end)
end)

describe("W.Pick", function()
  local L = { { v = "0.3.0", "c" }, { v = "0.2.0", "b" } }
  it("welcomes a fresh install and remembers the running version", function()
    local kind, _, keep = W.Pick(L, nil, "0.3.0", true)
    assert.equals("welcome", kind); assert.equals("0.3.0", keep)
  end)
  it("shows every version since the last one seen", function()
    local kind, since = W.Pick(L, "0.1.2", "0.3.0", false)
    assert.equals("whatsnew", kind); assert.equals(2, #since)
    kind, since = W.Pick(L, "0.2.0", "0.3.0", false)
    assert.equals(1, #since); assert.equals("0.3.0", since[1].v)
  end)
  it("an upgrade from before the popup existed shows everything", function()
    assert.equals("whatsnew", (W.Pick(L, nil, "0.3.0", false)))
  end)
  it("shows nothing once seen, or for a fix-only patch", function()
    assert.is_nil((W.Pick(L, "0.3.0", "0.3.0", false)))
    assert.is_nil((W.Pick(L, "0.3.0", "0.3.1", false)))
  end)
  it("a dev build compares X.Y.Z only and remembers the newest highlight", function()
    local kind, _, keep = W.Pick(L, "0.2.0", "v0.2.0-12-gabc1234", false)
    assert.equals("whatsnew", kind); assert.equals("0.3.0", keep)
    assert.is_nil((W.Pick(L, keep, "v0.2.0-13-gdef5678", false)))
  end)
end)

describe("W.Lines", function()
  it("keeps three a version and eight in all", function()
    local many = {}
    for i = 9, 1, -1 do many[#many + 1] = { v = "0." .. i .. ".0", "a", "b", "c", "d" } end
    local lines, more = W.Lines(many)
    assert.equals(8, #lines); assert.is_true(more); assert.equals("0.9.0", lines[1].v)
  end)
end)

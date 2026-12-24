-- Offline specs for Core/Wire (`node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Wire")
local Wire = _G.ns.Wire
local NOW = 2000000000

local function obs(i) return { key = "cd:arcanite", mode = "tip", role = "ask", c = 30000 + i, h = 1234, t = NOW - i } end

describe("Wire", function()
  it("packs and unpacks observations", function()
    local msgs = Wire.Pack({ obs(1), { key = "port:uc", mode = "price", role = "ad", c = 5000, h = 7, t = NOW } })
    assert.equals(1, #msgs)
    local kind, list = Wire.Unpack(msgs[1], NOW)
    assert.equals("obs", kind); assert.equals(2, #list)
    assert.equals("cd:arcanite", list[1].key); assert.equals(30001, list[1].c); assert.equals(NOW - 1, list[1].t)
    assert.equals("price", list[2].mode); assert.equals("ad", list[2].role)
  end)
  it("splits into messages under the size limit", function()
    local many = {}
    for i = 1, 30 do many[i] = obs(i) end
    local msgs = Wire.Pack(many)
    assert.truthy(#msgs > 1)
    local total = 0
    for _, m in ipairs(msgs) do assert.truthy(#m <= Wire.MAX_LEN); total = total + #select(2, Wire.Unpack(m, NOW)) end
    assert.equals(30, total)
  end)
  it("carries the sender's ruleset in every message, within the size limit", function()
    local many = {}
    for i = 1, 30 do many[i] = obs(i) end
    local total = 0
    for _, m in ipairs(Wire.Pack(many, "RPPvP")) do
      local kind, list, scope = Wire.Unpack(m, NOW)
      assert.equals("obs", kind); assert.equals("RPPvP", scope); assert.truthy(#m <= Wire.MAX_LEN)
      total = total + #list
    end
    assert.equals(30, total)
    assert.is_nil((select(3, Wire.Unpack(Wire.Pack({ obs(1) })[1], NOW))))
  end)
  it("reads a request", function()
    local kind, since = Wire.Unpack(Wire.Request(NOW - 50), NOW)
    assert.equals("req", kind); assert.equals(NOW - 50, since)
  end)
  it("drops bad entries and keeps the good ones", function()
    local _, list = Wire.Unpack("1Ohack:x,t,a,100,1," .. NOW .. ";cd:arcanite,t,a,0,1," .. NOW ..
      ";cd:arcanite,t,a,999999999999,1," .. NOW .. ";cd:arcanite,t,a,100,1," .. (NOW + 9999) ..
      ";cd:arcanite,x,a,100,1," .. NOW .. ";cd:arcanite,t,a,100,1," .. NOW, NOW)
    assert.equals(1, #list)
  end)
  it("ignores other formats and caps what it reads", function()
    assert.is_nil(Wire.Unpack("hello", NOW))
    assert.is_nil(Wire.Unpack("2Oanything", NOW))
    local many = {}
    for i = 1, 6 do many[i] = obs(i) end
    local _, list = Wire.Unpack(Wire.Pack(many)[1], NOW, 3)
    assert.equals(3, #list)
  end)
end)

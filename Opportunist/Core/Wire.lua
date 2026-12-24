-- Core/Wire: market observations as addon messages between players who have Opportunist. No WoW API calls.
--   "1O" .. "key,m,r,copper,hash,time;key,m,r,..."   observations (m: t tip, p price; r: a ask, d ad)
--   An entry "@PvP" first names the sender's ruleset. Builds before 1.1.0 send none, and skip it as a bad entry.
--   "1Q" .. since                                    "send me what you've seen since this time"
-- Every field is checked on the way in: a bad entry is dropped, never stored.
local _, ns = ...
ns = ns or _G.ns
local Wire = {}
ns.Wire = Wire

Wire.PREFIX = "OppMkt"
Wire.MAX_LEN = 250
Wire.MAX_COPPER = 10000 * 10000 -- 10,000 gold
local KINDS = { cd = true, craft = true, item = true, port = true, svc = true, prof = true }

local function Entry(o)
  return ("%s,%s,%s,%d,%d,%d"):format(o.key, o.mode == "price" and "p" or "t", o.role == "ad" and "d" or "a",
    math.floor(o.c), math.floor(o.h or 0), math.floor(o.t))
end

-- Observations { key, mode, role, c, h, t } -> a list of messages, each at most MAX_LEN characters, each
-- starting with the sender's ruleset when given.
function Wire.Pack(list, scope)
  local HEAD = "1O" .. (scope and ("@" .. scope .. ";") or "")
  local out, cur = {}, HEAD
  for _, o in ipairs(list) do
    local e = Entry(o)
    if #cur + #e + 1 > Wire.MAX_LEN and cur ~= HEAD then out[#out + 1] = cur; cur = HEAD end
    cur = cur .. (cur == HEAD and "" or ";") .. e
  end
  if cur ~= HEAD then out[#out + 1] = cur end
  return out
end

function Wire.Request(since) return "1Q" .. math.floor(since or 0) end

local function Valid(key, m, r, c, h, t, now)
  local kind, id = (key or ""):match("^(%a+):([%w]+)$")
  if not (kind and KINDS[kind] and #key <= 40) then return nil end
  c, h, t = tonumber(c), tonumber(h), tonumber(t)
  if not (c and c >= 1 and c <= Wire.MAX_COPPER and c == math.floor(c)) then return nil end
  if not (h and h >= 0 and h < 1000003) then return nil end
  if not (t and t <= now + 300 and t > now - 366 * 86400) then return nil end
  if (m ~= "t" and m ~= "p") or (r ~= "a" and r ~= "d") then return nil end
  return { key = key, mode = m == "p" and "price" or "tip", role = r == "d" and "ad" or "ask", c = c, h = h, t = t }
end

-- A message -> ("obs", { observations }, ruleset or nil) or ("req", since) or nil. At most `limit` observations are read.
function Wire.Unpack(msg, now, limit)
  if type(msg) ~= "string" or #msg > 255 then return nil end
  local kind, body = msg:match("^1([OQ])(.*)$")
  if kind == "Q" then
    local since = tonumber(body)
    return since and "req" or nil, since
  end
  if kind ~= "O" then return nil end
  local out = {}
  for e in body:gmatch("[^;]+") do
    local key, m, r, c, h, t = e:match("^([^,]+),(%a),(%a),(%d+),(%d+),(%d+)$")
    local o = key and Valid(key, m, r, c, h, t, now)
    if o then out[#out + 1] = o end
    if #out >= (limit or 50) then break end
  end
  return "obs", out, body:match("^@(%w+)")
end

return Wire

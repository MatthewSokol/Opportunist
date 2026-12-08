-- Core/Parse: reads one chat message. Is it someone asking (a customer) or advertising (another crafter)?
-- What does it offer (a tip, or a price), which items or spells does it link, how many stacks? No WoW API calls.
local _, ns = ...
ns = ns or _G.ns
local Parse = {}
ns.Parse = Parse

local function Esc(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end

-- Start and end of `phrase` as whole words in `text`, or nil.
function Parse.Find(text, phrase, init)
  return text:find("%f[%w]" .. Esc(phrase) .. "%f[%W]", init)
end
function Parse.Has(text, phrase) return Parse.Find(text, phrase) ~= nil end

local ASK = { "lf", "lfa", "looking for", "need", "needs", "needing", "wtb", "anyone", "any1", "who can", "can someone",
  "can anyone", "can any", "somebody", "someone", "who has", "any chance", "pls", "please", "plz", "can you", "could you",
  "do you", "wtt" }
local AD = { "lfw", "lf work", "wts", "selling", "can craft", "can make", "i can do", "i make", "i craft", "offering",
  "your mats", "ur mats", "yo mats", "my services", "tips appreciated", "free of charge" }
local TIP = { "tip", "tips", "tipping", "tipped", "will pay", "pay", "paying", "fee", "reward", "for your time" }

-- Money in copper from the first amount in `text`: "5g", "5 gold", "2g50s", "50s", "tip 5" (gold), or nil.
function Parse.Money(text)
  local best, bestAt
  local function try(at, copper) if at and copper and (not bestAt or at < bestAt) then best, bestAt = copper, at end end
  local s, _, g, sv = text:find("(%d+)%s*g%s*(%d+)%s*s%f[%A]")
  try(s, s and (tonumber(g) * 10000 + tonumber(sv) * 100))
  s, _, g = text:find("(%d+%.?%d*)%s*g%f[%A]"); try(s, g and tonumber(g) and tonumber(g) * 10000)
  s, _, g = text:find("(%d+%.?%d*)%s*gold"); try(s, g and tonumber(g) and tonumber(g) * 10000)
  s, _, sv = text:find("(%d+)%s*s%f[%A]"); try(s, sv and tonumber(sv) * 100)
  s, _, sv = text:find("(%d+)%s*silver"); try(s, sv and tonumber(sv) * 100)
  if not best then
    s, _, g = text:find("tip%a*%s+(%d+)%f[%D]"); try(s, g and tonumber(g) * 10000)
    s, _, g = text:find("(%d+)%s+tip"); try(s, g and tonumber(g) * 10000)
  end
  return best and math.floor(best + 0.5) or nil
end

-- Stacks wanted: "2 stacks" -> 2; "40 water" -> 2 (20 a stack); "1 water" -> 1. nil when not said.
function Parse.Stacks(text)
  local n = text:match("(%d+)%s*stacks?%f[%A]") or text:match("(%d+)%s*x%s*stacks?")
  if n then return tonumber(n) end
  n = tonumber(text:match("(%d+)%s*x?%s*water"))
  if n then return n <= 5 and n or math.ceil(n / 20) end
end

-- The parts of one message. `raw` may hold item, spell and enchant links.
function Parse.Message(raw)
  local p = { items = {}, spells = {}, linkNames = {} }
  for id in raw:gmatch("|Hitem:(%d+)") do p.items[#p.items + 1] = tonumber(id) end
  for kind, id in raw:gmatch("|H(%a+):(%d+)") do
    if kind == "spell" or kind == "enchant" then p.spells[#p.spells + 1] = tonumber(id) end
  end
  local text = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[?(.-)%]?|h", function(name)
    p.linkNames[#p.linkNames + 1] = name:lower(); return name
  end):gsub("|T.-|t", "")
  text = " " .. text:lower():gsub("[%*%!%?,;:\"%(%)<>]", " "):gsub("%s+", " ") .. " "
  p.text = text

  local function any(list) for _, w in ipairs(list) do if Parse.Has(text, w) then return w end end end
  local ad, ask = any(AD), any(ASK)
  if ad then p.role = "ad" -- "lf work", "wts": another crafter, even when ask words appear too
  elseif ask then p.role = "ask" end
  p.tipWord = any(TIP) ~= nil
  p.amount = Parse.Money(text)
  if text:find("no tip") or text:find("without tip") then p.amount, p.noTip = 0, true end
  if p.amount then
    local selling = Parse.Has(text, "wtb") or Parse.Has(text, "wts") or Parse.Has(text, "selling")
    p.mode = (selling and not p.tipWord) and "price" or "tip"
  end
  p.stacks = Parse.Stacks(text)
  return p
end

return Parse

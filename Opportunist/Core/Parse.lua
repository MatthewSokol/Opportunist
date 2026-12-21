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
-- "anyone need water?" and "who wants a port" offer something: they beat the ask words ("anyone", "need").
local AD = { "lfw", "lf work", "wts", "selling", "can craft", "can make", "i can do", "i make", "i craft", "offering",
  "anyone need", "anyone needs", "anyone needing", "any1 need", "anybody need", "anyone want", "anyone wants",
  "anybody want", "who needs", "who wants", "who else needs", "giving away", "handing out",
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

-- The level of water asked for, or nil: "lvl 55 water", "water lvl 45", "55 water" (a water's level, not
-- a count: 5, 15, ... 55), or its name ("crystal water" -> 55).
local WATER_NAMES = { crystal = 55, sparkling = 45, mineral = 35, spring = 25, purified = 15, fresh = 5 }
local WATER_LEVELS = { [5] = true, [15] = true, [25] = true, [35] = true, [45] = true, [55] = true }
Parse.WATER_LEVELS = WATER_LEVELS
function Parse.WaterLevel(text)
  if not (Parse.Has(text, "water") or Parse.Has(text, "wata")) then return nil end
  for name, level in pairs(WATER_NAMES) do if Parse.Has(text, name .. " water") then return level end end
  local n = text:match("%f[%w]lv?l%s*(%d+)") or text:match("%f[%w]level%s*(%d+)") or text:match("%f[%d](%d+)%s*lv?l%f[%W]")
    or text:match("%f[%d](%d+)%s*level%f[%W]")
  if n then return tonumber(n) end
  n = tonumber(text:match("%f[%d](%d+)%s*water") or text:match("%f[%d](%d+)%s*mage%s+water"))
  if n and WATER_LEVELS[n] then return n end
  -- "55+ water", "water 55", "water (55)", "water 60+": a level, as long as no g, s or "stacks" follows.
  -- "60 water" alone stays a count (3 stacks).
  n = text:match("%f[%d](%d+)%+%s*water") or text:match("%f[%d](%d+)%+%s*mage%s+water")
  if not n then
    local num, after = text:match("water%s*[%(%[]?%s*(%d+)%+?%s*[%)%]]?%f[%W](.*)$")
    if num and not (after:match("^%s*x") or after:match("^%s*stacks?%f[%A]")) then n = num end
  end
  -- A level last in a water ask: "wtb 2 stacks of mage water and food please, (55)" (parentheses read as spaces).
  if not n then n = text:match("%s(%d+)%+?%s*$") end
  n = tonumber(n)
  if n and (WATER_LEVELS[n] or n == 60) then return n end
  -- "water for 55", "water for my 30": the asker's level.
  n = tonumber(text:match("water%s+for%s+m?y?%s*(%d+)%+?%f[%W]"))
  if n and n >= 1 and n <= 60 then return n end
end

-- Stacks wanted: "2 stacks" -> 2; "40 water" -> 2 (20 a stack); "1 water" -> 1. nil when not said.
function Parse.Stacks(text)
  local n = text:match("(%d+)%s*stacks?%f[%A]") or text:match("(%d+)%s*x%s*stacks?")
  if n then return tonumber(n) end
  n = tonumber(text:match("(%d+)%s*x?%s*water"))
  if n and WATER_LEVELS[n] and not text:find(n .. "%s*x") then return nil end -- "55 water" is a level
  if n then return n <= 5 and n or math.ceil(n / 20) end
end

-- Who brings the materials: "buyer" (the customer hands them over and pays a fee or tip) or "seller"
-- (the crafter supplies them; the amount is a full price). The same words mean opposite things from a customer
-- and from a crafter ("your mats" from a crafter means the buyer's; from a customer, the crafter's).
local MATS = {
  { "mats included", "seller" }, { "incl mats", "seller" }, { "including mats", "seller" }, { "mats incl", "seller" },
  { "with mats", "seller" }, { "w/ mats", "seller" }, { "w mats", "seller" }, { "no mats needed", "seller" },
  { "no mats", "seller", ask = "seller" }, { "dont have mats", "seller" }, { "don't have mats", "seller" },
  { "need mats", "seller" }, { "need the mats", "seller" }, { "full price", "seller" },
  { "bring mats", "buyer" }, { "bring your mats", "buyer" }, { "bring ur mats", "buyer" }, { "bring your own", "buyer" },
  { "have mats", "buyer", ad = "seller" }, { "have the mats", "buyer", ad = "seller" }, { "got mats", "buyer", ad = "seller" },
  { "mats provided", "buyer" }, { "provide mats", "buyer" }, { "own mats", "buyer" }, { "i have mats", "buyer" },
  { "my mats", "buyer", ad = "seller" }, { "your mats", "seller", ad = "buyer" }, { "ur mats", "seller", ad = "buyer" },
  { "yo mats", "seller", ad = "buyer" }, { "w/o mats", "seller", ad = "buyer" }, { "without mats", "seller", ad = "buyer" },
}
-- Words for the work itself: whoever asks for a transmute or a craft brings what it's made from.
local WORK = { "transmute", "transmutes", "transmuting", "xmute", "xmutes", "tm", "tms", "cd", "cds", "cooldown",
  "craft", "crafts", "crafting", "crafter", "make", "makes", "making", "enchant", "enchants", "enchanting", "service" }
function Parse.Mats(text, role)
  local best, bestLen
  for _, m in ipairs(MATS) do
    if Parse.Has(text, m[1]) and (not bestLen or #m[1] > bestLen) then
      best, bestLen = (role == "ad" and m.ad) or (role == "ask" and m.ask) or m[2], #m[1]
    end
  end
  return best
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
  local function Norm(s) return " " .. s:lower():gsub("[%*%!%?,;:\"%(%)<>]", " "):gsub("%s+", " ") .. " " end
  text = Norm(text)
  p.text = text
  -- The words outside links: a link is matched by its id, not by the words of its name.
  p.plain = Norm(raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h.-|h", " "):gsub("|T.-|t", ""))

  local function any(list) for _, w in ipairs(list) do if Parse.Has(text, w) then return w end end end
  local ad, ask = any(AD), any(ASK)
  if ad then p.role = "ad" -- "lf work", "wts": another crafter, even when ask words appear too
  elseif ask then p.role = "ask" end
  p.tipWord = any(TIP) ~= nil
  p.amount = Parse.Money(text)
  if text:find("no tip") or text:find("without tip") then p.amount, p.noTip = 0, true end
  -- Who brings the mats: said outright, or else asking for the work ("WTB arcanite xmute", "LF craft") or a
  -- tip means the buyer's, and buying or selling the thing itself ("WTS arcanite bar 50g") the seller's.
  -- mode "tip" is a fee on the buyer's mats, "price" a full price on the seller's.
  p.mats = Parse.Mats(text, p.role)
  if not p.mats then
    local trading = Parse.Has(text, "wtb") or Parse.Has(text, "wts") or Parse.Has(text, "selling")
    local work = false
    for _, w in ipairs(WORK) do if Parse.Has(text, w) then work = true; break end end
    p.mats = (trading and not p.tipWord and not work) and "seller" or "buyer"
    p.matsSaid = false
  else p.matsSaid = true end
  if p.amount then p.mode = p.mats == "seller" and "price" or "tip" end
  p.stacks = Parse.Stacks(text)
  p.waterLevel = Parse.WaterLevel(text)
  return p
end

return Parse

-- This character's recipes, read from the profession window each time it opens (Forever has the modern
-- C_TradeSkillUI). Saved per character, so "only what I can already do" works without the window open.
local _, ns = ...
local TS = C_TradeSkillUI
local Catalog = ns.Catalog

ns.CHAR_DEFAULTS.recipes = {}  -- [recipeID] = { name, output, prof, cd, and for a cooldown: mats = { { id, n } }, makes }
ns.CHAR_DEFAULTS.profs = {}    -- [profession key] = true
ns.CHAR_DEFAULTS.cdReady = {}  -- [recipeID] = time() when its cooldown ends, as last seen in the window

-- The open profession's name, lowercased ("alchemy"). Clients differ: the modern info tables first, then
-- GetTradeSkillLine, whose name is the first string it returns (Forever returns it before the skill rank).
local function FirstString(ok, ...)
  if not ok then return nil end
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if type(v) == "string" and v ~= "" then return v end
  end
end
local function ProfessionKey()
  for _, fn in ipairs({ "GetBaseProfessionInfo", "GetChildProfessionInfo" }) do
    if TS and TS[fn] then
      local ok, info = pcall(TS[fn])
      local name = ok and type(info) == "table" and (info.parentProfessionName or info.professionName)
      if type(name) == "string" and name ~= "" then return name:lower() end
    end
  end
  local line = (TS and TS.GetTradeSkillLine) or rawget(_G, "GetTradeSkillLine")
  local name = line and FirstString(pcall(line))
  return name and name:lower() or nil
end
ns.ProfessionKey = ProfessionKey

local lastScan
local function Scan()
  if not (TS and TS.GetAllRecipeIDs and TS.GetRecipeInfo) then return end
  if TS.IsTradeSkillLinked and TS.IsTradeSkillLinked() then return end -- someone else's profession
  ns.LagCount("recipe_scan")
  local cdb = ns.CharDB()
  local prof = ProfessionKey()
  local seen, count = {}, 0
  for _, id in ipairs(TS.GetAllRecipeIDs() or {}) do
    local info = TS.GetRecipeInfo(id)
    if info and info.learned and info.name then
      local s = TS.GetRecipeSchematic and select(2, pcall(TS.GetRecipeSchematic, id, false))
      local cd = Catalog.CooldownForRecipe(info.name)
      cdb.recipes[id] = { name = info.name, output = type(s) == "table" and s.outputItemID or nil, prof = prof, cd = cd and cd.key }
      if cd and type(s) == "table" then -- what a cooldown takes and makes, for the AH check (CdProfit.lua)
        local mats = {}
        for _, slot in ipairs(s.reagentSlotSchematics or {}) do
          local basic = not (Enum and Enum.CraftingReagentType) or slot.reagentType == nil or slot.reagentType == Enum.CraftingReagentType.Basic
          local item = slot.reagents and slot.reagents[1] and slot.reagents[1].itemID
          if basic and item and (slot.quantityRequired or 0) > 0 then mats[#mats + 1] = { id = item, n = slot.quantityRequired } end
        end
        cdb.recipes[id].mats, cdb.recipes[id].makes = mats, s.quantityMin or 1
      end
      seen[id] = true
      count = count + 1
      if TS.GetRecipeCooldown then
        local ok, left = pcall(TS.GetRecipeCooldown, id)
        if ok and type(left) == "number" then cdb.cdReady[id] = left > 0 and (time() + left) or nil end
      end
    end
  end
  if count == 0 then return end
  if prof then
    cdb.profs[prof] = true
    for id, r in pairs(cdb.recipes) do if r.prof == prof and not seen[id] then cdb.recipes[id] = nil end end -- unlearned
  end
  -- The list updates every few seconds while the window is open: report a scan only when it changed.
  local sig = (prof or "?") .. count
  if sig ~= lastScan then
    lastScan = sig
    ns.Log("verbose", "read %d recipes (%s)", count, prof or "?")
    ns.Journal("recipes-read", prof ~= nil, count .. " " .. (prof or "?"))
  end
end

local pending = false
local function ScanSoon()
  if pending then return end
  pending = true
  C_Timer.After(0.5, function() pending = false; Scan() end)
end
ns.ScanRecipes = Scan

-- What Core/Match needs to know about this character.
function ns.Known()
  if ns.demo then return ns.demo.known end -- the tour's made-up mage alchemist
  local cdb = ns.CharDB()
  local class = select(2, UnitClass("player"))
  local water = 0 -- the level of the best water this character conjures
  if class == "MAGE" then
    for _, w in ipairs(Catalog.WATER) do
      if (IsPlayerSpell and IsPlayerSpell(w.spell)) or (IsSpellKnown and IsSpellKnown(w.spell)) then water = w.level end
    end
  end
  return { recipes = cdb.recipes, profs = cdb.profs, class = class, faction = UnitFactionGroup("player"), waterLevel = water }
end

ns.AddCommand("recipes", function()
  local cdb, byProf, cds = ns.CharDB(), {}, {}
  for _, r in pairs(cdb.recipes) do
    byProf[r.prof or "?"] = (byProf[r.prof or "?"] or 0) + 1
    if r.cd then cds[#cds + 1] = Catalog.Label("cd:" .. r.cd) end
  end
  local parts = {}
  for p, n in pairs(byProf) do parts[#parts + 1] = p .. " " .. n end
  if #parts == 0 then ns.Print("No recipes yet: open each profession window once on this character."); return end
  table.sort(parts); table.sort(cds)
  ns.Print("recipes known: %s. Cooldowns: %s.", table.concat(parts, ", "), #cds > 0 and table.concat(cds, ", ") or "none")
end, "/opp recipes - what this character can craft (open each profession once)")

local f = CreateFrame("Frame")
f:SetScript("OnEvent", ScanSoon)
ns.RegisterEvents(f, { "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE" })

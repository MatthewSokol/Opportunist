-- This character's recipes, read from the profession window each time it opens (Forever has the modern
-- C_TradeSkillUI). Saved per character, so "only what I can already do" works without the window open.
local _, ns = ...
local TS = C_TradeSkillUI
local Catalog = ns.Catalog

ns.CHAR_DEFAULTS.recipes = {}  -- [recipeID] = { name, output, prof, cd }
ns.CHAR_DEFAULTS.profs = {}    -- [profession key] = true
ns.CHAR_DEFAULTS.cdReady = {}  -- [recipeID] = time() when its cooldown ends, as last seen in the window

local function ProfessionKey()
  if not (TS and TS.GetTradeSkillLine) then return nil end
  local ok, _, name = pcall(TS.GetTradeSkillLine)
  return ok and type(name) == "string" and name ~= "" and name:lower() or nil
end

local function Scan()
  if not (TS and TS.GetAllRecipeIDs and TS.GetRecipeInfo) then return end
  if TS.IsTradeSkillLinked and TS.IsTradeSkillLinked() then return end -- someone else's profession
  local cdb = ns.CharDB()
  local prof = ProfessionKey()
  local seen, count = {}, 0
  for _, id in ipairs(TS.GetAllRecipeIDs() or {}) do
    local info = TS.GetRecipeInfo(id)
    if info and info.learned and info.name then
      local s = TS.GetRecipeSchematic and select(2, pcall(TS.GetRecipeSchematic, id, false))
      local cd = Catalog.CooldownForRecipe(info.name)
      cdb.recipes[id] = { name = info.name, output = type(s) == "table" and s.outputItemID or nil, prof = prof, cd = cd and cd.key }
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
  ns.Log("verbose", "read %d recipes (%s)", count, prof or "?")
  ns.Journal("recipes-read", true, count .. " " .. (prof or "?"))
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
  local cdb = ns.CharDB()
  return { recipes = cdb.recipes, profs = cdb.profs, class = select(2, UnitClass("player")), faction = UnitFactionGroup("player") }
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

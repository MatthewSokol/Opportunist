-- Core/Catalog: what players ask for, and the words they use. No WoW API calls (tested offline).
-- Profession cooldowns are matched to this character's recipes by recipe name; services by class.
local _, ns = ...
ns = ns or _G.ns
local Catalog = {}
ns.Catalog = Catalog

-- Profession cooldowns. `recipe` is the recipe's name in the profession window; `words` are what people type.
-- `notBefore`: a word right after the match that means something else ("mooncloth robe" is a craft).
Catalog.COOLDOWNS = {
  { key = "arcanite", prof = "alchemy", label = "Arcanite transmute", recipe = "Transmute: Arcanite", output = 12360,
    words = { "arcanite", "arc bar", "arc bars", "arc transmute", "arc tm", "arcanite transmute", "transmute arcanite" } },
  { key = "mooncloth", prof = "tailoring", label = "Mooncloth", recipe = "Mooncloth", output = 14342, words = { "mooncloth", "moon cloth" },
    notBefore = { "robe", "bag", "boots", "gloves", "vest", "shoulders", "circlet", "leggings", "belt", "cape" } },
  { key = "curedhide", prof = "leatherworking", label = "Cured Rugged Hide", recipe = "Cured Rugged Hide", output = 15407,
    words = { "cured rugged hide", "cured rugged", "cured hide", "cured hides", "cure hide", "cure hides" } },
  { key = "salt", prof = "leatherworking", label = "Refined Deeprock Salt", recipe = "Refined Deeprock Salt", output = 15409,
    words = { "deeprock salt", "refined salt", "salt shaker", "salt" } },
  { key = "irongold", prof = "alchemy", label = "Iron to Gold", recipe = "Transmute: Iron to Gold", output = 3577, words = { "iron to gold" } },
  { key = "mithriltrue", prof = "alchemy", label = "Mithril to Truesilver", recipe = "Transmute: Mithril to Truesilver", output = 6037,
    words = { "mithril to truesilver", "truesilver transmute" } },
}
-- The essence each one makes (Essence of Fire, Earth, Water, Air, Undeath; Living Essence).
local ESSENCE = { Fire = 7078, Earth = 7076, Water = 7080, Air = 7082, Undeath = 12808, Life = 12803 }
for _, pair in ipairs({ { "Air", "Fire" }, { "Fire", "Earth" }, { "Earth", "Water" }, { "Water", "Air" },
  { "Undeath", "Water" }, { "Water", "Undeath" }, { "Life", "Earth" }, { "Earth", "Life" } }) do
  local a, b = pair[1], pair[2]
  table.insert(Catalog.COOLDOWNS, { key = (a .. b):lower(), prof = "alchemy", label = a .. " to " .. b, output = ESSENCE[b],
    recipe = "Transmute: " .. a .. " to " .. b, words = { (a .. " to " .. b):lower() } })
end

-- Mage portals: `spell` is the Portal spell; `words` that need a portal word right next to them are in `near`.
Catalog.PORTALS = {
  { key = "org", label = "Orgrimmar", faction = "Horde", spell = 11417, words = { "orgrimmar" }, near = { "org", "ogri", "orgri" } },
  { key = "uc", label = "Undercity", faction = "Horde", spell = 11418, words = { "undercity" }, near = { "uc" } },
  { key = "tb", label = "Thunder Bluff", faction = "Horde", spell = 11420, words = { "thunder bluff", "thunderbluff" }, near = { "tb" } },
  { key = "sw", label = "Stormwind", faction = "Alliance", spell = 10059, words = { "stormwind" }, near = { "sw" } },
  { key = "if", label = "Ironforge", faction = "Alliance", spell = 11416, words = { "ironforge" }, near = { "if" } },
  { key = "darn", label = "Darnassus", faction = "Alliance", spell = 11419, words = { "darnassus" }, near = { "darn", "darna" } },
}
Catalog.PORT_WORDS = { "port", "ports", "portal", "portals", "tp" }

-- Conjure Water's ranks: the spell, the water it makes, and the level that water needs to drink.
Catalog.WATER = {
  { spell = 5504, item = 5350, level = 1 },   -- Conjured Water
  { spell = 5505, item = 2288, level = 5 },   -- Conjured Fresh Water
  { spell = 5506, item = 2136, level = 15 },  -- Conjured Purified Water
  { spell = 6127, item = 3772, level = 25 },  -- Conjured Spring Water
  { spell = 10138, item = 8077, level = 35 }, -- Conjured Mineral Water
  { spell = 10139, item = 8078, level = 45 }, -- Conjured Sparkling Water
  { spell = 10140, item = 8079, level = 55 }, -- Conjured Crystal Water
}
-- The water someone at `level` asks for: the best they can drink ("lvl 50 water" -> Sparkling, 45).
function Catalog.WaterFor(level)
  local best
  for _, w in ipairs(Catalog.WATER) do if w.level <= level then best = w end end
  return best
end
function Catalog.WaterByItem(id)
  for _, w in ipairs(Catalog.WATER) do if w.item == id then return w end end
end

-- Class services: `class` is the class that can do it.
Catalog.SERVICES = {
  water = { label = "Mage water", class = "MAGE", spell = 10140, name = "Conjure Water", words = { "water", "mage water", "conjured water", "wata" } },
  lockpick = { label = "Lockpicking", class = "ROGUE", spell = 1804, name = "Pick Lock",
    words = { "lockpick", "lockpicking", "lock pick", "lock picking", "pick lock", "pick a lock", "lockbox", "lockboxes",
      "lock box", "open box", "open a box", "open my box", "unlock" } },
}

-- "LF enchanter" with nothing more specific: a request for anyone with that profession.
Catalog.PROFESSIONS = {
  { key = "alchemy", name = "Alchemy", spell = 2259, label = "Alchemist", words = { "alchemist", "alch", "alchy" } },
  { key = "enchanting", name = "Enchanting", spell = 7411, label = "Enchanter", words = { "enchanter", "enchanters", "ench" } },
  { key = "tailoring", name = "Tailoring", spell = 3908, label = "Tailor", words = { "tailor", "tailors" } },
  { key = "blacksmithing", name = "Blacksmithing", spell = 2018, label = "Blacksmith", words = { "blacksmith", "bs" } },
  { key = "leatherworking", name = "Leatherworking", spell = 2108, label = "Leatherworker", words = { "leatherworker", "lw" } },
  { key = "engineering", name = "Engineering", spell = 4036, label = "Engineer", words = { "engineer", "engi", "engy" } },
}

-- The cooldown entry for a recipe name, or nil.
local byRecipe
function Catalog.CooldownForRecipe(name)
  if not byRecipe then
    byRecipe = {}
    for _, c in ipairs(Catalog.COOLDOWNS) do byRecipe[c.recipe:lower()] = c end
  end
  return name and byRecipe[name:lower()]
end

function Catalog.Cooldown(key)
  for _, c in ipairs(Catalog.COOLDOWNS) do if c.key == key then return c end end
end

-- A label for any opportunity key ("cd:arcanite", "port:org", "svc:water", "prof:enchanting", "craft:<id>").
function Catalog.Label(key, recipes)
  local kind, id = (key or ""):match("^(%a+):(.+)$")
  if kind == "cd" then local c = Catalog.Cooldown(id); return c and c.label or id end
  if kind == "port" then for _, p in ipairs(Catalog.PORTALS) do if p.key == id then return "Portal to " .. p.label end end end
  if kind == "svc" then return Catalog.SERVICES[id] and Catalog.SERVICES[id].label or id end
  if kind == "prof" then for _, p in ipairs(Catalog.PROFESSIONS) do if p.key == id then return p.label end end end
  if kind == "craft" then local r = recipes and recipes[tonumber(id)]; return r and r.name or ("Recipe " .. id) end
  return key
end

return Catalog

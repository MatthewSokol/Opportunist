-- Core/Match: what a parsed message asks for. Returns every opportunity key it names (for the market),
-- each marked `mine` when this character can do it. No WoW API calls.
--   known = { recipes = { [recipeID] = { name, output, prof, cd } }, class = "MAGE", faction = "Horde",
--             profs = { alchemy = true } }
local _, ns = ...
ns = ns or _G.ns
local Match = {}
ns.Match = Match
local Catalog, Parse = ns.Catalog, ns.Parse

local function Inside(a, b) return a.s and b.s and a ~= b and b.s <= a.s and a.e <= b.e and (b.e - b.s) > (a.e - a.s) end

-- Every phrase of `words` in text, as { s, e } spans, skipping a match followed by a `notBefore` word.
local function Spans(text, words, notBefore)
  local out = {}
  for _, w in ipairs(words) do
    local init = 1
    while true do
      local s, e = Parse.Find(text, w, init)
      if not s then break end
      local nextWord = text:sub(e + 1):match("^%s*(%a+)")
      local blocked = false
      for _, nb in ipairs(notBefore or {}) do if nextWord == nb then blocked = true end end
      if not blocked then out[#out + 1] = { s = s, e = e } end
      init = e + 1
    end
  end
  return out
end

-- Words that make a different enchant of the same name ("greater stamina" is not "stamina").
local QUALIFIERS = { lesser = true, minor = true, greater = true, superior = true, major = true, mighty = true, strong = true }
-- Enchant slots: an ask naming a slot other than the recipe's isn't for that recipe.
local SLOTS = { "boots", "bracer", "bracers", "chest", "cloak", "gloves", "shield", "weapon", "2h", "2h weapon" }
local function OtherSlot(text, name)
  local slot = name:match("^enchant (.-) %- ")
  if not slot then return false end
  for _, s in ipairs(SLOTS) do
    if Parse.Has(text, s) and not slot:find(s, 1, true) and not s:find(slot, 1, true) then return true end
  end
  return false
end

-- The part after " - " of an enchant name ("enchant weapon - crusader" -> "crusader"), if it's specific enough.
local function Suffix(name)
  local tail = name:match(" %- (.+)$")
  if tail and (#tail >= 7 or tail:find(" ")) then return tail end
end

function Match.Find(p, known)
  known = known or {}
  local recipes = known.recipes or {}
  local text, found = p.text or "", {}
  local function add(key, kind, mine, span, extra)
    local m = extra or {}
    m.key, m.kind, m.mine, m.s, m.e = key, kind, mine and true or false, span and span.s, span and span.e
    found[#found + 1] = m
  end

  -- Links: the item made, or the recipe or enchant itself.
  for _, id in ipairs(p.items or {}) do
    local hit
    for rid, r in pairs(recipes) do
      if r.output == id then hit = true; add(r.cd and ("cd:" .. r.cd) or ("craft:" .. rid), r.cd and "cd" or "craft", true, nil, { recipeID = rid }) end
    end
    if not hit then
      local cd
      for _, c in ipairs(Catalog.COOLDOWNS) do if c.output == id then cd = c end end
      add(cd and ("cd:" .. cd.key) or ("item:" .. id), cd and "cd" or "item", false)
    end
  end
  for _, id in ipairs(p.spells or {}) do
    local r = recipes[id]
    add(r and r.cd and ("cd:" .. r.cd) or ("craft:" .. id), r and r.cd and "cd" or "craft", r ~= nil, nil, { recipeID = r and id })
  end

  -- Cooldowns by name, mine when one of my recipes is that cooldown.
  local myCD = {}
  for rid, r in pairs(recipes) do if r.cd then myCD[r.cd] = rid end end
  for _, c in ipairs(Catalog.COOLDOWNS) do
    for _, span in ipairs(Spans(text, c.words, c.notBefore)) do
      add("cd:" .. c.key, "cd", myCD[c.key] ~= nil, span, { recipeID = myCD[c.key] })
    end
  end
  -- My recipes by name (and an enchant by what comes after the dash).
  for rid, r in pairs(recipes) do
    if not r.cd and r.name then
      local name = r.name:lower()
      local words = { name }
      local tail = Suffix(name)
      if tail then words[#words + 1] = tail end
      for _, span in ipairs(Spans(p.plain or text, words)) do
        -- "stamina" alone isn't "greater stamina", and "chest - stamina" isn't asked for with another slot named
        local before = (p.plain or text):sub(1, span.s - 1):match("(%a+)%s*$")
        if not (tail and QUALIFIERS[before]) and not (tail and OtherSlot(p.plain or text, name)) then
          add("craft:" .. rid, "craft", true, span, { recipeID = rid })
        end
      end
    end
  end

  -- Portals: a portal word, and a destination named in full or right next to it.
  local portWord = false
  for _, w in ipairs(Catalog.PORT_WORDS) do if Parse.Has(text, w) then portWord = true end end
  if portWord then
    for _, d in ipairs(Catalog.PORTALS) do
      local spans = Spans(text, d.words)
      for _, n in ipairs(d.near or {}) do
        for _, w in ipairs(Catalog.PORT_WORDS) do
          for _, phrase in ipairs({ w .. " to " .. n, w .. " " .. n, n .. " " .. w }) do
            for _, sp in ipairs(Spans(text, { phrase })) do spans[#spans + 1] = sp end
          end
        end
      end
      if spans[1] then
        add("port:" .. d.key, "service", known.class == "MAGE" and d.faction == known.faction, spans[1],
          { service = "ports", dest = d.key, spell = d.spell })
      end
    end
  end
  -- Water and lockpicking.
  -- Water asked for by level, name or link needs a rank of Conjure Water this character knows.
  -- With no level said, the asker's own level stands in (they want the best they can drink). When the game
  -- doesn't show it either, assume the top water: most water bought in Trade is for high levels.
  local waterNeed, byAsker, assumed = p.waterLevel, false, false
  for _, id in ipairs(p.items or {}) do local w = Catalog.WaterByItem(id); if w then waterNeed = w.level end end
  if not waterNeed and p.askerLevel then waterNeed, byAsker = p.askerLevel, true end
  if not waterNeed and p.role ~= "ad" then waterNeed, assumed = Catalog.WATER[#Catalog.WATER].level, true end
  local waterRank = waterNeed and Catalog.WaterFor(waterNeed)
  for key, svc in pairs(Catalog.SERVICES) do
    for _, span in ipairs(Spans(text, svc.words)) do
      local mine, extra = known.class == svc.class, { service = key }
      if key == "water" and waterRank and mine then
        extra.waterLevel = waterRank.level
        if (known.waterLevel or 0) < waterRank.level then
          local asked = assumed and ("no level said and theirs isn't known, so level %d water"):format(waterRank.level)
            or byAsker and ("they're level %d, so level %d water"):format(waterNeed, waterRank.level)
            or ("they want level %d water"):format(waterRank.level)
          mine, extra.whyNot = false, ("%s; you make up to level %d"):format(asked, known.waterLevel or 0)
        end
      end
      add("svc:" .. key, "service", mine, span, extra)
    end
  end

  -- A shorter match inside a longer one goes ("earth to water" is not a request for water).
  local keep, seen = {}, {}
  for _, m in ipairs(found) do
    local inner = false
    for _, o in ipairs(found) do if Inside(m, o) then inner = true end end
    if not inner and not seen[m.key] then seen[m.key] = true; keep[#keep + 1] = m end
  end
  -- "LF enchanter" with nothing more specific: anyone with the profession.
  if #keep == 0 and p.role == "ask" then
    for _, prof in ipairs(Catalog.PROFESSIONS) do
      if Spans(text, prof.words)[1] then
        keep[#keep + 1] = { key = "prof:" .. prof.key, kind = "generic", mine = (known.profs or {})[prof.key] and true or false }
      end
    end
  end
  for _, m in ipairs(keep) do m.label = Catalog.Label(m.key, recipes) end
  return keep
end

-- Is this a service (someone's skill for hire: a craft, a cooldown, a portal, an enchant) or just an item
-- changing hands? Opportunist only follows services. Returns "service", "item" or "unclear".
--   "LF someone to craft a mooncloth robe", "LF arcanite transmute, 3g tip", "WTS transmutes, your mats": service
--   "WTS [Arcanist's Belt] 50g", "WTB arcanite bar 50g": an item trade, not followed
--   "LF arcanite 5g": unclear (a card may still show, but the market doesn't count it)
local SERVICE_WORDS = { "craft", "crafts", "crafter", "crafters", "crafting", "crafted by", "make", "makes", "make me", "making",
  "transmute", "transmutes", "transmuting", "tm", "tms", "xmute", "cd", "cds", "cooldown", "cooldowns", "enchant", "enchants",
  "mats", "mat", "lfw", "lf work", "can craft", "can make", "service", "services" }
-- For a linked item nobody here crafts, only plain crafting words count ("make an offer" doesn't).
local CRAFT_WORDS = { "craft", "crafter", "crafters", "crafting", "crafted by", "can make", "make me", "your mats", "my mats", "have mats" }
local TRADE_WORDS = { "wtb", "wts", "selling", "buying", "pst", "pm me", "for sale", "price", "obo" }
function Match.Service(p, m)
  if m.kind == "service" or m.kind == "generic" then return "service" end
  local text = p.text or ""
  local function any(list) for _, w in ipairs(list) do if Parse.Has(text, w) then return true end end end
  if m.kind == "item" then return any(CRAFT_WORDS) and "service" or "item" end
  if p.tipWord or p.matsSaid then return "service" end
  for _, w in ipairs(SERVICE_WORDS) do if Parse.Has(text, w) then return "service" end end
  for _, prof in ipairs(Catalog.PROFESSIONS) do
    for _, w in ipairs(prof.words) do if Parse.Has(text, w) then return "service" end end
  end
  for _, w in ipairs(TRADE_WORDS) do if Parse.Has(text, w) then return "item" end end
  return "unclear"
end

return Match

-- How out of your way a request is, and whether you can do it right now: in a city, how close the
-- player is, solo (a customer grouping with you for a moment doesn't count), not busy, cooldown ready.
local _, ns = ...
local Rules = ns.Rules

for k, v in pairs(Rules.DEFAULTS) do ns.DEFAULTS[k] = v end
ns.DEFAULTS.customerGrace = 900 -- seconds a customer stays a customer (grouping or trading with you)
ns.DEFAULTS.requireRune = true  -- portals need a Rune of Portals in your bags

-- "Furthest away" used to default to any city; now it's this city, which reads Trade posters known to be
-- here. Builds before that saved the old default: move it once.
ns.DEFAULTS.whereThisCity = false
ns.OnLogin(function()
  local db = ns.DB()
  if db.whereThisCity then return end
  if db.where.maxTier == "trade" then db.where.maxTier = "zone" end
  db.whereThisCity = true
end)

local CITIES = { ["Orgrimmar"] = true, ["Undercity"] = true, ["Thunder Bluff"] = true, ["Stormwind City"] = true,
  ["Stormwind"] = true, ["Ironforge"] = true, ["Darnassus"] = true }
local RUNE_OF_PORTALS, THIEVES_TOOLS, PICK_LOCK = 17032, 5060, 1804

function ns.InCity()
  local zone = GetRealZoneText and GetRealZoneText() or GetZoneText()
  return CITIES[zone] or false, zone
end

-- "Bob", "Bob Smith" (Forever surnames) and "Bob-Realm" all compare as "bob".
function ns.FirstName(name)
  return type(name) == "string" and (name:match("^([^%s%-]+)") or name):lower() or ""
end

-- Customers: players you've whispered, who whispered you, or who traded with you, for a while.
local customers = {}
function ns.NoteCustomer(name) if name and name ~= "" then customers[ns.FirstName(name)] = GetTime() end end
function ns.IsCustomer(name)
  local t = customers[ns.FirstName(name)]
  return t ~= nil and GetTime() - t <= (ns.DB().customerGrace or 900)
end

-- Solo, or grouped only with customers.
function ns.Solo()
  if not IsInGroup() then return true end
  if IsInRaid() then return false end
  for i = 1, GetNumSubgroupMembers() do
    local name = UnitName("party" .. i)
    if name and not ns.IsCustomer(name) then return false end
  end
  return true
end

-- A reason you can't stop for a customer right now, or nil.
function ns.Busy()
  if InCombatLockdown() then return "in combat" end
  if UnitIsDeadOrGhost("player") then return "dead" end
  local inInstance = IsInInstance()
  if inInstance then return "in an instance" end
end

-- How close: you can see them (their GUID has a unit), they said it (say), same zone (General, yell,
-- whisper), any city's Trade, or further.
-- Where players are: who has spoken in this zone's own chat (say, yell, General, Local Defense) or been
-- visible in the last 10 minutes. In memory only, by first name, never saved.
local here, HERE_FOR = {}, 600
-- The unit token of a player you can see (nameplate, target, mouseover, group), or nil.
local function UnitOf(guid)
  if not (guid and UnitTokenFromGUID) then return nil end
  local ok, unit = pcall(UnitTokenFromGUID, guid)
  return ok and unit or nil
end
local function Visible(guid) return UnitOf(guid) ~= nil end
local function LocalChannel(event, channel)
  if event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL" then return true end
  local c = (channel or ""):lower()
  return event == "CHAT_MSG_CHANNEL" and (c:find("general") or c:find("localdefense")) ~= nil
end
function ns.NoteWhere(event, channel, sender, guid)
  if LocalChannel(event, channel) or Visible(guid) then
    local _, zone = ns.InCity()
    local unit, level = UnitOf(guid), nil
    if unit and UnitLevel then level = UnitLevel(unit) end
    here[ns.FirstName(sender)] = { zone = zone, t = GetTime(), level = level and level > 0 and level or nil }
  end
end

-- The zone and level of a friend or guild member, from the friends list or guild roster.
local function Listed(name)
  local first = ns.FirstName(name)
  if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
    for i = 1, C_FriendList.GetNumFriends() or 0 do
      local f = C_FriendList.GetFriendInfoByIndex(i)
      if f and f.connected and ns.FirstName(f.name) == first then return f.area, f.level end
    end
  end
  if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
    for i = 1, GetNumGuildMembers() or 0 do
      local n, _, _, level, _, zone, _, _, online = GetGuildRosterInfo(i)
      if online and ns.FirstName(n) == first then return zone, level end
    end
  end
end
local function ListedZone(name) return (Listed(name)) end

-- A player's level, when the game shows it without a /who (which needs a key press): in view now, seen
-- in view in the last 10 minutes, or on your friends list or guild roster. nil when nothing says.
function ns.PlayerLevel(name, guid)
  local unit = UnitOf(guid)
  if unit and UnitLevel then
    local level = UnitLevel(unit)
    if level and level > 0 then return level end
  end
  local seen = here[ns.FirstName(name)]
  if seen and seen.level and GetTime() - seen.t <= HERE_FOR then return seen.level end
  local _, level = Listed(name)
  if level and level > 0 then return level end
end

-- Is this player in the zone you're in? true, false, or nil when nothing says.
function ns.IsHere(name)
  local _, zone = ns.InCity()
  local seen = here[ns.FirstName(name)]
  if seen and GetTime() - seen.t <= HERE_FOR then return seen.zone == zone end
  local listed = ListedZone(name)
  if listed and listed ~= "" then return listed == zone end
end

-- How far: nearby (visible, or /say), zone (this city: its own chat, a whisper, or a Trade or other
-- channel poster known to be here), trade (another city, as far as anyone knows), world.
function ns.Tier(event, channel, guid, sender)
  if Visible(guid) then return "nearby" end
  if event == "CHAT_MSG_SAY" then return "nearby" end
  if event == "CHAT_MSG_YELL" or event == "CHAT_MSG_WHISPER" then return "zone" end
  if LocalChannel(event, channel) then return "zone" end
  if sender and ns.IsHere(sender) then return "zone" end
  if event == "CHAT_MSG_CHANNEL" and (channel or ""):lower():find("trade") then return "trade" end
  return "world"
end

local function Known(id) return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) end

local function CooldownLeft(recipeID)
  if ns.demo then -- the tour's made-up cooldowns, not this character's spells
    local t = ns.CharDB().cdReady[recipeID]
    return t and math.max(0, t - time()) or 0
  end
  local start, duration
  local C_Spell = rawget(_G, "C_Spell")
  if C_Spell and C_Spell.GetSpellCooldown then
    local cd = C_Spell.GetSpellCooldown(recipeID)
    if type(cd) == "table" then start, duration = cd.startTime, cd.duration end
  elseif GetSpellCooldown then
    start, duration = GetSpellCooldown(recipeID)
  end
  local left = (start and duration and duration > 2) and (start + duration - GetTime()) or 0
  local saved = ns.CharDB().cdReady[recipeID]
  if saved then left = math.max(left, saved - time()) end
  return left > 0 and left or 0
end

ns.CooldownLeft = CooldownLeft

local function Hours(s) return s >= 3600 and ("%dh"):format(math.ceil(s / 3600)) or ("%dm"):format(math.ceil(s / 60)) end

-- Can you do this match right now? true, or false and why.
function ns.Ready(m)
  if (m.kind == "cd" or m.kind == "craft") and m.recipeID then
    local left = CooldownLeft(m.recipeID)
    if left > 0 then return false, "on cooldown (" .. Hours(left) .. " left)" end
    return true
  end
  if m.service == "ports" then
    if m.spell and not Known(m.spell) then return false, "you don't know that portal" end
    if ns.DB().requireRune and GetItemCount(RUNE_OF_PORTALS) == 0 then return false, "no Rune of Portals" end
    local _, zone = ns.InCity()
    if zone and ns.Catalog.Label(m.key):find(zone, 1, true) then return false, "they're already here" end
    return true
  end
  if m.service == "lockpick" then
    if not Known(PICK_LOCK) then return false, "you don't know Pick Lock" end
    if GetItemCount(THIEVES_TOOLS) == 0 then return false, "no Thieves' Tools" end
    return true
  end
  return true -- water (a mage can always conjure), a plain profession ask
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, a1, a2)
  if ns.IsSecret(a1, a2) then return end
  if event == "CHAT_MSG_WHISPER_INFORM" then ns.NoteCustomer(a2)
  elseif event == "TRADE_SHOW" then ns.NoteCustomer(UnitName("NPC")) end
end)
ns.RegisterEvents(f, { "CHAT_MSG_WHISPER_INFORM", "TRADE_SHOW" })

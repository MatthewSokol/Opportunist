-- Minimal WoW API stubs: enough to load Opportunist and drive it from tools/smoke.lua.
-- Tests steer the fake world through STUB.* (time, zone, group, spells, chat sent...).
LOG = {}
local function log(s) LOG[#LOG + 1] = s end
STUB = { time = 1000, zone = "Orgrimmar", resting = true, class = "MAGE", level = 60, faction = "Horde",
  group = {}, spells = {}, items = {}, sent = {}, afk = false, combat = false, instance = false, cursor = { 0, 0 } }

local frames = {}
local function stub(name)
  return setmetatable({ __name = name }, { __index = function(t, k)
    return function(self, ...)
      local a = { ... }
      if k == "CreateTexture" or k == "CreateFontString" or k == "CreateLine" then return stub(name .. "." .. k) end
      if k == "GetText" then return rawget(t, "__text") or "" end
      if k == "SetText" then rawset(t, "__text", a[1]); return end
      if k == "IsShown" or k == "IsVisible" then return rawget(t, "__shown") or false end
      if k == "Show" then rawset(t, "__shown", true); return end
      if k == "Hide" then
        local was, onHide = rawget(t, "__shown"), rawget(t, "__s_OnHide")
        rawset(t, "__shown", false)
        if was and onHide then onHide(t) end -- like the game: OnHide runs when a shown frame hides
        return
      end
      if k == "SetShown" then rawset(t, "__shown", a[1] and true or false); return end
      if k == "SetScript" then rawset(t, "__s_" .. a[1], a[2]); return end
      if k == "HookScript" then rawset(t, "__h_" .. a[1], a[2]); return end
      if k == "GetScript" then return rawget(t, "__s_" .. a[1]) end
      if k == "RegisterEvent" then
        if not KNOWN_EVENTS[a[1]] then error("Attempt to register unknown event \"" .. tostring(a[1]) .. "\"", 2) end
        local ev = rawget(t, "__ev") or {}; ev[a[1]] = true; rawset(t, "__ev", ev); return
      end
      if k == "GetChecked" then return rawget(t, "__checked") or false end
      if k == "SetChecked" then rawset(t, "__checked", a[1] and true or false); return end
      if k == "GetValue" then return rawget(t, "__value") or 0 end
      if k == "SetValue" then rawset(t, "__value", a[1]); return end
      if k == "GetWidth" or k == "GetHeight" or k == "GetStringWidth" then return 100 end
      if k == "GetEffectiveScale" or k == "GetScale" then return 1 end
      if k == "GetFrameLevel" then return 1 end
      return nil
    end
  end })
end
STUBFRAME = stub

KNOWN_EVENTS = {}
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
  "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_GUILD",
  "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SHOW", "TRADE_CLOSED", "GROUP_ROSTER_UPDATE",
  "PLAYER_STARTED_MOVING", "PLAYER_TARGET_CHANGED", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED",
  "CHAT_MSG_ADDON", "GET_ITEM_INFO_RECEIVED", "TRADE_SKILL_CLOSE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "BAG_UPDATE_DELAYED" }) do KNOWN_EVENTS[e] = true end

function CreateFrame(kind, name, parent, template)
  local f = stub(name or kind)
  frames[#frames + 1] = f
  if name then _G[name] = f end
  return f
end
function FIRE(event, ...)
  for _, f in ipairs(frames) do
    local ev, fn = rawget(f, "__ev"), rawget(f, "__s_OnEvent")
    if ev and ev[event] and fn then
      local ok, err = xpcall(fn, debug.traceback, f, event, ...)
      if not ok then log("ERROR in " .. event .. ": " .. err) end
    end
  end
end
function TICK(seconds) -- advance time; run due timers and every OnUpdate once
  STUB.time = STUB.time + (seconds or 1)
  local due = {}
  for i = #STUB_TIMERS, 1, -1 do if STUB_TIMERS[i].at <= STUB.time then due[#due + 1] = table.remove(STUB_TIMERS, i).fn end end
  for _, fn in ipairs(due) do local ok, err = xpcall(fn, debug.traceback); if not ok then log("ERROR in timer: " .. err) end end
  for _, f in ipairs(frames) do
    local fn = rawget(f, "__s_OnUpdate")
    if fn then local ok, err = xpcall(fn, debug.traceback, f, seconds or 1); if not ok then log("ERROR in OnUpdate: " .. err) end end
  end
end
function CLICK(frame, label)
  local fn = frame and rawget(frame, "__s_OnClick")
  if not fn then log("FAIL click " .. label .. ": no OnClick"); return end
  local ok, err = xpcall(fn, debug.traceback, frame, "LeftButton")
  if not ok then log("ERROR click " .. label .. ": " .. err) end
end
function EXPECT(label, cond, info) log((cond and "ok    " or "FAIL  ") .. label .. (info and (" (" .. tostring(info) .. ")") or "")) end
function SLASH(msg)
  local ok, err = xpcall(SlashCmdList.OPPORTUNIST, debug.traceback, msg)
  if not ok then log("ERROR /opp " .. msg .. ": " .. err) end
end

STUB_TIMERS = {}
C_Timer = { After = function(t, fn) STUB_TIMERS[#STUB_TIMERS + 1] = { at = STUB.time + t, fn = fn } end,
  NewTicker = function(t, fn) local tk = { Cancel = function() end }; return tk end }
GetTime = function() return STUB.time end
time = function() return math.floor(STUB.time) end
date = function() return "12:00" end

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) log("chat: " .. tostring(msg)) end }
SlashCmdList = {}
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
tinsert, tremove, wipe = table.insert, table.remove, function(t) for k in pairs(t) do t[k] = nil end return t end
unpack = unpack or table.unpack
C_AddOns = { GetAddOnMetadata = function(_, field) if field == "Version" then return "dev" end end }

UnitName = function(u)
  if u == "player" then return "Aldren", "Brightwater" end
  if u == "NPC" then return STUB.tradeWith end
  local i = u and u:match("^party(%d)$")
  if i then return STUB.group[tonumber(i)] end
end
GetRealmName = function() return STUB.realm or "" end -- blank on Forever
C_GameRules = { IsGameRuleActive = function(rule) return STUB.rules and STUB.rules[rule] or false end }
UnitClass = function() return STUB.class, STUB.class end
UnitLevel = function() return STUB.level end
UnitFactionGroup = function() return STUB.faction, STUB.faction end
UnitIsAFK = function() return STUB.afk end
UnitIsDeadOrGhost = function() return false end
UnitTokenFromGUID = function(guid) return STUB.visible and STUB.visible[guid] or nil end
IsInGroup = function() return #STUB.group > 0 end
IsInRaid = function() return false end
GetNumGroupMembers = function() return #STUB.group > 0 and #STUB.group + 1 or 0 end
GetNumSubgroupMembers = function() return #STUB.group end
IsInInstance = function() return STUB.instance, STUB.instance and "party" or "none" end
InCombatLockdown = function() return STUB.combat end
UnitAffectingCombat = function() return STUB.combat end
IsResting = function() return STUB.resting end
GetZoneText = function() return STUB.zone end
GetRealZoneText = function() return STUB.zone end
GetCursorPosition = function() return STUB.cursor[1], STUB.cursor[2] end
IsSpellKnown = function(id) return STUB.spells[id] or false end
IsPlayerSpell = function(id) return STUB.spells[id] or false end
GetSpellCooldown = function(id) local cd = STUB.cooldowns and STUB.cooldowns[id]; if cd then return cd[1], cd[2], 1 end return 0, 0, 1 end
GetItemCount = function(id) return STUB.items[id] or 0 end
GetMoney = function() return STUB.money or 0 end
C_Item = { GetItemCount = GetItemCount, GetItemInfo = function() return nil end }
GetItemInfo = function() return nil end
SendChatMessage = function(msg, kind, lang, target) STUB.sent[#STUB.sent + 1] = { msg = msg, kind = kind, to = target } end
PlaySound = function() end
SOUNDKIT = { TELL_MESSAGE = 3081, IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
ChatFrame_OpenChat = function(text) STUB.opened = text end
ChatEdit_GetActiveWindow = function() return nil end
hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local orig = t[name]
  rawset(t, name, function(...) local r = { orig(...) }; fn(...); return unpack(r) end)
end
UIParent = stub("UIParent")
WorldFrame = stub("WorldFrame")
GameTooltip = stub("GameTooltip")
UISpecialFrames = {}
UIDropDownMenu_SetWidth = function() end
UIDropDownMenu_Initialize = function(dd, fn) rawset(dd, "__init", fn) end
UIDropDownMenu_SetText = function(dd, t) rawset(dd, "__text", t) end
UIDropDownMenu_CreateInfo = function() return {} end
UIDropDownMenu_AddButton = function(info) STUB.menu = STUB.menu or {}; STUB.menu[#STUB.menu + 1] = info end
CloseDropDownMenus = function() end
Settings = { RegisterCanvasLayoutCategory = function(frame, name) return { GetID = function() return 1 end } end,
  RegisterAddOnCategory = function() end, OpenToCategory = function() STUB.settingsOpened = true end }
C_TradeSkillUI = {
  GetAllRecipeIDs = function() return STUB.recipeIDs or {} end,
  GetRecipeInfo = function(id) local r = STUB.recipes and STUB.recipes[id]; return r and { name = r.name, learned = true, recipeID = id } end,
  GetRecipeSchematic = function(id)
    local r = STUB.recipes and STUB.recipes[id]
    if not r then return nil end
    local slots = {}
    for _, m in ipairs(r.mats or {}) do slots[#slots + 1] = { reagentType = 1, quantityRequired = m[2], reagents = { { itemID = m[1] } } } end
    return { name = r.name, outputItemID = r.output, quantityMin = 1, reagentSlotSchematics = slots }
  end,
  GetRecipeCooldown = function(id) return STUB.recipeCD and STUB.recipeCD[id] or nil end,
  IsTradeSkillLinked = function() return false end,
}
Enum = { GameRule = { PvPRuleset = 1, RPRuleset = 2, HardcoreRuleset = 3 }, CraftingReagentType = { Basic = 1 } }
-- addon messages: STUB.addon collects what was sent; the guild and friends lists are STUB.guild / STUB.friends
STUB.addon, STUB.friends, STUB.guild, STUB.channels = {}, {}, false, {}
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
  SendAddonMessage = function(prefix, msg, kind, target) STUB.addon[#STUB.addon + 1] = { prefix = prefix, msg = msg, kind = kind, to = target } end }
C_FriendList = { GetNumFriends = function() return #STUB.friends end,
  GetFriendInfoByIndex = function(i) local n = STUB.friends[i]; return n and { name = n, connected = true } end }
IsInGuild = function() return STUB.guild end
GetChannelName = function(name) return STUB.channels[name] or 0 end
JoinTemporaryChannel = function(name) STUB.channels[name] = 5 end
NUM_CHAT_WINDOWS = 1
ChatFrame1 = stub("ChatFrame1")
ChatFrame_RemoveChannel = function() end
math.random = function() return 0.1 end

NS = {}
function LOADFILE(src, name)
  local f, err = load(src, "@" .. name)
  if not f then log("ERROR compile " .. name .. ": " .. err); return end
  local ok, e = xpcall(f, debug.traceback, "Opportunist", NS)
  log((ok and "loaded " or "ERROR load ") .. name .. (ok and "" or (": " .. e)))
end
setmetatable(_G, { __index = function(_, k) log("UNDEFINED GLOBAL read: " .. tostring(k)) end })

-- A fake LagLens for the "laglens" scenario: records what Opportunist reports.
if SCENARIO == "laglens" then
  LAGLENS = { counts = {}, provider = nil }
  LagLens = {
    Count = function(addon, key, n) LAGLENS.counts[addon .. "/" .. key] = (LAGLENS.counts[addon .. "/" .. key] or 0) + (n or 1) end,
    Provide = function(addon, fn) if addon == "Opportunist" then LAGLENS.provider = fn end end,
  }
end

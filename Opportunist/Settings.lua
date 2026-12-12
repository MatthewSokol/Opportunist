-- The settings page (Esc > Options > AddOns > Opportunist, or /opp): what to watch, where, minimum tips,
-- the reaction for each market band, auto-send and its guards, and the whisper texts.
local _, ns = ...
local Rules = ns.Rules

local panel, category, built
local refreshers = {}
local function Refresh() for _, fn in ipairs(refreshers) do fn() end end
ns.RefreshSettings = Refresh

local TIER_LABELS = { nearby = "Nearby (you can see them)", zone = "This city (anyone known to be here, Trade included)", trade = "Any city (Trade)", world = "Anywhere" }
local ACTION_LABELS = { auto = "Send by itself", popup = "Card with Send", chat = "Chat line only", ignore = "Ignore" }
local ACTION_TIPS = {
  auto = "Whisper them without a click, when auto-send is on and every guard passes. Otherwise a card.",
  popup = "A card on screen with Send, Counter and Edit.",
  chat = "One highlighted line in chat, nothing else.",
  ignore = "Do nothing.",
}

-- Layout: a scrolling column; each helper adds one row at y and moves y down.
local content, y
local function Row(h) local top = y; y = y - h; return top end

local function Header(text)
  local fs = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  fs:SetPoint("TOPLEFT", 16, Row(30) - 8)
  fs:SetText(text)
end

local function Check(label, tip, get, set, x)
  local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
  cb:SetPoint("TOPLEFT", x or 20, Row(26))
  local text = rawget(cb, "Text") or cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  if not rawget(cb, "Text") then text:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
  text:SetText(label)
  cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
  cb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(label); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show()
  end)
  cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  refreshers[#refreshers + 1] = function() cb:SetChecked(get()) end
  return cb
end

-- A dropdown: options = { { value, label, tip } }.
local ddCount = 0
local function Dropdown(label, options, get, set)
  local top = Row(44)
  local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  fs:SetPoint("TOPLEFT", 24, top - 14)
  fs:SetText(label)
  ddCount = ddCount + 1
  local dd = CreateFrame("Frame", "OpportunistDropdown" .. ddCount, content, "UIDropDownMenuTemplate")
  dd:SetPoint("TOPLEFT", 230, top - 4)
  UIDropDownMenu_SetWidth(dd, 200)
  local function LabelOf(v) for _, o in ipairs(options()) do if o[1] == v then return o[2] end end return tostring(v) end
  UIDropDownMenu_Initialize(dd, function()
    for _, o in ipairs(options()) do
      local info = UIDropDownMenu_CreateInfo()
      info.text, info.checked = o[2], get() == o[1]
      info.tooltipTitle, info.tooltipText, info.tooltipOnButton = o[2], o[3], o[3] ~= nil
      info.func = function() set(o[1]); UIDropDownMenu_SetText(dd, o[2]); CloseDropDownMenus() end
      UIDropDownMenu_AddButton(info)
    end
  end)
  refreshers[#refreshers + 1] = function() UIDropDownMenu_SetText(dd, LabelOf(get())) end
  return dd
end

-- An edit box. parse(text) -> value or nil; show(value) -> text.
local function Edit(label, width, tip, get, set, parse, show)
  local top = Row(30)
  local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  fs:SetPoint("TOPLEFT", 24, top - 6)
  fs:SetText(label)
  local eb = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
  eb:SetSize(width, 20)
  eb:SetPoint("TOPLEFT", 250, top - 2)
  eb:SetAutoFocus(false)
  local function Commit()
    local v = parse(eb:GetText())
    if v ~= nil then set(v) end
    eb:SetText(show(get()))
    eb:ClearFocus()
  end
  eb:SetScript("OnEnterPressed", Commit)
  eb:SetScript("OnEditFocusLost", Commit)
  eb:SetScript("OnEscapePressed", function() eb:SetText(show(get())); eb:ClearFocus() end)
  eb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(label); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show()
  end)
  eb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  refreshers[#refreshers + 1] = function() eb:SetText(show(get())) end
  return eb
end

local function MoneyParse(text)
  text = (text or ""):lower()
  if text == "" or text == "0" then return 0 end
  return ns.Parse.Money(" " .. text .. " ") or (tonumber(text) and tonumber(text) * 10000)
end
local function NumberParse(text) local n = tonumber(text); return n and n >= 0 and n or nil end

local function TierOptions()
  local out = {}
  for _, t in ipairs(Rules.TIERS) do out[#out + 1] = { t, TIER_LABELS[t] } end
  return out
end
local function ActionOptions(allowAuto)
  local out = {}
  for _, a in ipairs(Rules.ACTIONS) do
    if allowAuto or a ~= "auto" then out[#out + 1] = { a, ACTION_LABELS[a], ACTION_TIPS[a] } end
  end
  return out
end

local function Build()
  -- Read and write whatever ns.DB() is now (the tour's copy while it runs), not the table at build time.
  local db = setmetatable({}, { __index = function(_, k) return ns.DB()[k] end, __newindex = function(_, k, v) ns.DB()[k] = v end })
  local scroll = CreateFrame("ScrollFrame", "OpportunistSettingsScroll", panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 0, -8); scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(600, 1400)
  scroll:SetScrollChild(content)
  y = -4

  Header("Opportunist")
  Check("Watch chat for opportunities", "Off: nothing is read or shown.", function() return db.enabled end, function(v) db.enabled = v end)
  Dropdown("Chat logging", function()
    local out = { { "off", "Off", "Only cards, highlights and replies to your commands." },
      { "basic", "Basic", "Also routine progress lines." } }
    if ns.IsDevBuild() or db.log == "verbose" then out[#out + 1] = { "verbose", "Verbose", "Every skipped request and why (for debugging)." } end
    return out
  end, function() return db.log end, function(v) db.log = v end)
  Check("Play a sound for a new card", "The whisper sound.", function() return db.sound end, function(v) db.sound = v end)

  Header("What to look for")
  for _, row in ipairs({ { "cd", "Profession cooldowns", "Arcanite, Mooncloth, Cured Rugged Hide, salt, transmutes." },
    { "craft", "Your other recipes", "Anything in your profession windows (open each once)." },
    { "generic", "Plain profession asks", "\"LF enchanter\" with nothing more specific." },
    { "water", "Mage water", "On a mage." }, { "ports", "Mage portals", "On a mage who knows the portal." },
    { "lockpick", "Lockpicking", "On a rogue with Thieves' Tools." } }) do
    Check(row[2], row[3], function() return db.watch[row[1]] end, function(v) db.watch[row[1]] = v end)
  end
  Check("Only cooldowns", "Ignore crafts and plain profession asks; water, portals and lockpicking keep their own switches.",
    function() return db.onlyCooldowns end, function(v) db.onlyCooldowns = v end)
  Check("Portals need a Rune of Portals in your bags", "Skip portal asks when you have no rune.", function() return db.requireRune end, function(v) db.requireRune = v end)

  Header("How far out of your way")
  Check("Only in a city", "Nothing while you're out in the world.", function() return db.where.requireCity end, function(v) db.where.requireCity = v end)
  Dropdown("Furthest away", TierOptions, function() return db.where.maxTier end, function(v) db.where.maxTier = v end)
  Check("Only when solo", "A customer grouping or trading with you for a moment doesn't count as a group.",
    function() return db.where.requireSolo end, function(v) db.where.requireSolo = v end)
  Check("Only what you can do right now", "Cooldown ready, portal known, Pick Lock and Thieves' Tools.",
    function() return db.where.requireReady end, function(v) db.where.requireReady = v end)
  for _, row in ipairs({ { "trade", "Trade" }, { "zone", "General and Local Defense" }, { "say", "Say" }, { "yell", "Yell" },
    { "whisper", "Whispers" }, { "guild", "Guild" }, { "world", "Other channels" } }) do
    Check("Read " .. row[2], "Look for requests in " .. row[2] .. ".", function() return db.channels[row[1]] end, function(v) db.channels[row[1]] = v end)
  end

  Header("Minimum tips")
  for _, row in ipairs({ { "cd", "Cooldowns" }, { "craft", "Crafts" }, { "generic", "Plain profession asks" }, { "water", "Water" },
    { "ports", "Portals" }, { "lockpick", "Lockpicking" } }) do
    Edit(row[2], 90, "Like 2g or 50s. Per-item overrides: /opp tip arcanite 3g (or suggest, from the market).",
      function() return db.minTip[row[1]] end, function(v) db.minTip[row[1]] = v end, MoneyParse, ns.Money)
  end
  Edit("At market means within (%)", 50, "An offer this close to the market's median counts as at market.",
    function() return db.marketBand end, function(v) db.marketBand = v end,
    function(t) local n = NumberParse(t); return n and n / 100 end, function(v) return tostring(math.floor((v or 0.1) * 100 + 0.5)) end)

  Header("What to do")
  for _, row in ipairs({ { "above", "Over market" }, { "at", "At market" }, { "below", "Under market" },
    { "unknown", "No amount said, or no market yet" }, { "underMin", "Under your minimum tip" } }) do
    Dropdown(row[2], function() return ActionOptions(true) end, function() return db.react[row[1]] end, function(v) db.react[row[1]] = v end)
  end

  Header("Sending by itself")
  Check("Allow sending by itself", "Off by default. Even on, it only sends when the reaction says so and every guard below passes; otherwise you get the card.",
    function() return db.auto.enabled end, function(v) db.auto.enabled = v end)
  Dropdown("Only when this close", TierOptions, function() return db.auto.maxTier end, function(v) db.auto.maxTier = v end)
  Check("Only when solo", "Never by itself while grouped with anyone but a customer.", function() return db.auto.needSolo end, function(v) db.auto.needSolo = v end)
  Edit("You were active within (seconds)", 50, "Mouse or keyboard input this recently, and not AFK.",
    function() return db.auto.presence end, function(v) db.auto.presence = v end, NumberParse, tostring)
  Edit("Once per customer every (minutes)", 50, "Never whisper the same player again by itself within this time.",
    function() return db.auto.perCustomer / 60 end, function(v) db.auto.perCustomer = v * 60 end, NumberParse, tostring)
  Edit("At most per 10 minutes", 50, "Automatic whispers in any 10 minutes.",
    function() return db.auto.perTenMin end, function(v) db.auto.perTenMin = v end, NumberParse, tostring)

  Header("Whispers ({item} {zone} {market} {tip} {stacks} {dest})")
  for _, key in ipairs(ns.TEMPLATE_NAMES) do
    local label = ({ offer = "Offer", counter = "Counter (under market)", water = "Water", ports = "Portal", lockpick = "Lockpicking" })[key]
    local eb = Edit(label, 330, "What Send whispers. Empty restores the default.", function() return db.templates[key] end,
      function(v) db.templates[key] = v end, function(t) return t ~= "" and t or ns.DEFAULT_TEMPLATES[key] end, tostring)
    eb:SetPoint("TOPLEFT", 200, y + 28)
  end
  Check("Use Waterboy Reimagined for water", "When it's installed: a customer's yes adds their stacks to its goal.",
    function() return db.waterboy end, function(v) db.waterboy = v end)

  Header("Cooldowns for the AH (prices from Auctionator or TSM)")
  Check("Tell me when a ready cooldown pays more on the AH", "In a city, with the cooldown ready and the money for the mats: buy, craft, post. /opp cd lists them.",
    function() return db.cdProfit.enabled end, function(v) db.cdProfit.enabled = v end)
  Edit("Only when it beats a trade tip by", 90, "AH profit (after the 5% cut) minus what a customer tips for it in Trade. Like 5g.",
    function() return db.cdProfit.threshold end, function(v) db.cdProfit.threshold = v end, MoneyParse, ns.Money)
  Edit("Remind me again after (hours)", 50, "If you leave it, the reminder comes back after this long.",
    function() return db.cdProfit.snoozeHours end, function(v) db.cdProfit.snoozeHours = v end, NumberParse, tostring)

  Header("Market sharing (other Opportunist players)")
  Dropdown("Send what I see to", function() return ns.SHARE_CHOICES end, function() return db.share.send end,
    function(v) db.share.send = v; ns.ShareSettingsChanged() end)
  Dropdown("Accept prices from", function() return ns.SHARE_CHOICES end, function() return db.share.accept end,
    function(v) db.share.accept = v; ns.ShareSettingsChanged() end)
  content:SetHeight(-y + 20)
  built = true
end

ns.OnLogin(function()
  panel = CreateFrame("Frame", "OpportunistSettings", UIParent)
  panel.name = "Opportunist"
  ns.AddDemoMark(panel, "TOPRIGHT", -40, -12)
  panel:Hide()
  panel:SetScript("OnShow", function() if not built then Build() end Refresh() end)
  if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, "Opportunist")
    Settings.RegisterAddOnCategory(category)
  elseif rawget(_G, "InterfaceOptions_AddCategory") then
    InterfaceOptions_AddCategory(panel)
  end
end)

function ns.OpenSettings()
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  elseif rawget(_G, "InterfaceOptionsFrame_OpenToCategory") then
    InterfaceOptionsFrame_OpenToCategory(panel)
  end
end

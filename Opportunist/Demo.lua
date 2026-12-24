-- The demo tour (/opp demo): made-up requests, a made-up market and a made-up mage alchemist, shown in the
-- real cards, market window, notices and settings page, one feature per step, with a small tour panel.
-- While it runs, ns.DB() and ns.CharDB() hand out in-memory copies (Opportunist.lua): nothing is saved, and
-- ns.DemoBlocks stops every whisper and addon message. Reading chat, auto-send, sharing and the AH reminder pause.
local _, ns = ...
local Market, Parse, Match, Rules = ns.Market, ns.Parse, ns.Match, ns.Rules

local ARCANITE, MOONCLOTH = 17187, 18560 -- recipe spells
local ITEMS = { bar = 12360, crystal = 12363, thorium = 12359, mooncloth = 14342, felcloth = 14256 }
local DAY = 86400

local function Copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = Copy(v) end
  return out
end

-- A month of made-up tips and prices, from made-up players (hashed, like the real ones).
local function FakeMarket(now)
  local market, seed, n = {}, 7, 0
  local function rand() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
  local function add(key, mode, role, center, count, rise)
    for i = 1, count do
      local age = (i - 0.5) / count * 30 * DAY
      local c = center * (1 - rise * age / (30 * DAY)) * (0.8 + rand() * 0.4)
      n = n + 1
      Market.Observe(market, key, mode, role, math.floor(c / 100 + 0.5) * 100, Market.Hash("Demo player " .. n), now, true, now - math.floor(age))
    end
  end
  add("cd:arcanite", "tip", "ask", 45000, 24, 0.2)  -- buyers tip about 4g 50s, rising
  add("cd:arcanite", "tip", "ad", 60000, 10, 0)     -- crafters ask about 6g
  add("cd:arcanite", "price", "ask", 550000, 8, 0)  -- 55g for the bar with your mats
  add("cd:mooncloth", "tip", "ask", 30000, 14, 0)
  add("svc:water", "tip", "ask", 8000, 18, -0.1)
  add("prof:enchanting", "tip", "ask", 20000, 6, 0)
  return market
end

local function NewState()
  local real, now = ns.DB(), time()
  local db = Copy(ns.DEFAULTS) -- default settings, so every step behaves the same for everyone
  db.log, db.cardPos, db.markets = real.log, Copy(real.cardPos), { [ns.MarketScope()] = FakeMarket(now) }
  db.minTip.cd = 20000
  local cdb = Copy(ns.CHAR_DEFAULTS)
  cdb.recipes = {
    [ARCANITE] = { name = "Transmute: Arcanite", output = ITEMS.bar, prof = "alchemy", cd = "arcanite", makes = 1,
      mats = { { id = ITEMS.crystal, n = 1 }, { id = ITEMS.thorium, n = 1 } } },
    [MOONCLOTH] = { name = "Mooncloth", output = ITEMS.mooncloth, prof = "tailoring", cd = "mooncloth", makes = 1,
      mats = { { id = ITEMS.felcloth, n = 2 } } },
  }
  cdb.profs = { alchemy = true, tailoring = true }
  local prices = { [ITEMS.bar] = 600000, [ITEMS.crystal] = 250000, [ITEMS.thorium] = 9000, [ITEMS.mooncloth] = 280000, [ITEMS.felcloth] = 60000 }
  return {
    db = db, cdb = cdb, step = 0,
    known = { recipes = cdb.recipes, profs = cdb.profs, class = "MAGE", faction = UnitFactionGroup("player"), waterLevel = 55 },
    ah = { price = function(id) return prices[id] end, have = function() return 0 end, money = 2000000 },
  }
end

-- A request as if someone nearby said it in a city, solo, cooldown ready: real parsing, rules, summary and card.
local function Stage(sender, text)
  local p = Parse.Message(text)
  local m
  for _, x in ipairs(Match.Find(p, ns.Known())) do if x.mine then m = x; break end end
  if not m then return end
  local o = { match = m, offer = p.amount, fullPrice = p.mode == "price", noTip = p.noTip, stats = ns.MarketStats(m.key, p.mode),
    tier = "nearby", solo = true, ready = true, inCity = true }
  local opp = { sender = sender, match = m, p = p, decision = Rules.Decide(o, ns.DB()), stats = o.stats, text = text }
  opp.summary = ns.Summary(opp)
  ns.React(opp)
  return opp
end

local function SettingsFrame() return rawget(_G, "SettingsPanel") end
local function MarketFrame() return rawget(_G, "OpportunistMarketFrame") end
local function CardFrame() return rawget(_G, "OpportunistCard1") end

-- One step per feature, in the README's order.
local STEPS = {
  { key = "cards", title = "Opportunity cards", frame = CardFrame,
    run = function() Stage("Sample Buyer", "LF arcanite transmute, 6g tip") end,
    lines = { "Someone asks for a thing you can do right now: a card shows who, what, and their tip against the market.",
      "Press Send to whisper them your offer (the tour sends nothing: try it). Edit, Mute and X do what they say." } },
  { key = "counter", title = "Under market: Counter", frame = CardFrame,
    run = function() Stage("Sample Buyer", "LF arcanite transmute, 6g tip"); Stage("Demo Customer", "LF arc transmute 2g tip") end,
    lines = { "This one offers well under the going rate, so the card adds Counter.",
      "Counter whispers that you can do it and names the market rate. Key bindings and /opp send, counter, dismiss work too." } },
  { key = "auto", title = "Guarded auto-send", frame = CardFrame,
    run = function() ns.DB().auto.enabled = true; Stage("Sample Buyer", "LF arcanite xmute 8g tip, can come to you") end,
    lines = { "Over market and nearby: with auto-send on (it's off until you switch it on), Opportunist whispers by itself.",
      "Only when you're at the keyboard, solo, not AFK, once per customer: otherwise the card says why. In the tour it never sends." } },
  { key = "market", title = "Market window", frame = MarketFrame,
    run = function() ns.ShowMarket("") end,
    lines = { "/opp market: every tip and price seen in chat, with the buyer's mats or the seller's, WTB bids and WTS asks.",
      "Pick a period for the graph and hover its dots. You can pool prices with friends or your guild (settings, Market sharing)." } },
  { key = "tips", title = "Minimum tips", frame = function() end,
    run = function() SlashCmdList.OPPORTUNIST("tip"); SlashCmdList.OPPORTUNIST("tip arcanite suggest") end,
    lines = { "Set a minimum tip per kind of work, or per thing: /opp tip arcanite 3g.",
      "/opp tip arcanite suggest takes the market's suggestion (shown in chat). Asks under your minimum are ignored by default." } },
  { key = "deals", title = "After they say yes", frame = CardFrame,
    run = function()
      local opp = Stage("Sample Buyer", "LF mage water, 2 stacks, 80s tip")
      if opp then ns.DealAgreed({ opp = opp, at = GetTime() }) end
    end,
    lines = { "When they answer \"sure!\" or open a trade, you're told the next step: here, how much water to conjure.",
      "Portals: invite, then cast. Lockpicking: trade for the box. With Waterboy Reimagined, water goes into its goal." } },
  { key = "cooldowns", title = "Cooldowns for the AH", frame = function() end,
    run = function()
      for _, e in ipairs(ns.CooldownDeals()) do if e.ok and e.left == 0 then ns.Notice(ns.CooldownAdvice(e)) end end
      SlashCmdList.OPPORTUNIST("cd")
    end,
    lines = { "In a city with a cooldown ready, when crafting it for the AH beats a trade tip, you're told what to buy and post.",
      "Prices come from Auctionator or TSM. /opp cd lists every cooldown. Buying, crafting and posting stay yours." } },
  { key = "settings", title = "Settings and your recipes", frame = SettingsFrame,
    run = function() if ns.OpenSettings then ns.OpenSettings() end end,
    lines = { "To start for real: open each profession window once, then /opp to pick what to look for and how far you'll go.",
      "Stand in a city and wait for a card. /opp test tries a message; /opp demo plays this tour again." } },
}

---------------------------------------------------------------------------------------------------
-- The tour panel: the step's lines, Back, Next, End tour and the count, beside the step's frame.
---------------------------------------------------------------------------------------------------
local panel
local function Panel()
  if panel then return panel end
  panel = CreateFrame("Frame", "OpportunistDemoPanel", UIParent, "BackdropTemplate")
  panel:SetSize(300, 150)
  panel:SetFrameStrata("FULLSCREEN_DIALOG")
  if panel.SetBackdrop then -- the cards' look
    panel:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    panel:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
  end
  panel:SetMovable(true); panel:EnableMouse(true); panel:SetClampedToScreen(true); panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function(self) if ns.demo then ns.demo.moved = true end; self:StartMoving() end)
  panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  panel.title:SetPoint("TOPLEFT", 10, -9); panel.title:SetPoint("RIGHT", -50, 0); panel.title:SetJustifyH("LEFT")
  ns.AddDemoMark(panel, "TOPRIGHT", -10, -10)
  panel.text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.text:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -6); panel.text:SetPoint("RIGHT", -10, 0)
  panel.text:SetJustifyH("LEFT"); panel.text:SetJustifyV("TOP")
  local function Button(label, w, onClick)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(w, 20); b:SetText(label); b:SetScript("OnClick", onClick)
    return b
  end
  panel.back = Button("Back", 60, function() ns.DemoGo(ns.demo.step - 1) end)
  panel.back:SetPoint("BOTTOMLEFT", 8, 8)
  panel.next = Button("Next", 60, function() ns.DemoGo(ns.demo.step + 1) end)
  panel.next:SetPoint("LEFT", panel.back, "RIGHT", 4, 0)
  panel.stop = Button("End tour", 80, function() ns.StopDemo() end)
  panel.stop:SetPoint("BOTTOMRIGHT", -8, 8)
  panel.count = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  panel.count:SetPoint("RIGHT", panel.stop, "LEFT", -8, 0)
  return panel
end

local function Place(frame)
  local p = Panel()
  if ns.demo.moved then return end -- the player put it somewhere: leave it there
  p:ClearAllPoints()
  if frame and frame.IsShown and frame:IsShown() then p:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, 0)
  else p:SetPoint("LEFT", UIParent, "LEFT", 40, 120) end -- clear of the cards and the raid-warning notices
end

-- Leave the frames a step opened.
local function Tidy()
  ns.ClearCards()
  local m = MarketFrame()
  if m and m:IsShown() then m:Hide() end
  local s = SettingsFrame()
  if s and s:IsShown() and rawget(_G, "HideUIPanel") then HideUIPanel(s) end
end

function ns.DemoGo(i)
  local d = ns.demo
  if not d then return end
  if i < 1 then i = 1 end
  if i > #STEPS then ns.StopDemo(); return end
  local step = STEPS[i]
  Tidy()
  d.step = i
  d.db.auto.enabled = false
  step.run()
  local p = Panel()
  p.title:SetText(step.title)
  p.text:SetText(table.concat(step.lines, "\n\n"))
  p.count:SetText(("%d/%d"):format(i, #STEPS))
  p.back:SetEnabled(i > 1)
  p.next:SetText(i == #STEPS and "Finish" or "Next")
  Place(step.frame())
  p:SetShown(not d.shots)
  ns.Print("|cffffd100Tour %d/%d: %s|r", i, #STEPS, step.title)
  for _, line in ipairs(step.lines) do ns.Print("%s", line) end
end

function ns.StartDemo(at)
  if not ns.DB() then return end
  if not ns.demo then
    ns.ClearCards()
    local m = MarketFrame()
    if m and m:IsShown() then m:Hide() end
    ns.demo = NewState()
    ns.UpdateDemoMarks()
    if ns.RefreshSettings then ns.RefreshSettings() end
    ns.Print("Tour: made-up requests and prices, marked DEMO. Nothing is sent or saved. Next, Back and End tour are on the panel.")
  end
  ns.DemoGo(at or 1)
end

function ns.StopDemo()
  if not ns.demo then return end
  Tidy()
  ns.demo = nil
  if panel then panel:Hide() end
  ns.UpdateDemoMarks()
  if ns.RefreshSettings then ns.RefreshSettings() end
  ns.Print("Tour over: your own data and settings are back. /opp demo plays it again.")
end

function ns.DemoSteps() return STEPS end

ns.AddCommand("demo", function(arg)
  arg = (arg or ""):lower()
  if arg == "" or arg == "start" then ns.StartDemo(); return end
  if arg == "off" or arg == "stop" or arg == "end" then ns.StopDemo(); return end
  if arg == "next" or arg == "back" then
    if not ns.demo then ns.StartDemo(); return end
    ns.DemoGo(ns.demo.step + (arg == "next" and 1 or -1)); return
  end
  local shots, rest = arg:match("^(shots)%s*(.*)$")
  if shots then
    if ns.DemoShots then ns.DemoShots(rest) else ns.Print("Screenshot mode is only in development builds.") end
    return
  end
  if arg == "whatsnew" then ns.ShowWhatsNew("whatsnew", ns.WhatsNew); return end -- for its screenshot, not a tour step
  for i, s in ipairs(STEPS) do if s.key == arg then ns.StartDemo(i); return end end
  local keys = {}
  for _, s in ipairs(STEPS) do keys[#keys + 1] = s.key end
  ns.Print("/opp demo [next, back, off or a step: %s]; /opp demo whatsnew shows the What's new popup", table.concat(keys, ", "))
end, "/opp demo - a two-minute tour of every feature, with made-up data (next, back, off, or a step's name)")

-- A tooltip for a real item or spell, built with SetText and AddLine: never SetItemByID, SetSpellByID or
-- SetHyperlink, which other addons fill with the player's own data (counts, characters, prices).
function ns.DemoTooltip(t)
  local name, quality = t.name, nil
  if t.item and rawget(_G, "GetItemInfo") then
    local n, _, q = GetItemInfo(t.item)
    name, quality = name or n, q
  end
  local c = quality and rawget(_G, "ITEM_QUALITY_COLORS") and ITEM_QUALITY_COLORS[quality]
  GameTooltip:SetText(name or "?", c and c.r or 1, c and c.g or 0.82, c and c.b or 0)
  GameTooltip:AddLine(t.recipe and "Profession recipe" or (t.item and "Item" or "Spell"), 1, 1, 1)
  GameTooltip:AddLine("Tour: made-up market data", 1, 0.25, 0.25)
  ns.demo.tooltips = (ns.demo.tooltips or 0) + 1
end

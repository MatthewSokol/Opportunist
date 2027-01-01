-- Drives the addon in tools/run.js's stubbed WoW (tools/wowstub.lua). One run per scenario below.
-- scenarios: basic market conditions react deals settings share cdprofit demo whatsnew laglens rulesets
FIRE("ADDON_LOADED", "Opportunist")
FIRE("PLAYER_LOGIN")
FIRE("PLAYER_ENTERING_WORLD")
local db = OpportunistDB

if SCENARIO == "basic" then
  EXPECT("saved data made", type(db) == "table" and type(OpportunistCharDB) == "table")
  EXPECT("log defaults to off", db.log == "off", db.log)
  SLASH("help"); SLASH("log basic")
  EXPECT("/opp log basic saves", db.log == "basic")
  SLASH("log nonsense")
  EXPECT("bad level keeps the old one", db.log == "basic")
  SLASH("off"); EXPECT("/opp off", db.enabled == false)
  SLASH("on"); EXPECT("/opp on", db.enabled == true)
  SLASH("frobnicate")
  local unknown = false
  for _, l in ipairs(LOG) do if l:find("Unknown command", 1, true) then unknown = true end end
  EXPECT("unknown word says so", unknown)
  EXPECT("journal has the login", db.journal and db.journal[1] and db.journal[1].step == "login")
end

if SCENARIO == "market" then
  local function observe(msg, who)
    local p = NS.Parse.Message(msg)
    return NS.Observe(p, NS.Match.Find(p, {}), who)
  end
  EXPECT("an ask with a tip is recorded", observe("LF arcanite transmute 3g tip", "A") == true)
  observe("LF arcanite 4g tip", "B"); observe("lf arcanite tm, 5g", "C")
  EXPECT("a bare ask isn't a service", observe("lf arcanite, 5g", "C2") == false)
  EXPECT("buying the bar isn't a service", observe("WTB arcanite bar 50g", "C3") == false)
  EXPECT("selling a linked item isn't", observe("WTS |cffa335ee|Hitem:16802::::::::60:::::|h[Arcanist's Belt]|h|r 50g", "C4") == false)
  EXPECT("crafting a linked item is", observe("LF crafter for |cff1eff00|Hitem:14140::::::::60:::::|h[Mooncloth Robe]|h|r 5g tip", "C5") == true)
  EXPECT("two things in one message aren't", observe("LF arcanite and mooncloth 5g", "D") == false)
  EXPECT("a message with no amount isn't", observe("LF arcanite", "E") == false)
  local s = NS.MarketStats("cd:arcanite")
  EXPECT("median from three asks", s and s.median == 40000, s and s.median)
  SLASH("market"); SLASH("market arca"); SLASH("market zzz"); SLASH("market trend"); SLASH("market trend 1y"); SLASH("market trend 2w")
  EXPECT("/opp market opens the window", OpportunistMarketFrame and OpportunistMarketFrame:IsShown())
  -- a seller's ad and a full-price WTB, kept apart from the tips
  observe("WTS arcanite transmute 6g tip, your mats", "F")
  observe("LF arcanite transmute, no mats, 55g", "G")
  SLASH("market")
  local state, list, ui = NS.MarketWindowState()
  local function entries(l) local out = {}; for _, it in ipairs(l) do if it.key then out[#out + 1] = it end end; return out end
  EXPECT("grouped under Alchemy", list[1] and list[1].header and list[1].label == "Alchemy", list[1] and list[1].label)
  EXPECT("the window lists arcanite", list[2] and list[2].key == "cd:arcanite", list[2] and list[2].key)
  EXPECT("first row picked", state.key == "cd:arcanite")
  EXPECT("listed by its recipe name", list[2].label == "Transmute: Arcanite", list[2].label)
  EXPECT("header names the recipe", ui.name:GetText() == "Transmute: Arcanite", ui.name:GetText())
  local robe
  for _, it in ipairs(list) do if it.key == "item:14140" then robe = it end end
  EXPECT("a crafted item asked for by link is listed", robe ~= nil)
  local stats = ui.stats:GetText()
  EXPECT("shows the market price", stats:find("Market price", 1, true) ~= nil, stats)
  EXPECT("shows buyers and sellers", stats:find("Buyers (WTB):|r 4g typical, 3 seen", 1, true) and stats:find("Sellers (WTS):|r 6g", 1, true), stats)
  EXPECT("shows the seller's mats price too", stats:find("With the seller's mats: 55g", 1, true) ~= nil, stats)
  EXPECT("icon is the arcanite bar", ui.icon.thing and ui.icon.thing.item == 12360)
  local dots = 0
  for _, d in ipairs(ui.lines.price.dots) do if d:IsShown() then dots = dots + 1 end end
  EXPECT("graph plots the price", dots >= 1, dots)
  EXPECT("total data points shown", ui.total:GetText():find("Total data points: %d+ %(last 7d%)") ~= nil, ui.total:GetText())
  EXPECT("the detail counts its data points", stats:find("data points in the last 7d", 1, true) ~= nil, stats)
  local lastHit
  for _, h in ipairs(ui.hits) do if h:IsShown() then lastHit = h end end
  lastHit:GetScript("OnEnter")(lastHit)
  EXPECT("hovering the newest period says how many points made it", ui.lastTip and ui.lastTip:find("from %d+ data point") ~= nil, ui.lastTip)
  for i, b in ipairs(ui.periodBtns) do CLICK(b, "period " .. i) end
  EXPECT("period buttons switch", state.period == 4)
  EXPECT("the chosen period's radio is on, the others off", ui.periodBtns[4]:GetChecked() and not ui.periodBtns[1]:GetChecked())
  CLICK(ui.modeBtns.price, "seller brings mats")
  EXPECT("seller radio on", ui.modeBtns.price:GetChecked() and not ui.modeBtns.tip:GetChecked())
  EXPECT("seller's mats view", state.mode == "price" and ui.stats:GetText():find("55g", 1, true) ~= nil, ui.stats:GetText())
  CLICK(ui.sortBtn, "sort")
  EXPECT("sort switches", state.sort == "moves")
  CLICK(OpportunistMarketRow1, "row 1")
  -- only what this character can do: a mage with no recipes can't transmute
  OpportunistMarketMine:SetChecked(true); CLICK(OpportunistMarketMine, "only mine")
  EXPECT("only mine saved", OpportunistDB.marketMine == true)
  EXPECT("only mine hides what you can't do", #select(2, NS.MarketWindowState()) == 0, #select(2, NS.MarketWindowState()))
  OpportunistCharDB.recipes[17187] = { name = "Transmute: Arcanite", output = 12360, prof = "alchemy", cd = "arcanite" }
  SLASH("market")
  local mineList = entries(select(2, NS.MarketWindowState()))
  EXPECT("only mine shows it once the recipe is known", #mineList == 1 and mineList[1].key == "cd:arcanite", #mineList)
  OpportunistMarketMine:SetChecked(false); CLICK(OpportunistMarketMine, "all")
  local all = entries(select(2, NS.MarketWindowState()))
  EXPECT("unchecked shows everything again", #all == 2, #all)
  local robeGroup
  for _, it in ipairs(select(2, NS.MarketWindowState())) do if it.header and it.label:find("not known", 1, true) then robeGroup = true end end
  EXPECT("a crafted item from an unknown profession gets its own group", robeGroup)
  -- a general ask: "(general)", a count instead of a price
  observe("LF blacksmith 2g tip", "H"); observe("LF bs, 3g tip", "I")
  SLASH("market black")
  local gen = entries(select(2, NS.MarketWindowState()))[1]
  EXPECT("general ask named (general)", gen and gen.label == "Blacksmithing (general)", gen and gen.label)
  EXPECT("general ask shows asks, not a price", OpportunistMarketRow2.price:GetText():find("2 asks", 1, true) ~= nil, OpportunistMarketRow2.price:GetText())
  EXPECT("its detail says it's a rough guide", ui.stats:GetText():find("rough guide", 1, true) ~= nil, ui.stats:GetText())
  SLASH("market zzz")
  EXPECT("a search with no match empties the list", #select(2, NS.MarketWindowState()) == 0)
  SLASH("forget market")
  EXPECT("/opp forget market clears", OpportunistDB.markets.PvE == nil)
end

if SCENARIO == "conditions" then
  -- recipes from the profession window
  STUB.recipeIDs = { 17187, 3452 }
  STUB.recipes = { [17187] = { name = "Transmute: Arcanite", output = 12360 }, [3452] = { name = "Mighty Troll's Blood Potion", output = 3826 } }
  STUB.recipeCD = { [17187] = 3600 }
  C_TradeSkillUI.GetTradeSkillLine = function() return "Alchemy", 120, 150 end -- Forever: name first, then rank
  FIRE("TRADE_SKILL_SHOW"); TICK(1)
  FIRE("TRADE_SKILL_LIST_UPDATE"); TICK(1); FIRE("TRADE_SKILL_LIST_UPDATE"); TICK(1)
  local scans = 0
  for _, e in ipairs(OpportunistDB.journal) do if e.step == "recipes-read" then scans = scans + 1 end end
  EXPECT("an unchanged rescan isn't journaled again", scans == 1, scans)
  C_TradeSkillUI.GetTradeSkillLine = nil
  C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionName = "Tailoring" } end
  EXPECT("modern profession info", NS.ProfessionKey() == "tailoring")
  C_TradeSkillUI.GetBaseProfessionInfo = nil
  C_TradeSkillUI.GetTradeSkillLine = function() return 171, "Alchemy" end
  EXPECT("skill line id before the name", NS.ProfessionKey() == "alchemy")
  local r = OpportunistCharDB.recipes[17187]
  EXPECT("arcanite recipe read as a cooldown", r and r.cd == "arcanite" and r.prof == "alchemy")
  EXPECT("profession noted", OpportunistCharDB.profs.alchemy == true)
  local ok, why = NS.Ready({ kind = "cd", recipeID = 17187 })
  EXPECT("cooldown from the window counts", ok == false and why:find("cooldown"), why)
  OpportunistCharDB.cdReady[17187] = nil
  EXPECT("ready once the cooldown is gone", NS.Ready({ kind = "cd", recipeID = 17187 }) == true)
  SLASH("recipes")
  -- city, tiers, group
  EXPECT("Orgrimmar is a city", NS.InCity() == true)
  STUB.zone = "Durotar"; EXPECT("Durotar isn't", NS.InCity() == false); STUB.zone = "Orgrimmar"
  EXPECT("trade tier", NS.Tier("CHAT_MSG_CHANNEL", "Trade - City", "g1") == "trade")
  EXPECT("general is the zone", NS.Tier("CHAT_MSG_CHANNEL", "General - Orgrimmar", "g1") == "zone")
  EXPECT("this city is the default", NS.DB().where.maxTier == "zone")
  EXPECT("a Trade poster nobody has placed is in some city", NS.Tier("CHAT_MSG_CHANNEL", "Trade - City", "g7", "Farwen") == "trade")
  FIRE("CHAT_MSG_CHANNEL", "anyone know where the bank is", "Farwen-Forever", "", "", "", "", 0, 0, "General - Orgrimmar", 0, 0, "g7")
  EXPECT("after General here, their Trade post is this city", NS.Tier("CHAT_MSG_CHANNEL", "Trade - City", "g7", "Farwen") == "zone")
  STUB.zone = "Undercity"
  EXPECT("seen in another city: not this one", NS.Tier("CHAT_MSG_CHANNEL", "Trade - City", "g7", "Farwen") == "trade")
  STUB.zone = "Orgrimmar"
  STUB.friends = { "Pal" }
  EXPECT("a friend with no area: unknown", NS.IsHere("Pal") == nil)
  STUB.friends = {}
  STUB.visible = { g1 = "nameplate3" }
  EXPECT("visible means nearby", NS.Tier("CHAT_MSG_CHANNEL", "Trade - City", "g1") == "nearby")
  EXPECT("solo", NS.Solo() == true)
  STUB.group = { "Grimbold" }
  EXPECT("grouped with a stranger", NS.Solo() == false)
  FIRE("CHAT_MSG_WHISPER_INFORM", "sure, inv", "Grimbold-Forever")
  EXPECT("grouped with a customer still counts as solo", NS.Solo() == true)
  TICK(1000)
  EXPECT("not once the customer is old news", NS.Solo() == false)
  STUB.group = {}
  STUB.combat = true; EXPECT("combat is busy", NS.Busy() == "in combat"); STUB.combat = false
  -- portals
  local port = { kind = "service", service = "ports", key = "port:uc", spell = 11418 }
  local _, w1 = NS.Ready(port); EXPECT("portal needs the spell", w1 == "you don't know that portal", w1)
  STUB.spells[11418] = true
  local _, w2 = NS.Ready(port); EXPECT("portal needs a rune", w2 == "no Rune of Portals", w2)
  STUB.items[17032] = 5; EXPECT("portal ready", NS.Ready(port) == true)
  local _, w3 = NS.Ready({ kind = "service", service = "ports", key = "port:org", spell = 11418 })
  EXPECT("no portal to where they already are", w3 == "they're already here", w3)
  -- minimum tips
  SLASH("tip cd 2g"); EXPECT("/opp tip cd 2g", OpportunistDB.minTip.cd == 20000)
  SLASH("tip arcanite 5g"); EXPECT("/opp tip arcanite 5g", OpportunistDB.tipOverrides["cd:arcanite"] == 50000)
  SLASH("tip arcanite clear"); EXPECT("/opp tip arcanite clear", OpportunistDB.tipOverrides["cd:arcanite"] == nil)
  SLASH("tip arcanite suggest"); SLASH("tip"); SLASH("tip nonsense 2g")
end

if SCENARIO == "react" then
  OpportunistCharDB.recipes[17187] = { name = "Transmute: Arcanite", output = 12360, prof = "alchemy", cd = "arcanite" }
  STUB.class = "WARRIOR"
  OpportunistDB.where.maxTier = "trade" -- these Trade posters haven't been placed in this city
  -- a market: three asks around 4g
  local function chat(msg, who, channel, guid, event)
    return NS.HandleMessage(event or "CHAT_MSG_CHANNEL", msg, who, channel or "Trade - City", guid)
  end
  chat("LF arcanite 3g tip", "Ann"); chat("LF arcanite 4g tip", "Bo"); chat("LF arcanite 5g tip", "Cy")
  EXPECT("market built from Trade", NS.MarketStats("cd:arcanite").median == 40000)
  EXPECT("the first ask had no market to judge by", NS.CardsShown()[3].decision.band == "unknown")
  EXPECT("asks became cards", #NS.CardsShown() == 3, #NS.CardsShown())
  EXPECT("nothing sent without a click", #STUB.sent == 0)
  NS.DismissCard(NS.CardsShown()[1]); NS.DismissCard(NS.CardsShown()[1]); NS.DismissCard(NS.CardsShown()[1])
  -- the user's rule: over market, solo, nearby -> sends by itself (once auto-send is on and they're present)
  OpportunistDB.auto.enabled = true
  STUB.cursor = { 5, 5 }; TICK(1)
  STUB.visible = { gNear = "nameplate1" }
  local opp = chat("LF arcanite transmute 6g tip", "Dee", "Trade - City", "gNear")
  EXPECT("over market + nearby: auto", opp and opp.decision.action == "auto", opp and opp.decision.action)
  EXPECT("auto whispered once", #STUB.sent == 1 and STUB.sent[1].to == "Dee", STUB.sent[1] and STUB.sent[1].msg)
  EXPECT("card says it was sent", opp and opp.sentHow == "auto")
  -- below market, nearby: card with how far below, Send button sends
  local low = chat("LF arcanite 3g tip", "Eve", "Trade - City", "gNear")
  EXPECT("below market: a card", low and low.decision.action == "popup" and low.decision.band == "below")
  EXPECT("summary says how far below", low and low.summary:find("33%% below market %(4g 50s%)"), low and low.summary)
  CLICK(OpportunistCard1.send, "Send")
  EXPECT("Send whispers", #STUB.sent == 2 and STUB.sent[2].to == "Eve")
  -- over market but far (Trade only): card, not auto
  local far = chat("LF arcanite 7g tip", "Fay")
  EXPECT("far: card, not sent", far and far.decision.action == "popup" and #STUB.sent == 2, far and far.summary)
  EXPECT("says why not sent", far and far.summary:find("not close enough"), far and far.summary)
  CLICK(OpportunistCard1.counter, "Counter (hidden but clickable in the stub)")
  -- guards: away from the keyboard
  STUB.time = STUB.time + 500
  local away = chat("LF arcanite 8g tip", "Gus", "Trade - City", "gNear")
  EXPECT("no input for a while: not sent", away and not away.sentHow and away.decision.autoWhy:find("no input"), away and away.decision.autoWhy)
  STUB.cursor = { 9, 9 }; TICK(1); STUB.afk = true
  local afk = chat("LF arcanite 8g tip", "Hal", "Trade - City", "gNear")
  EXPECT("AFK: not sent", afk and afk.decision.autoWhy == "you're AFK", afk and afk.decision.autoWhy)
  STUB.afk = false
  EXPECT("the same ask twice is one card", chat("LF arcanite 8g tip", "Hal", "Trade - City", "gNear") == nil)
  -- conditions
  STUB.group = { "Stranger" }
  EXPECT("grouped: nothing", chat("LF arcanite 8g tip", "Ivy") == nil)
  STUB.group = {}
  EXPECT("an ad is not an ask", chat("LFW arcanite transmutes 2g", "Jay") == nil)
  EXPECT("muted player", (function() OpportunistDB.muted.kim = time() + 100; return chat("LF arcanite 8g", "Kim") == nil end)())
  SLASH("why"); SLASH("test"); SLASH("test LF mooncloth")
  SLASH("send"); SLASH("counter"); SLASH("dismiss")
  Opportunist_SendNewest(); Opportunist_DismissNewest()
  TICK(200)
  EXPECT("old cards go", #NS.CardsShown() == 0, #NS.CardsShown())
end

if SCENARIO == "deals" then
  STUB.class = "MAGE"
  STUB.cursor = { 1, 2 }; TICK(1)
  local orders = {}
  WaterboyReimaginedAPI = { AddTemporaryOrder = function(name, water, food, source) orders[#orders + 1] = { name, water, food, source } end }
  STUB.spells[6127] = true -- Conjure Water rank 4: Spring Water, level 25
  EXPECT("level 55 water is beyond this mage: no card", NS.HandleMessage("CHAT_MSG_SAY", "WTB lvl 55 water 2 stacks", "Wex", nil, nil) == nil)
  EXPECT("level 25 water is fine", NS.Match.Find(NS.Parse.Message("WTB spring water"), NS.Known())[1].mine == true)
  local oldLevel, oldVisible = STUB.level, STUB.visible
  STUB.level, STUB.visible = 48, { gw = "nameplate1" }
  EXPECT("a level 48 asking for water wants level 45: beyond this mage", NS.HandleMessage("CHAT_MSG_SAY", "LF mage water pls", "Lev", nil, "gw") == nil)
  STUB.level = 22
  EXPECT("a level 22 asking for water: Purified, fine", NS.HandleMessage("CHAT_MSG_SAY", "LF mage water pls", "Low", nil, "gw") ~= nil)
  NS.DismissCard(NS.CardsShown()[1])
  STUB.level, STUB.visible = oldLevel, oldVisible
  STUB.spells[6127] = nil
  STUB.spells[10140] = true -- the top water (55): an ask from someone whose level isn't known fits
  local opp = NS.HandleMessage("CHAT_MSG_SAY", "LF mage water 2 stacks pls", "Mo", nil, nil)
  EXPECT("water ask is a card", opp and opp.match.key == "svc:water", opp and opp.summary)
  CLICK(OpportunistCard1.send, "Send water")
  EXPECT("water offer names the stacks", STUB.sent[1] and STUB.sent[1].msg:find("2 stacks of water"), STUB.sent[1] and STUB.sent[1].msg)
  STUB.items[8079] = 25
  FIRE("CHAT_MSG_WHISPER", "yes please!", "Mo")
  EXPECT("yes adds the order to Waterboy", orders[1] and orders[1][1] == "Mo" and orders[1][2] == 2 and orders[1][4] == "Opportunist")
  local short = false
  for _, l in ipairs(LOG) do if l:find("you have 1. Start conjuring: Waterboy", 1, true) then short = true end end
  EXPECT("short on water: start conjuring", short)
  FIRE("CHAT_MSG_WHISPER", "yes", "Mo")
  EXPECT("agreeing twice adds once", #orders == 1)
  -- portal deal agreed by opening a trade
  STUB.spells[11418] = true; STUB.items[17032] = 1
  local port = NS.HandleMessage("CHAT_MSG_SAY", "anyone port to uc?", "Ned", nil, nil)
  EXPECT("portal ask is a card", port and port.match.key == "port:uc", port and port.summary)
  SLASH("send")
  EXPECT("portal offer", STUB.sent[2] and STUB.sent[2].msg:find("port you to Undercity"), STUB.sent[2] and STUB.sent[2].msg)
  STUB.tradeWith = "Ned"; FIRE("TRADE_SHOW")
  local said = false
  for _, l in ipairs(LOG) do if l:find("invite them, then cast Portal to Undercity", 1, true) then said = true end end
  EXPECT("trade opened = yes: invite and cast", said)
  EXPECT("a stranger's yes does nothing", (function() FIRE("CHAT_MSG_WHISPER", "yes", "Zed"); return #orders == 1 end)())
  EXPECT("yes and no", NS.IsYes("ok ty") and NS.IsYes("Sure!") and not NS.IsYes("no thanks im good") and not NS.IsYes("nvm found one"))
  WaterboyReimaginedAPI = nil
end

if SCENARIO == "settings" then
  SLASH("")
  EXPECT("/opp opens the settings", STUB.settingsOpened == true)
  local show = rawget(OpportunistSettings, "__s_OnShow")
  local ok, err = pcall(show, OpportunistSettings)
  EXPECT("settings page builds", ok, err)
  pcall(show, OpportunistSettings)
  STUB.menu = {}
  local dd = OpportunistDropdown1
  rawget(dd, "__init")()
  local verbose = false
  for _, info in ipairs(STUB.menu) do if info.text == "Verbose" then verbose = true end end
  EXPECT("log dropdown offers verbose on a dev build", verbose)
  for _, info in ipairs(STUB.menu) do if info.text == "Basic" then info.func() end end
  EXPECT("picking Basic saves it", OpportunistDB.log == "basic")
  -- every dropdown's menu builds and picks without errors
  local i = 2
  while rawget(_G, "OpportunistDropdown" .. i) do
    STUB.menu = {}
    local okI, e = pcall(rawget(_G["OpportunistDropdown" .. i], "__init"))
    if not okI then EXPECT("dropdown " .. i, false, e) end
    if STUB.menu[1] then pcall(STUB.menu[1].func) end
    i = i + 1
  end
  EXPECT("all dropdowns built", i > 8, i - 1)
  EXPECT("over-market dropdown picked auto", OpportunistDB.react.above == "auto")
  SLASH("settings"); SLASH("options")
end

if SCENARIO == "share" then
  local W = NS.Wire
  EXPECT("defaults: friends and guild", db.share.send == "friendsguild" and db.share.accept == "friendsguild")
  STUB.guild, STUB.friends = true, { "Pal" }
  TICK(25) -- the login request goes out after 20s, one message per 1.2s
  TICK(2); TICK(2)
  local req = 0
  for _, m in ipairs(STUB.addon) do if m.msg:sub(1, 2) == "1Q" then req = req + 1 end end
  EXPECT("asks guild and friends for news at login", req == 2, req)
  STUB.addon = {}
  -- your own observation is queued, then sent to guild and the friend
  local p = NS.Parse.Message("LF arcanite transmute 3g tip")
  NS.Observe(p, NS.Match.Find(p, {}), "Asker")
  TICK(31); TICK(2); TICK(2)
  local kinds = {}
  for _, m in ipairs(STUB.addon) do if m.msg:find("cd:arcanite", 1, true) then kinds[m.kind] = true end end
  EXPECT("own observation sent to guild and friend", kinds.GUILD and kinds.WHISPER)
  local now = time()
  local function count(shared)
    local n = 0
    for _, o in ipairs(db.markets.PvE["cd:arcanite"].tip) do if (o.s and true or false) == shared then n = n + 1 end end
    return n
  end
  local batch = W.Pack({ { key = "cd:arcanite", mode = "tip", role = "ask", c = 50000, h = 11, t = now - 60 },
    { key = "cd:arcanite", mode = "tip", role = "ask", c = 60000, h = 12, t = now - 120 } })[1]
  FIRE("CHAT_MSG_ADDON", "OppMkt", batch, "GUILD", "Guildie")
  EXPECT("guild observations stored as shared", count(true) == 2, count(true))
  EXPECT("own observation kept apart", count(false) == 1, count(false))
  FIRE("CHAT_MSG_ADDON", "OppMkt", batch, "GUILD", "Guildie")
  EXPECT("a repeat isn't stored twice", count(true) == 2, count(true))
  local other = W.Pack({ { key = "cd:arcanite", mode = "tip", role = "ask", c = 70000, h = 13, t = now - 30 } })[1]
  FIRE("CHAT_MSG_ADDON", "OppMkt", other, "WHISPER", "Stranger")
  EXPECT("a stranger's whisper is refused", count(true) == 2, count(true))
  FIRE("CHAT_MSG_ADDON", "OppMkt", other, "CHANNEL", "Stranger")
  EXPECT("the shared channel is refused unless everyone", count(true) == 2, count(true))
  FIRE("CHAT_MSG_ADDON", "OtherAddon", other, "GUILD", "Guildie")
  FIRE("CHAT_MSG_ADDON", "OppMkt", "1Ogarbage;;,,", "GUILD", "Guildie")
  EXPECT("other prefixes and garbage ignored", count(true) == 2, count(true))
  -- a friend's request is answered by whisper with your own observations only
  STUB.addon = {}
  FIRE("CHAT_MSG_ADDON", "OppMkt", W.Request(now - 3600), "WHISPER", "Pal")
  TICK(10); TICK(2)
  local reply = STUB.addon[1]
  EXPECT("request answered by whisper", reply and reply.kind == "WHISPER" and reply.to == "Pal", reply and reply.kind)
  local _, list = W.Unpack(reply and reply.msg or "", time())
  EXPECT("reply carries only your own", list and #list == 1 and list[1].c == 30000, list and #list)
  -- accept off: nothing is taken in
  SLASH("share guild off")
  EXPECT("/opp share sets both", db.share.send == "guild" and db.share.accept == "off")
  FIRE("CHAT_MSG_ADDON", "OppMkt", other, "GUILD", "Guildie")
  EXPECT("accept off refuses guild", count(true) == 2, count(true))
  SLASH("share everyone everyone")
  EXPECT("everyone joins the channel", STUB.channels.OpportunistMarket ~= nil)
  FIRE("CHAT_MSG_ADDON", "OppMkt", other, "CHANNEL", "Stranger")
  EXPECT("everyone accepts the channel", count(true) == 3, count(true))
  SLASH("share bogus"); SLASH("share")
  local said = false
  for _, l in ipairs(LOG) do if l:find("3 observations in the PvE market came from other players", 1, true) then said = true end end
  EXPECT("/opp share reports", said)
  SLASH("share off")
  STUB.addon = {}
  NS.Observe(p, NS.Match.Find(p, {}), "Asker2")
  TICK(31); TICK(2)
  local sentObs = 0
  for _, m in ipairs(STUB.addon) do if m.msg:sub(1, 2) == "1O" then sentObs = sentObs + 1 end end
  EXPECT("send off sends no observations", sentObs == 0, sentObs)
end

if SCENARIO == "cdprofit" then
  local G = 10000
  STUB.class = "WARRIOR"
  STUB.recipeIDs = { 17187 }
  STUB.recipes = { [17187] = { name = "Transmute: Arcanite", output = 12360, mats = { { 12363, 1 }, { 12359, 1 } } } }
  FIRE("TRADE_SKILL_SHOW"); TICK(1)
  local r = OpportunistCharDB.recipes[17187]
  EXPECT("cooldown mats read from the recipe", r and r.mats and #r.mats == 2 and r.makes == 1)
  SLASH("cd")
  local said = false
  for _, l in ipairs(LOG) do if l:find("install Auctionator or TSM", 1, true) then said = true end end
  EXPECT("/opp cd says where prices come from", said)
  -- Auctionator prices: bar 60g, crystal 30g, thorium 2g; a trade tip of 10g
  local prices = { [12360] = 60 * G, [12363] = 30 * G, [12359] = 2 * G }
  Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return prices[id] end } } }
  for i = 1, 3 do
    NS.Market.Observe(NS.MarketStore(), "cd:arcanite", "tip", "ask", 10 * G, i, time()) end
  local function told() local n = 0; for _, l in ipairs(LOG) do if l:find("^chat:") and l:find("Transmute: Arcanite is ready", 1, true) then n = n + 1 end end; return n end
  STUB.money = 5 * G
  NS.CheckCooldownProfit()
  EXPECT("no alert without the money for the mats", told() == 0, told())
  STUB.money = 100 * G
  STUB.zone = "Durotar"
  NS.CheckCooldownProfit()
  EXPECT("no alert outside a city", told() == 0, told())
  STUB.zone = "Orgrimmar"
  NS.CheckCooldownProfit()
  EXPECT("alert: ready, in a city, 15g better than a tip, affordable", told() == 1, told())
  local line
  for _, l in ipairs(LOG) do if l:find("is ready", 1, true) then line = l end end
  EXPECT("says what to buy, what to post, and the margin", line and line:find("buy 1 item 12363 and 1 item 12359 (32g)", 1, true)
    and line:find("post item 12360 at 60g", 1, true) and line:find("25g profit", 1, true) and line:find("15g more than a trade tip", 1, true), line)
  NS.CheckCooldownProfit()
  EXPECT("not again until the snooze is over", told() == 1, told())
  OpportunistDB.cdProfit.threshold = 20 * G
  OpportunistCharDB.cdTold = {}
  NS.CheckCooldownProfit()
  EXPECT("not when it beats a tip by less than the threshold", told() == 1, told())
  OpportunistDB.cdProfit.threshold = 5 * G
  OpportunistCharDB.cdReady[17187] = time() + 3600
  NS.CheckCooldownProfit()
  EXPECT("not while on cooldown", told() == 1, told())
  SLASH("cd")
end

if SCENARIO == "demo" then
  -- The tour: every step runs on made-up data, nothing is sent or saved, and the guard refuses every action.
  local function dump(t, seen)
    if type(t) ~= "table" then return tostring(t) end
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do
      local v = t[k]; if v == nil then v = t[tonumber(k)] end
      out[#out + 1] = k .. "=" .. dump(v)
    end
    return "{" .. table.concat(out, ",") .. "}"
  end
  db.log = "basic"
  db.auto.enabled = true -- the player's real auto-send is on: the tour must still send nothing
  local before, beforeChar = dump(OpportunistDB), dump(OpportunistCharDB)
  SLASH("demo")
  EXPECT("the tour starts on step 1", NS.demo and NS.demo.step == 1)
  EXPECT("a card shows", OpportunistCard1 and OpportunistCard1:IsShown())
  EXPECT("the panel shows beside it", OpportunistDemoPanel and OpportunistDemoPanel:IsShown())
  EXPECT("cards carry the DEMO marker", NS.DemoMarked())
  local demoLine = false
  for _, l in ipairs(LOG) do if l:find("DEMO", 1, true) and l:find("Sample Buyer", 1, true) then demoLine = true end end
  EXPECT("chat lines say DEMO", demoLine)
  -- the guard: Send, Counter, Edit, the key binding and the slash command all refuse
  CLICK(OpportunistCard1.send, "Send")
  SLASH("send"); Opportunist_SendNewest("key"); SLASH("counter")
  CLICK(OpportunistCard1.edit, "Edit")
  EXPECT("no whisper sent", #STUB.sent == 0, #STUB.sent)
  EXPECT("Edit opens nothing", STUB.opened == nil, STUB.opened)
  EXPECT("Whisper refuses", NS.Whisper({ sender = "Sample Buyer", match = { label = "x", key = "cd:arcanite" } }, false, "click") == false)
  local refused = false
  for _, l in ipairs(LOG) do if l:find("Not in the tour: nothing is whispered", 1, true) then refused = true end end
  EXPECT("the refusal says what Send would have whispered", refused)
  for i = 2, #NS.DemoSteps() do
    SLASH("demo next")
    EXPECT("step " .. i .. " (" .. NS.DemoSteps()[i].key .. ")", NS.demo and NS.demo.step == i)
  end
  local auto, water, ahNote, mkt = false, false, false, false
  for _, l in ipairs(LOG) do
    if l:find("not sent: the tour never sends", 1, true) then auto = true end
    if l:find("said yes to 2 stacks of water", 1, true) then water = true end
    if l:find("Transmute: Arcanite is ready", 1, true) then ahNote = true end
  end
  EXPECT("auto-send step: the card says it wasn't sent", auto)
  EXPECT("deals step: the yes notice", water)
  EXPECT("cooldowns step: the AH notice", ahNote)
  local realTips = 0
  for _, m in ipairs({ "SetItemByID", "SetSpellByID", "SetHyperlink", "SetBagItem" }) do GameTooltip[m] = function() realTips = realTips + 1 end end
  SLASH("demo market")
  local _, list = NS.MarketWindowState()
  for _, it in ipairs(list) do if it.key == "cd:arcanite" then mkt = true end end
  EXPECT("market step: the made-up market lists arcanite", mkt and OpportunistMarketFrame:IsShown())
  local _, _, ui = NS.MarketWindowState()
  ui.icon:GetScript("OnEnter")(ui.icon)
  EXPECT("the demo tooltip is built by hand", (NS.demo.tooltips or 0) == 1 and realTips == 0, realTips)
  STUB.items[8079] = 200
  SLASH("demo deals")
  local bags = false
  for _, l in ipairs(LOG) do if l:find("you have 0. Start conjuring", 1, true) then bags = true end end
  EXPECT("the tour ignores real bags (200 water in them)", bags)
  STUB.items[8079] = nil
  SLASH("demo whatsnew")
  EXPECT("demo whatsnew stages the popup", OpportunistWhatsNew and OpportunistWhatsNew:IsShown())
  OpportunistWhatsNew:Hide()
  SLASH("log verbose"); SLASH("off"); SLASH("tip arcanite 9g")
  NS.ShareObservation("cd:arcanite", "tip", "ask", 50000, 1, time()); TICK(60)
  EXPECT("no addon messages", #STUB.addon == 0, #STUB.addon)
  FIRE("CHAT_MSG_CHANNEL", "LF arcanite 5g tip", "Realbuyer-Realm", "", "2. Trade - City", "", "", 0, 2, "Trade - City")
  EXPECT("real chat is paused", #NS.CardsShown() == 0)
  SLASH("demo off")
  EXPECT("the tour ends", NS.demo == nil and not OpportunistDemoPanel:IsShown())
  EXPECT("no whisper sent at all", #STUB.sent == 0, #STUB.sent)
  EXPECT("saved settings untouched", dump(OpportunistDB) == before)
  EXPECT("saved character data untouched", dump(OpportunistCharDB) == beforeChar)
  EXPECT("ns.DB is the saved table again", NS.DB() == OpportunistDB)
  SLASH("demo back"); EXPECT("back with no tour starts it", NS.demo and NS.demo.step == 1)
  SLASH("demo shots"); EXPECT("dev build: screenshot mode hides the marker", not NS.DemoMarked() and NS.demo.shots)
  SLASH("demo shots counter"); EXPECT("shots with a step goes there, still on", NS.demo.shots and NS.demo.step == 2 and #NS.CardsShown() == 2, #NS.CardsShown())
  SLASH("demo shots off"); EXPECT("shots off shows the marker again", NS.DemoMarked())
  SLASH("demo off")
end

if SCENARIO == "whatsnew" then
  -- A fresh install: the Welcome popup once login settles; closing it remembers the version.
  EXPECT("fresh install seen", NS.freshInstall == true)
  TICK(5)
  EXPECT("welcome shows", OpportunistWhatsNew and OpportunistWhatsNew:IsShown())
  EXPECT("it says welcome", OpportunistWhatsNew.title:GetText():find("Welcome", 1, true) ~= nil)
  CLICK(OpportunistWhatsNew.close, "Close")
  EXPECT("closing remembers the newest version", db.lastSeenVersion == NS.WhatsNew[1].v, db.lastSeenVersion)
  -- An upgrade from a version before the newest highlights
  NS.freshInstall = false
  db.lastSeenVersion = "0.1.2"
  NS.CheckWhatsNew()
  EXPECT("What's new shows", OpportunistWhatsNew:IsShown() and OpportunistWhatsNew.title:GetText():find("What's new", 1, true) ~= nil)
  EXPECT("with the highlights", OpportunistWhatsNew.text:GetText():find("Take the tour", 1, true) ~= nil, OpportunistWhatsNew.text:GetText())
  CLICK(OpportunistWhatsNew.tour, "Take the tour")
  EXPECT("Take the tour starts the full tour", NS.demo and NS.demo.step == 1 and not OpportunistWhatsNew:IsShown())
  EXPECT("and the version is remembered in the saved data", OpportunistDB.lastSeenVersion == NS.WhatsNew[1].v and NS.DB() ~= OpportunistDB)
  SLASH("demo off")
  OpportunistWhatsNew:Hide()
  NS.CheckWhatsNew()
  EXPECT("not again once seen", not OpportunistWhatsNew:IsShown())
  -- In combat it waits
  db.lastSeenVersion = "0.1.2"; STUB.combat = true
  NS.CheckWhatsNew()
  EXPECT("not in combat", not OpportunistWhatsNew:IsShown())
  STUB.combat = false; FIRE("PLAYER_REGEN_ENABLED")
  EXPECT("after combat", OpportunistWhatsNew:IsShown())
  OpportunistWhatsNew:Hide()
  SLASH("whatsnew")
  EXPECT("/opp whatsnew shows it again", OpportunistWhatsNew:IsShown())
  OpportunistWhatsNew:Hide()
  EXPECT("and doesn't lower the version seen", db.lastSeenVersion == NS.WhatsNew[1].v, db.lastSeenVersion)
end

if SCENARIO == "laglens" then
  EXPECT("registers a provider at load", type(LAGLENS.provider) == "function")
  local s = LAGLENS.provider("api")
  EXPECT("state is a small plain table", type(s) == "table" and s.enabled == true and s.cards == 0 and s.share_outbox == 0, s and (tostring(s.enabled) .. " " .. tostring(s.cards) .. " " .. tostring(s.share_outbox)))
  FIRE("CHAT_MSG_CHANNEL", "LF arcanite transmute 5g tip", "Somebody", "", "2. Trade - City", "", 0, 0, "", "Trade - City")
  EXPECT("chat counted", (LAGLENS.counts["Opportunist/chat"] or 0) == 1, LAGLENS.counts["Opportunist/chat"])
  SLASH("off")
  FIRE("CHAT_MSG_CHANNEL", "LF arcanite transmute 5g tip", "Somebody", "", "2. Trade - City", "", 0, 0, "", "Trade - City")
  EXPECT("no chat counted while off", (LAGLENS.counts["Opportunist/chat"] or 0) == 1, LAGLENS.counts["Opportunist/chat"])
  SLASH("on")
  for k in pairs(LAGLENS.counts) do EXPECT("count key is a constant word: " .. k, not k:find("Somebody") and not k:find("arcanite")) end
end

if SCENARIO == "rulesets" then
  local W, now = NS.Wire, time()
  local PVP, KEY = { [1] = true }, "cd:arcanite"
  local function observe(msg, who) local p = NS.Parse.Message(msg); return NS.Observe(p, NS.Match.Find(p, {}), who) end
  local function n() local s = NS.MarketStats(KEY); return s and s.n or 0 end
  EXPECT("no rule active is PvE", NS.MarketScope() == "PvE", NS.MarketScope())
  observe("LF arcanite transmute 3g tip", "A"); observe("LF arcanite transmute 4g tip", "B")
  STUB.rules = PVP
  EXPECT("the PvP rule is PvP", NS.MarketScope() == "PvP", NS.MarketScope())
  EXPECT("PvE prices don't show on PvP", n() == 0, n())
  observe("LF arcanite transmute 9g tip", "C")
  SLASH("market")
  local _, _, ui = NS.MarketWindowState()
  EXPECT("the window names its ruleset", ui.title:GetText():find("(PvP)", 1, true), ui.title:GetText())
  STUB.rules = { [1] = true, [2] = true }; EXPECT("RP-PvP is its own", NS.MarketScope() == "RPPvP" and n() == 0)
  STUB.rules = { [3] = true }; EXPECT("so is Hardcore", NS.MarketScope() == "HC")
  STUB.rules = nil; EXPECT("back on PvE: its own two", n() == 2, n())
  -- sharing: another ruleset's data is refused, an older build's only when it was just seen
  STUB.guild = true
  local function guild(c, h, age, scope)
    FIRE("CHAT_MSG_ADDON", "OppMkt", W.Pack({ { key = KEY, mode = "tip", role = "ask", c = c, h = h, t = now - age } }, scope)[1], "GUILD", "Guildie")
  end
  guild(50000, 11, 900, "PvP"); EXPECT("PvP data refused on PvE", n() == 2, n())
  guild(50000, 12, 900, "PvE"); EXPECT("PvE data taken", n() == 3, n())
  guild(50000, 13, 900); EXPECT("an older build's history refused", n() == 3, n())
  guild(50000, 14, 30); EXPECT("what it just saw taken", n() == 4, n())
  -- the market from before: set aside, claimed on request
  local old = {}
  NS.Market.Observe(old, KEY, "tip", "ask", 20000, 21, now, nil, now - 50)
  NS.Market.Observe(old, KEY, "tip", "ask", 20000, 22, now, nil, now - 40)
  db.market = old
  FIRE("PLAYER_LOGIN")
  EXPECT("older data set aside, not used", db.market == nil and db.marketMixed ~= nil and n() == 4, n())
  local said = false
  for _, l in ipairs(LOG) do if l:find("The 2 tips and prices seen before", 1, true) then said = true end end
  EXPECT("and says so", said)
  SLASH("claim market")
  EXPECT("claimed into this ruleset", db.marketMixed == nil and n() == 6, n())
  SLASH("forget market")
  STUB.rules = PVP; EXPECT("forgetting PvE leaves PvP", n() == 1, n())
end

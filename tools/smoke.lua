-- Drives the addon in tools/run.js's stubbed WoW (tools/wowstub.lua). One run per scenario below.
-- scenarios: basic market conditions react deals settings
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
  observe("LF arcanite 4g tip", "B"); observe("lf arcanite, 5g", "C")
  EXPECT("two things in one message aren't", observe("LF arcanite and mooncloth 5g", "D") == false)
  EXPECT("a message with no amount isn't", observe("LF arcanite", "E") == false)
  local s = NS.MarketStats("cd:arcanite")
  EXPECT("median from three asks", s and s.median == 40000, s and s.median)
  SLASH("market"); SLASH("market arca"); SLASH("market zzz"); SLASH("market trend"); SLASH("market trend 1y"); SLASH("market trend 2w")
  local listed = false
  for _, l in ipairs(LOG) do if l:find("Arcanite transmute: 4g (3 seen", 1, true) then listed = true end end
  EXPECT("/opp market lists it", listed)
  SLASH("forget market")
  EXPECT("/opp forget market clears", next(OpportunistDB.market) == nil)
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

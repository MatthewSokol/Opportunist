-- Drives the addon in tools/run.js's stubbed WoW (tools/wowstub.lua). One run per scenario below.
-- scenarios: basic market conditions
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
  SLASH("market"); SLASH("market arca"); SLASH("market zzz")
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
  C_TradeSkillUI.GetTradeSkillLine = function() return 171, "Alchemy" end
  FIRE("TRADE_SKILL_SHOW"); TICK(1)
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

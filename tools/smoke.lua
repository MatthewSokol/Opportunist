-- Drives the addon in tools/run.js's stubbed WoW (tools/wowstub.lua). One run per scenario below.
-- scenarios: basic market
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

-- Drives the addon in tools/run.js's stubbed WoW (tools/wowstub.lua). One run per scenario below.
-- scenarios: basic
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

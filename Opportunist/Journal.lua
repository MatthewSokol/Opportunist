-- Test journal: a short log in OpportunistDB.journal of events that prove release-checklist rows
-- (TESTING.md ids), each with the build version. tools/release-check.js reads it after the game exits.
-- Capped, and never stores a player name.
local _, ns = ...

local MAX = 200
local now = rawget(_G, "time") or (os and os.time)

function ns.Journal(step, ok, info)
    local db = ns.DB()
    if not db or ns.demo then return end
    db.journal = db.journal or {}
    local j = db.journal
    j[#j + 1] = { t = now and now() or 0, v = ns.Version(), step = step, ok = ok and true or false, info = info }
    while #j > MAX do table.remove(j, 1) end
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, addon, func)
    if addon == "Opportunist" then ns.Journal("no-taint", false, event .. " " .. tostring(func)) end
end)
ns.RegisterEvents(f, { "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" })
ns.OnLogin(function() ns.Journal("login", true, "loaded " .. ns.Version()) end)

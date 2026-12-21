-- Opportunist: spots players asking for something this character can do right now (a craft, a cooldown,
-- a portal, water, a lockpick), judges it against the conditions and the market, and reacts.
-- This file: saved data, chat output with log levels, slash commands and event registration.
local ADDON_NAME, ns = ...

ns.DEFAULTS = { log = "off", enabled = true } -- account-wide settings; other files add their own keys
ns.CHAR_DEFAULTS = {}                           -- per-character data; other files add their own keys
local db, cdb

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
function ns.Version() return (GetMeta and GetMeta(ADDON_NAME, "Version")) or "dev" end
-- A dev build: installed from a git checkout (install.js fills in `git describe`), not a release zip.
function ns.IsDevBuild()
    local v = ns.Version()
    return v == "dev" or v:find("@", 1, true) ~= nil or v:find("-", 1, true) ~= nil
end

---------------------------------------------------------------------------------------------------
-- Chat output. Feature output, warnings and replies to commands always show; routine progress
-- lines are "basic", detail for debugging is "verbose". The level is off until the player picks one.
---------------------------------------------------------------------------------------------------
local PREFIX = "|cffe6b422Opportunist|r: "
local LEVELS = { off = 0, basic = 1, verbose = 2 }
ns.LOG_LEVELS = { "off", "basic", "verbose" }

-- LagLens (optional): counts of work that can cost time, so a hitch can be traced to it. Keys are constant
-- words; no names or chat text ever go to LagLens. Each helper does nothing without LagLens.
function ns.LagCount(key, n) local LL = rawget(_G, "LagLens"); if LL and LL.Count then LL.Count("Opportunist", key, n) end end

function ns.Print(fmt, ...)
    local msg = select("#", ...) > 0 and fmt:format(...) or fmt
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. (ns.DemoMarked() and "|cffff4040DEMO|r " or "") .. msg)
end
function ns.Log(level, fmt, ...)
    local db = ns.DB()
    if db and (LEVELS[db.log] or 0) >= (LEVELS[level] or 9) then ns.Print(fmt, ...) end
end

-- 35000 -> "3g 50s"; nil -> "?"
-- A market estimate, to 3 significant figures (see Market.Round).
function ns.Rough(c) return ns.Money(c and ns.Market.Round(c)) end

function ns.Money(c)
    if not c then return "?" end
    c = math.floor(c + 0.5)
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local out = {}
    if g > 0 then out[#out + 1] = g .. "g" end
    if s > 0 then out[#out + 1] = s .. "s" end
    if cp > 0 or #out == 0 then out[#out + 1] = cp .. "c" end
    return table.concat(out, " ")
end

---------------------------------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------------------------------
local function Fill(t, defaults)
    for k, v in pairs(defaults) do
        if t[k] == nil then
            if type(v) == "table" then t[k] = {}; Fill(t[k], v) else t[k] = v end
        elseif type(v) == "table" and type(t[k]) == "table" then
            Fill(t[k], v)
        end
    end
end

local function InitDB()
    ns.freshInstall = rawget(_G, "OpportunistDB") == nil -- for the Welcome popup (WhatsNewPopup.lua)
    OpportunistDB = rawget(_G, "OpportunistDB") or {}
    OpportunistCharDB = rawget(_G, "OpportunistCharDB") or {}
    db, cdb = OpportunistDB, OpportunistCharDB
    Fill(db, ns.DEFAULTS)
    Fill(cdb, ns.CHAR_DEFAULTS)
    if not LEVELS[db.log] then db.log = "off" end
end
-- While the demo tour runs (Demo.lua), these hand out its in-memory copies: the saved tables are never touched.
function ns.DB() return ns.demo and ns.demo.db or db end
function ns.CharDB() return ns.demo and ns.demo.cdb or cdb end

---------------------------------------------------------------------------------------------------
-- The demo's guard and marker. Every action that reaches other players or the world (a whisper, an
-- addon message, another addon's order) asks ns.DemoBlocks first, so no button, key or macro gets past
-- it during the tour. `what` is said in chat; nil refuses quietly.
---------------------------------------------------------------------------------------------------
function ns.DemoBlocks(what)
    if not ns.demo then return false end
    if what then ns.Print("Not in the tour: %s", what) end
    return true
end
-- The DEMO marker shows on every Opportunist frame while the tour runs (not in dev screenshot mode).
function ns.DemoMarked() return ns.demo ~= nil and not ns.demo.shots end
local marks = {}
function ns.AddDemoMark(parent, point, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint(point, x or 0, y or 0)
    fs:SetText("|cffff4040DEMO|r")
    fs:SetShown(ns.DemoMarked())
    marks[#marks + 1] = fs
    return fs
end
function ns.UpdateDemoMarks() for _, fs in ipairs(marks) do fs:SetShown(ns.DemoMarked()) end end

---------------------------------------------------------------------------------------------------
-- Slash commands. Other files add theirs with ns.AddCommand(word, fn, help).
---------------------------------------------------------------------------------------------------
local commands, helpLines = {}, {}
function ns.AddCommand(word, fn, help)
    commands[word] = fn
    if help then helpLines[#helpLines + 1] = help end
end

function ns.SetLog(level)
    if not LEVELS[level] then ns.Print("Log level must be off, basic or verbose."); return end
    ns.DB().log = level
    ns.Print("Chat logging: %s.", level)
end

ns.AddCommand("help", function()
    ns.Print("commands (/opp or /opportunist):")
    for _, line in ipairs(helpLines) do DEFAULT_CHAT_FRAME:AddMessage("  " .. line) end
end)
ns.AddCommand("log", function(arg)
    if arg == "" then ns.Print("Chat logging is %s. /opp log off, basic or verbose.", ns.DB().log) else ns.SetLog(arg) end
end, "/opp log off, basic or verbose - chat logging")
ns.AddCommand("on", function() ns.DB().enabled = true; ns.Print("Watching for opportunities.") end, "/opp on, /opp off - start or stop watching")
ns.AddCommand("off", function() ns.DB().enabled = false; ns.Print("Stopped watching. /opp on to start again.") end)

local function Slash(msg)
    if not db then return end
    local word, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    word = (word or ""):lower()
    if word == "" or word == "settings" or word == "options" or word == "config" then
        if ns.OpenSettings then ns.OpenSettings() else commands.help("") end
        return
    end
    local fn = commands[word]
    if fn then fn(rest or "") else ns.Print("Unknown command: /opp help lists them.") end
end
SLASH_OPPORTUNIST1 = "/opp"
SLASH_OPPORTUNIST2 = "/opportunist"
SlashCmdList.OPPORTUNIST = Slash

---------------------------------------------------------------------------------------------------
-- Events. RegisterEvent throws on an event the client doesn't have, which would stop the file
-- loading: register through pcall, and list the missing ones at verbose.
---------------------------------------------------------------------------------------------------
function ns.RegisterEvents(frame, events)
    for _, event in ipairs(events) do
        if not pcall(frame.RegisterEvent, frame, event) then
            C_Timer.After(5, function() ns.Log("verbose", "this client has no %s event", event) end)
        end
    end
end

-- Newer clients pass some event strings as secret values that error when compared or matched.
local issecret = rawget(_G, "issecretvalue")
function ns.IsSecret(...)
    if not issecret then return false end
    for i = 1, select("#", ...) do
        if issecret((select(i, ...))) then return true end
    end
    return false
end

-- ns.OnLogin(fn): run once the saved data is ready.
local loginFns = {}
function ns.OnLogin(fn) loginFns[#loginFns + 1] = fn end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        InitDB()
    elseif event == "PLAYER_LOGIN" and db then
        for _, fn in ipairs(loginFns) do
            local ok, err = pcall(fn)
            if not ok then ns.Print("|cffff4040error at login:|r %s", tostring(err)) end
        end
        ns.Log("basic", "%s loaded. /opp help lists the commands.", ns.Version())
    end
end)
ns.RegisterEvents(f, { "ADDON_LOADED", "PLAYER_LOGIN" })

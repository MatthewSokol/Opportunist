-- Sharing market observations with other players who have Opportunist, through addon messages (never
-- visible chat). You pick who you send to and who you accept from: nobody, friends, guild, friends and
-- guild, or everyone (a shared channel). Only tips and prices travel, with a hash in place of the asker's
-- name, marked with your ruleset: a PvP market never mixes into a PvE one. What arrives is checked (Core/Wire), rate limited per sender, and kept apart from your own.
local _, ns = ...
local Wire, Market = ns.Wire, ns.Market

ns.DEFAULTS.share = { send = "friendsguild", accept = "friendsguild", lastSyncBy = {} } -- lastSyncBy[ruleset] = time
ns.SHARE_CHOICES = {
  { "off", "Nobody", "Keep your market data to yourself." },
  { "friends", "Friends", "Friends on your friends list who have Opportunist." },
  { "guild", "Guild", "Your guild members who have Opportunist." },
  { "friendsguild", "Friends and guild", "Both." },
  { "everyone", "Everyone", "Every Opportunist player on the realm, through a shared channel (also friends and guild)." },
}
local CHANNEL = "OpportunistMarket"
local INTERVAL, PER_SENDER_HOUR = 1.2, 300
local LIVE = 180 -- seconds: an observation this fresh was just seen by its sender, on the ruleset you share

local queue, outbox = {}, {}  -- observations waiting to be packed; messages waiting to be sent
local received = {}           -- [sender] = { since = time, n = count } for the per-sender limit
local ticker = false

local function Includes(choice, audience)
  if choice == "everyone" then return true end
  if choice == "friendsguild" then return audience == "friends" or audience == "guild" end
  return choice == audience
end

local function Friends()
  local out, FL = {}, rawget(_G, "C_FriendList")
  if not (FL and FL.GetNumFriends) then return out end
  for i = 1, math.min(FL.GetNumFriends() or 0, 50) do
    local info = FL.GetFriendInfoByIndex and FL.GetFriendInfoByIndex(i)
    if info and info.connected and info.name then out[ns.FirstName(info.name)] = info.name end
  end
  return out
end

local function ChannelId()
  local id = GetChannelName(CHANNEL)
  if id and id > 0 then return id end
end

local function JoinChannel()
  if ChannelId() or not rawget(_G, "JoinTemporaryChannel") then return end
  JoinTemporaryChannel(CHANNEL)
  -- Keep it out of every chat window: it only carries addon messages.
  C_Timer.After(2, function()
    local remove = rawget(_G, "ChatFrame_RemoveChannel")
    if not remove then return end
    for i = 1, (rawget(_G, "NUM_CHAT_WINDOWS") or 10) do
      local frame = rawget(_G, "ChatFrame" .. i)
      if frame then pcall(remove, frame, CHANNEL) end
    end
  end)
end

local function Send(msg, kind, target)
  if ns.DemoBlocks() then return end
  local api = rawget(_G, "C_ChatInfo")
  if not (api and api.SendAddonMessage) then return end
  ns.LagCount("share_out")
  pcall(api.SendAddonMessage, Wire.PREFIX, msg, kind, target)
end

-- One message every INTERVAL seconds, to stay well under the game's addon message throttle.
local function Pump()
  local item = table.remove(outbox, 1)
  if item then Send(item[1], item[2], item[3]) end
  if #outbox > 0 then C_Timer.After(INTERVAL, Pump) else ticker = false end
end
local function Post(msg, kind, target)
  if #outbox >= 60 then return end
  outbox[#outbox + 1] = { msg, kind, target }
  if not ticker then ticker = true; C_Timer.After(INTERVAL, Pump) end
end

-- Send `msgs` to everyone the send setting covers (or just `to`, by whisper).
local function Broadcast(msgs, to)
  local choice = ns.DB().share.send
  if choice == "off" then return end
  for _, msg in ipairs(msgs) do
    if to then Post(msg, "WHISPER", to)
    else
      if Includes(choice, "guild") and IsInGuild() then Post(msg, "GUILD") end
      if Includes(choice, "friends") then for _, name in pairs(Friends()) do Post(msg, "WHISPER", name) end end
      if choice == "everyone" then local id = ChannelId(); if id then Post(msg, "CHANNEL", id) end end
    end
  end
end

-- What to mark a message with: your ruleset, or nothing when the game doesn't say.
local function Mark()
  local scope = ns.MarketScope()
  return scope ~= "unknown" and scope or nil
end

local function Flush()
  if #queue == 0 then return end
  local list = queue
  queue = {}
  Broadcast(Wire.Pack(list, Mark()))
end

-- Called for each observation you make yourself (MarketView.lua). Sent in batches every 30 seconds.
function ns.ShareObservation(key, mode, role, copper, hash, t)
  if ns.DB().share.send == "off" then return end
  queue[#queue + 1] = { key = key, mode = mode, role = role, c = copper, h = hash, t = t }
  if #queue == 1 then C_Timer.After(30, Flush) end
end

function ns.ShareQueued() return #queue, #outbox end

-- Your own observations since `since`, newest first, at most `max`.
local function OwnSince(since, max)
  local out = {}
  for key, entry in pairs(ns.MarketStore()) do
    for _, mode in ipairs({ "tip", "price" }) do
      for _, o in ipairs(entry[mode] or {}) do
        if o.t > since and not o.s then out[#out + 1] = { key = key, mode = mode, role = o.r, c = o.c, h = o.h, t = o.t } end
      end
    end
  end
  table.sort(out, function(a, b) return a.t > b.t end)
  while #out > max do table.remove(out) end
  return out
end

-- Who sent it: "guild", "friends", "everyone", or nil when your accept setting doesn't cover them.
local function Audience(kind, sender)
  local choice = ns.DB().share.accept
  if choice == "off" then return nil end
  if kind == "GUILD" then return Includes(choice, "guild") and "guild" or nil end
  if kind == "WHISPER" then
    if Friends()[ns.FirstName(sender)] and Includes(choice, "friends") then return "friends" end
    if choice == "everyone" then return "everyone" end
    return nil
  end
  if kind == "CHANNEL" then return choice == "everyone" and "everyone" or nil end
end

function ns.OnAddonMessage(prefix, msg, kind, sender)
  if prefix ~= Wire.PREFIX or ns.demo or ns.IsSecret(msg, kind, sender) then return end -- paused during the tour
  if ns.FirstName(sender) == ns.FirstName(UnitName("player")) then return end
  local audience = Audience(kind, sender)
  if not audience then return end
  ns.LagCount("share_in")
  local now = time()
  local what, data, scope = Wire.Unpack(msg, now, 50)
  if what == "req" then
    -- Answer only an audience you send to. On the shared channel, only some answer, with less, so a
    -- newcomer isn't flooded.
    if Includes(ns.DB().share.send, audience) and (audience ~= "everyone" or math.random() < 0.3) then
      local own = OwnSince(math.max(data, now - 30 * 86400), audience == "everyone" and 20 or 60)
      if #own > 0 then C_Timer.After(2 + math.random() * 6, function() Broadcast(Wire.Pack(own, Mark()), sender) end) end
    end
  elseif what == "obs" then
    if scope and scope ~= ns.MarketScope() then return end
    local r = received[sender]
    if not r or now - r.since > 3600 then r = { since = now, n = 0 }; received[sender] = r end
    local added = 0
    for _, o in ipairs(data) do
      if r.n >= PER_SENDER_HOUR then break end
      r.n = r.n + 1
      -- A build before 1.1.0 names no ruleset, and its older data mixes them: take only what it just saw.
      if (scope or now - o.t <= LIVE) and Market.Observe(ns.MarketStore(), o.key, o.mode, o.role, o.c, o.h, now, true, o.t) then added = added + 1 end
    end
    if added > 0 then ns.Log("verbose", "market: %d shared observations from %s", added, sender) end
    ns.DB().share.lastSyncBy[ns.MarketScope()] = now
  end
end

-- After login, ask what's been seen since you were last here.
local function StartSharing()
  local s = ns.DB().share
  local api = rawget(_G, "C_ChatInfo")
  if api and api.RegisterAddonMessagePrefix then api.RegisterAddonMessagePrefix(Wire.PREFIX) end
  if s.send == "everyone" or s.accept == "everyone" then JoinChannel() end
  if s.accept == "off" then return end
  C_Timer.After(20, function()
    local req = Wire.Request(math.max(s.lastSyncBy[ns.MarketScope()] or 0, time() - 30 * 86400))
    if Includes(s.accept, "guild") and IsInGuild() then Post(req, "GUILD") end
    if Includes(s.accept, "friends") then for _, name in pairs(Friends()) do Post(req, "WHISPER", name) end end
    if s.accept == "everyone" then C_Timer.After(5, function() local id = ChannelId(); if id then Post(req, "CHANNEL", id) end end) end
  end)
end
ns.OnLogin(StartSharing)
function ns.ShareSettingsChanged() StartSharing() end

ns.AddCommand("share", function(arg)
  local s = ns.DB().share
  local send, accept = (arg or ""):lower():match("^(%S+)%s*(%S*)$")
  local valid = {}
  for _, c in ipairs(ns.SHARE_CHOICES) do valid[c[1]] = c[2] end
  if send and valid[send] then
    s.send = send
    s.accept = valid[accept] and accept or s.accept
    StartSharing()
  elseif send then
    ns.Print("Choices: off, friends, guild, friendsguild or everyone. /opp share <send to> [accept from]"); return
  end
  local shared = 0
  for _, entry in pairs(ns.MarketStore()) do
    for _, mode in ipairs({ "tip", "price" }) do for _, o in ipairs(entry[mode] or {}) do if o.s then shared = shared + 1 end end end
  end
  ns.Print("Market sharing: send to %s, accept from %s. %d observations in the %s market came from other players.", valid[s.send], valid[s.accept], shared, ns.MarketScope())
end, "/opp share [send to] [accept from] - share market data: off, friends, guild, friendsguild or everyone")

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, _, prefix, msg, kind, sender)
  local ok, err = pcall(ns.OnAddonMessage, prefix, msg, kind, sender)
  if not ok then ns.Log("verbose", "shared market message: %s", tostring(err)) end
end)
ns.RegisterEvents(f, { "CHAT_MSG_ADDON" })

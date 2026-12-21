-- The pipeline: a chat message -> parse -> market observation -> match against what you can do ->
-- conditions and rules -> reaction (auto-send, card, chat line or nothing).
local _, ns = ...
local Parse, Match, Rules = ns.Parse, ns.Match, ns.Rules

ns.DEFAULTS.channels = { trade = true, zone = true, say = true, yell = true, whisper = true, guild = false, world = false }

local recent = {}    -- [sender .. key] = GetTime(): the same ask is handled once per 5 minutes
local decisions = {} -- the last few decisions, for /opp why

local function Remember(entry)
  table.insert(decisions, 1, entry)
  while #decisions > 8 do table.remove(decisions) end
end

local function ChannelKind(event, channel)
  if event == "CHAT_MSG_SAY" then return "say" end
  if event == "CHAT_MSG_YELL" then return "yell" end
  if event == "CHAT_MSG_WHISPER" then return "whisper" end
  if event == "CHAT_MSG_GUILD" then return "guild" end
  local c = (channel or ""):lower()
  if c:find("trade") then return "trade" end
  if c:find("general") or c:find("localdefense") then return "zone" end
  return "world"
end

local function Summary(opp)
  local d, p = opp.decision, opp.p
  local offer = p.noTip and "no tip" or (p.amount and ("offers " .. ns.Money(p.amount) .. (p.mode == "price" and " with your mats" or ""))) or "no amount said"
  local parts = { offer, Rules.Describe(d, opp.stats, ns.Rough), d.tier }
  if d.underMin then parts[#parts + 1] = "under your minimum " .. ns.Money(d.minTip) end
  if d.autoWhy then parts[#parts + 1] = "not sent: " .. d.autoWhy end
  return table.concat(parts, " - ")
end

local function React(opp)
  local d = opp.decision
  if d.action == "ignore" then ns.Log("verbose", "ignored %s from %s: %s", opp.match.label, opp.sender, opp.summary); return end
  if d.action == "auto" then
    local ok, why = ns.TryAutoSend(opp)
    if not ok then d.autoWhy = why; opp.summary = Summary(opp) end
    ns.ShowCard(opp)
  elseif d.action == "popup" then
    ns.ShowCard(opp)
  end
  -- The highlight in chat (feature output: always shown, for every reaction but ignore).
  ns.Print("|cff40ff40%s|r wants |cffffd100%s|r: %s", opp.sender, opp.match.label, opp.summary)
  ns.Journal("opportunity", true, opp.match.key .. " " .. d.action .. " " .. d.band)
end

-- Handle one message. Returns the opportunity it reacted to, if any (for tests and /opp test).
ns.Summary, ns.React = Summary, React -- the tour stages its cards through these

function ns.HandleMessage(event, msg, sender, channel, guid, test)
  local db = ns.DB()
  if not (db and db.enabled) or type(msg) ~= "string" or type(sender) ~= "string" then return end
  if ns.FirstName(sender) == ns.FirstName(UnitName("player")) and not test then return end
  if not test then ns.LagCount("chat") end -- only lines Opportunist reads: not while off or in the tour
  ns.NoteWhere(event, channel, sender, guid) -- before matching: anyone's chat says where they are
  local kind = ChannelKind(event, channel)
  local p = Parse.Message(msg)
  -- Water with no level said: the asker wants the best they can drink, so their level when the game shows it.
  if not p.waterLevel and p.role ~= "ad" and (Parse.Has(p.text, "water") or Parse.Has(p.text, "wata")) then
    p.askerLevel = ns.PlayerLevel(sender, guid)
  end
  local matches = Match.Find(p, ns.Known())
  if #matches == 0 then return end
  ns.LagCount("match")
  if kind == "whisper" and not p.role then p.role = "ask" end
  -- Judge the offer against the market as it was, then add the offer to it.
  local opp = ns.Judge(event, p, matches, msg, sender, channel, guid, kind, test)
  ns.Observe(p, matches, sender)
  return opp
end

function ns.Judge(event, p, matches, msg, sender, channel, guid, kind, test)
  local db = ns.DB()
  if p.role ~= "ask" or not db.channels[kind] then return end
  local muted = db.muted[ns.FirstName(sender)]
  if muted and muted > time() then return end
  for _, m in ipairs(matches) do
    if m.mine and Match.Service(p, m) ~= "item" then -- an item changing hands is not a service
      local seenKey = ns.FirstName(sender) .. m.key
      if not test and recent[seenKey] and GetTime() - recent[seenKey] < 300 then return end
      local ready, why = ns.Ready(m)
      -- An offer is judged against the market for the same mats: a fee on their mats, or a full price on yours.
      local o = { match = m, offer = p.amount, fullPrice = p.mode == "price", noTip = p.noTip, stats = ns.MarketStats(m.key, p.mode),
        tier = ns.Tier(event, channel, guid, sender), solo = ns.Solo(), ready = ready, readyWhy = why, inCity = ns.InCity(), busy = ns.Busy() }
      local d = Rules.Decide(o, db)
      local entry = { label = m.label, action = d.action, why = d.why or d.autoWhy, band = d.band }
      Remember(entry)
      if d.action then
        recent[seenKey] = GetTime()
        local opp = { sender = sender, match = m, p = p, decision = d, stats = o.stats, text = msg, test = test }
        opp.summary = Summary(opp)
        React(opp)
        if opp.sentHow == "auto" then entry.action = "sent by itself" elseif d.autoWhy then entry.why = d.autoWhy end
        return opp
      end
      ns.Log("verbose", "skipped %s from %s: %s", m.label, sender, d.why)
    end
  end
  if test and not matches[1].mine then Remember({ label = matches[1].label, why = matches[1].whyNot or "this character can't do it" }) end
end

ns.AddCommand("why", function()
  if #decisions == 0 then ns.Print("No requests for things you can do seen yet."); return end
  ns.Print("last requests for things you can do:")
  for _, e in ipairs(decisions) do
    DEFAULT_CHAT_FRAME:AddMessage(("  %s: %s"):format(e.label, e.action and (e.action .. (e.band and (", " .. e.band .. " market") or "") .. (e.why and (" (" .. e.why .. ")") or "")) or ("skipped, " .. tostring(e.why))))
  end
end, "/opp why - what happened to the last few requests, and why")

ns.AddCommand("test", function(msg)
  if msg == "" then msg = "LF arcanite transmute, 5g tip" end
  local opp = ns.HandleMessage("CHAT_MSG_SAY", msg, "Testplayer", nil, nil, true)
  if not opp then ns.Print("No card for \"%s\". /opp why says why.", msg) end
end, "/opp test [message] - run a message through Opportunist as if someone nearby said it (nothing is sent)")

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, msg, sender, _, channelName, _, _, _, _, baseName, _, _, guid)
  if ns.demo then return end -- paused during the tour
  if ns.IsSecret(msg, sender, channelName, baseName, guid) then return end
  local ok, err = pcall(ns.HandleMessage, event, msg, sender, baseName or channelName, guid)
  if not ok then ns.Log("basic", "|cffff4040error reading chat:|r %s", tostring(err)) end
end)
ns.RegisterEvents(f, { "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_GUILD" })

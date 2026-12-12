-- Answering a customer: the whisper text, the whisper itself, and the guards on sending one by itself.
-- A whisper isn't a protected action, but one sent with no click from you must still be you at the
-- keyboard: auto-send is off by default, and even when on it needs you present (not AFK, input within
-- the last couple of minutes), sends at most once per customer and a few times per ten minutes.
local _, ns = ...

ns.DEFAULTS.templates = {
  offer = "Hi! I can do {item} for you right now, I'm in {zone}. Want to meet up?",
  counter = "Hi! I can do {item} right now. The going rate is about {market}, would that work for you?",
  water = "Hi! I can make you {stacks} of water right now, I'm in {zone}. Want me to trade you?",
  ports = "Hi! I can port you to {dest} right now, I'm in {zone}. Want an invite?",
  lockpick = "Hi! I can open that box for you right now, I'm in {zone}. Want to trade it to me?",
}
ns.DEFAULT_TEMPLATES = ns.DEFAULTS.templates
ns.TEMPLATE_NAMES = { "offer", "counter", "water", "ports", "lockpick" }

local contacted = {}  -- [first name] = GetTime() of our last whisper to them (this session)
local sentTimes = {}  -- GetTime() of each automatic whisper
local lastInput = 0   -- GetTime() of the last sign you're at the keyboard

function ns.Fill(template, opp)
  local stats, m = opp.stats, opp.match
  local stacks = opp.p and opp.p.stacks
  local values = {
    item = m.label or "that", zone = select(2, ns.InCity()) or "town",
    market = stats and stats.n >= ns.Market.MIN_N and ns.Rough(stats.price) or "the usual",
    tip = opp.p and opp.p.amount and ns.Money(opp.p.amount) or "a tip",
    stacks = stacks and (stacks == 1 and "a stack" or (stacks .. " stacks")) or "a stack",
    dest = (m.label or ""):gsub("^Portal to ", ""),
  }
  return (template:gsub("{(%a+)}", function(k) return values[k] or ("{" .. k .. "}") end))
end

function ns.MessageFor(opp, counter)
  local t = ns.DB().templates
  if counter then return ns.Fill(t.counter, opp) end
  local svc = opp.match.service
  local key = (svc == "water" or svc == "ports" or svc == "lockpick") and svc or "offer"
  return ns.Fill(t[key] or t.offer, opp)
end

-- Whisper the customer. `how` is "click", "key", "slash" or "auto" (for the journal and the card).
function ns.Whisper(opp, counter, how)
  if opp.sent then return false end
  local text = ns.MessageFor(opp, counter)
  if ns.DemoBlocks(("nothing is whispered. In real play this sends: \"%s\""):format(text)) then return false end
  if opp.test then
    ns.Print("(test, not sent) to %s: %s", opp.sender, text)
  else
    SendChatMessage(text, "WHISPER", nil, opp.sender)
  end
  opp.sent, opp.sentHow = GetTime(), how
  contacted[ns.FirstName(opp.sender)] = GetTime()
  ns.NoteCustomer(opp.sender)
  ns.Journal(how == "auto" and "auto-sent" or "sent", true, (opp.match.key or "?") .. (counter and " counter" or ""))
  if ns.OnSent then ns.OnSent(opp) end
  return true
end

function ns.PresentFor() return GetTime() - lastInput end

-- Send by itself if every guard passes: true, or false and the reason it didn't.
function ns.TryAutoSend(opp)
  local a = ns.DB().auto
  if not a.enabled then return false, "auto-send is off" end
  if ns.DemoBlocks() then return false, "the tour never sends" end
  if UnitIsAFK("player") then return false, "you're AFK" end
  if ns.PresentFor() > (a.presence or 120) then return false, "no input from you for a while" end
  local last = contacted[ns.FirstName(opp.sender)]
  if last and GetTime() - last < (a.perCustomer or 3600) then return false, "already messaged them" end
  local recent = 0
  for i = #sentTimes, 1, -1 do
    if GetTime() - sentTimes[i] > 600 then table.remove(sentTimes, i) else recent = recent + 1 end
  end
  if recent >= (a.perTenMin or 3) then return false, recent .. " sent in the last 10 minutes" end
  if not ns.Whisper(opp, false, "auto") then return false, "already sent" end
  sentTimes[#sentTimes + 1] = GetTime()
  return true
end

-- Signs you're at the keyboard: the mouse moving, moving, targeting, casting, chatting.
local function Input() lastInput = GetTime() end
ns.NoteInput = Input
local cx, cy, acc = 0, 0, 0
local f = CreateFrame("Frame")
f:SetScript("OnUpdate", function(_, elapsed)
  acc = acc + elapsed
  if acc < 0.5 then return end
  acc = 0
  local x, y = GetCursorPosition()
  if x ~= cx or y ~= cy then cx, cy = x, y; Input() end
end)
f:SetScript("OnEvent", function(_, event, unit)
  if event == "UNIT_SPELLCAST_SENT" and unit ~= "player" then return end
  Input()
end)
ns.RegisterEvents(f, { "PLAYER_STARTED_MOVING", "PLAYER_TARGET_CHANGED", "UNIT_SPELLCAST_SENT", "CHAT_MSG_WHISPER_INFORM" })

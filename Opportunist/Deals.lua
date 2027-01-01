-- After you've offered: when the customer says yes (a whisper back, or opening a trade with you), tell you
-- the next step. For water, add their stacks to Waterboy Reimagined's goal for a while (when it's installed
-- and offers WaterboyReimaginedAPI), and if your bags are short, ask you to start conjuring.
-- Never casts, invites or trades for you: those stay your own presses.
local _, ns = ...

ns.DEFAULTS.waterboy = true -- use Waterboy Reimagined when it's installed

local WATER = { 8079, 8078, 8077, 3772, 2136, 2288, 5350 } -- Conjured water, highest rank first
local YES = { "yes", "yeah", "yep", "ya", "yea", "sure", "ok", "okay", "k", "pls", "please", "plz", "ty", "thanks", "thx",
  "omw", "coming", "inv", "invite", "deal", "great", "perfect", "sounds good", "y" }
local NO = { "no", "nah", "nope", "nvm", "not", "dont", "don't", "got one", "found one", "already", "never mind" }
local deals = {} -- [first name] = { opp, at, agreed }

local function Notice(text)
  ns.Print("%s", text)
  local raid, info, add = rawget(_G, "RaidWarningFrame"), rawget(_G, "ChatTypeInfo"), rawget(_G, "RaidNotice_AddMessage")
  if raid and add and info and info.RAID_WARNING then
    add(raid, "Opportunist" .. (ns.DemoMarked() and " (DEMO)" or "") .. ": " .. text, info.RAID_WARNING)
  end
end
ns.Notice = Notice

-- Stacks of the best conjured water in your bags.
function ns.WaterStacks()
  if ns.demo then return 0 end -- the tour never looks in your bags
  for _, id in ipairs(WATER) do
    local n = GetItemCount(id)
    if n > 0 then return math.floor(n / 20), id end
  end
  return 0
end

local function Agreed(deal)
  if deal.agreed then return end
  deal.agreed = GetTime()
  local opp, who = deal.opp, deal.opp.sender
  local svc = opp.match.service
  ns.Journal("deal-agreed", true, opp.match.key)
  if ns.DismissCard then ns.DismissCard(opp) end -- its card is done, and would hide the notice
  if svc == "water" then
    local want = (opp.p and opp.p.stacks) or 1
    local have = ns.WaterStacks()
    local api = ns.DB().waterboy and rawget(_G, "WaterboyReimaginedAPI")
    local added = false
    if api and type(api.AddTemporaryOrder) == "function" and not ns.DemoBlocks() then
      added = pcall(api.AddTemporaryOrder, who, want, 0, "Opportunist") and true or false
    end
    if have < want then
      Notice(("%s said yes to %d stacks of water; you have %d. Start conjuring%s."):format(who, want, have,
        added and ": Waterboy's macro makes the rest" or " (press your conjure key)"))
    else
      Notice(("%s said yes to %d stacks of water, and you have them. Open a trade with them."):format(who, want))
    end
  elseif svc == "ports" then
    Notice(("%s said yes: invite them, then cast %s."):format(who, opp.match.label))
  elseif svc == "lockpick" then
    Notice(("%s said yes: open a trade, have them put the box in the bottom slot, and use Pick Lock on it."):format(who))
  else
    Notice(("%s said yes to %s: meet up and open a trade."):format(who, opp.match.label))
  end
end

ns.DealAgreed = Agreed -- the tour shows the notice with it
function ns.OnSent(opp) deals[ns.FirstName(opp.sender)] = { opp = opp, at = GetTime() } end

local function DealWith(name)
  local d = deals[ns.FirstName(name)]
  if d and GetTime() - d.at < 900 then return d end
end

function ns.IsYes(msg)
  local text = " " .. (msg or ""):lower():gsub("[%p]", " ") .. " "
  for _, w in ipairs(NO) do if ns.Parse.Has(text, w) then return false end end
  for _, w in ipairs(YES) do if ns.Parse.Has(text, w) then return true end end
  return false
end

local f = CreateFrame("Frame")
f:SetScript("OnEvent", function(_, event, msg, sender)
  if ns.demo or ns.IsSecret(msg, sender) then return end -- paused during the tour
  if event == "CHAT_MSG_WHISPER" then
    local d = DealWith(sender)
    if d then ns.NoteCustomer(sender); if ns.IsYes(msg) then Agreed(d) end end
  elseif event == "TRADE_SHOW" then
    local d = DealWith(UnitName("NPC"))
    if d then Agreed(d) end
  end
end)
ns.RegisterEvents(f, { "CHAT_MSG_WHISPER", "TRADE_SHOW" })

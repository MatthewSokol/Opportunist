-- Opportunity cards: a small stack of popups (newest on top) with who wants what, their offer against the
-- market, and buttons: Send, Counter (below market), Edit (opens the whisper in the chat box), Mute and X.
-- Other ways to the same actions: the key bindings (Send newest, Dismiss newest) and /opp send, counter, dismiss.
local _, ns = ...

ns.DEFAULTS.cardSecs = 90 -- a card disappears after this long
ns.DEFAULTS.sound = true
ns.DEFAULTS.cardPos = {}
ns.DEFAULTS.muted = {} -- [first name] = time() the mute ends

local MAX, W, H = 3, 360, 84
local cards, anchor = {}, nil
local shown = {} -- opportunities on screen, newest first

local function Anchor()
  if anchor then return anchor end
  anchor = CreateFrame("Frame", "OpportunistAnchor", UIParent)
  anchor:SetSize(W, 20)
  local pos = ns.DB().cardPos
  anchor:SetPoint(pos.point or "TOP", UIParent, pos.rel or "TOP", pos.x or 0, pos.y or -140)
  anchor:SetMovable(true)
  anchor:SetClampedToScreen(true)
  return anchor
end

local function SavePos()
  local point, _, rel, x, y = anchor:GetPoint()
  local pos = ns.DB().cardPos
  pos.point, pos.rel, pos.x, pos.y = point, rel, x, y
end

local function Button(card, label, width, onClick, tip)
  local b = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
  b:SetSize(width, 20)
  b:SetText(label)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(label); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local Refresh

local function Remove(opp)
  for i, o in ipairs(shown) do if o == opp then table.remove(shown, i) end end
  Refresh()
end
ns.DismissCard = Remove

local function MakeCard(i)
  local c = CreateFrame("Frame", "OpportunistCard" .. i, Anchor(), "BackdropTemplate")
  c:SetSize(W, H)
  c:SetPoint("TOP", Anchor(), "TOP", 0, -(i - 1) * (H + 4))
  if c.SetBackdrop then
    c:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    c:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
  end
  c:EnableMouse(true)
  c:RegisterForDrag("LeftButton")
  c:SetScript("OnDragStart", function() Anchor():StartMoving() end)
  c:SetScript("OnDragStop", function() Anchor():StopMovingOrSizing(); SavePos() end)
  c.title = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  c.title:SetPoint("TOPLEFT", 10, -8); c.title:SetPoint("RIGHT", -28, 0); c.title:SetJustifyH("LEFT")
  c.info = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  c.info:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3); c.info:SetPoint("RIGHT", -10, 0); c.info:SetJustifyH("LEFT")
  c.quote = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  c.quote:SetPoint("TOPLEFT", c.info, "BOTTOMLEFT", 0, -2); c.quote:SetPoint("RIGHT", -10, 0); c.quote:SetJustifyH("LEFT")
  c.quote:SetWordWrap(false)
  c.close = CreateFrame("Button", nil, c, "UIPanelCloseButton")
  c.close:SetPoint("TOPRIGHT", 2, 2)
  c.close:SetScript("OnClick", function() Remove(c.opp) end)
  c.send = Button(c, "Send", 70, function() ns.Whisper(c.opp, false, "click"); Refresh() end, "Whisper them your offer.")
  c.send:SetPoint("BOTTOMLEFT", 8, 7)
  c.counter = Button(c, "Counter", 74, function() ns.Whisper(c.opp, true, "click"); Refresh() end,
    "Whisper them that you can do it, and what the going rate is.")
  c.counter:SetPoint("LEFT", c.send, "RIGHT", 4, 0)
  c.edit = Button(c, "Edit", 56, function()
    local text = ns.MessageFor(c.opp, c.opp.decision.band == "below")
    if ns.DemoBlocks(("nothing is whispered. Edit opens this in your chat box: \"%s\""):format(text)) then return end
    ChatFrame_OpenChat("/w " .. c.opp.sender .. " " .. text)
  end, "Open the whisper in the chat box to change it before sending.")
  c.edit:SetPoint("LEFT", c.counter, "RIGHT", 4, 0)
  c.mute = Button(c, "Mute", 56, function()
    ns.DB().muted[ns.FirstName(c.opp.sender)] = time() + 86400
    ns.Print("Muted %s for a day.", c.opp.sender)
    Remove(c.opp)
  end, "Ignore this player's requests for a day.")
  c.mute:SetPoint("BOTTOMRIGHT", -8, 7)
  c.status = c:CreateFontString(nil, "OVERLAY", "GameFontGreenSmall")
  c.status:SetPoint("BOTTOMLEFT", 10, 11)
  ns.AddDemoMark(c, "TOPRIGHT", -26, -9)
  return c
end

function Refresh()
  for i = 1, MAX do
    local opp = shown[i]
    local c = cards[i] or (opp and MakeCard(i))
    cards[i] = c
    if c then
      c.opp = opp
      if opp then
        local d = opp.decision
        c.title:SetText(("%s wants %s"):format(opp.sender, opp.match.label))
        c.info:SetText(opp.summary)
        c.quote:SetText("\"" .. (opp.text or "") .. "\"")
        local sent = opp.sent ~= nil
        c.send:SetShown(not sent)
        c.counter:SetShown(not sent and d.band == "below")
        c.edit:SetShown(not sent)
        c.edit:ClearAllPoints()
        c.edit:SetPoint("LEFT", d.band == "below" and c.counter or c.send, "RIGHT", 4, 0)
        c.mute:SetShown(not sent)
        c.status:SetShown(sent)
        c.status:SetText(sent and (opp.sentHow == "auto" and "Sent automatically." or "Sent.") or "")
        c:Show()
      else
        c:Hide()
      end
    end
  end
end
ns.RefreshCards = Refresh

function ns.ShowCard(opp)
  opp.shownAt = GetTime()
  table.insert(shown, 1, opp)
  while #shown > MAX do table.remove(shown) end
  Refresh()
  if ns.DB().sound then PlaySound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081) end
end

-- Take every card off screen (the tour, starting and ending).
function ns.ClearCards() for i = #shown, 1, -1 do shown[i] = nil end; Refresh() end

function ns.Newest() for _, o in ipairs(shown) do if not o.sent then return o end end end
function ns.CardsShown() return shown end

-- Key bindings (Bindings.xml) and slash commands.
BINDING_HEADER_OPPORTUNIST = "Opportunist"
BINDING_NAME_OPPORTUNIST_SEND = "Send to the newest opportunity"
BINDING_NAME_OPPORTUNIST_DISMISS = "Dismiss the newest opportunity"
function Opportunist_SendNewest(how)
  local o = ns.Newest()
  if o then ns.Whisper(o, false, how or "key"); Refresh() else ns.Print("No opportunity waiting.") end
end
function Opportunist_DismissNewest() if shown[1] then Remove(shown[1]) end end

ns.AddCommand("send", function() Opportunist_SendNewest("slash") end, "/opp send, /opp counter, /opp dismiss - answer the newest card (also key bindings)")
ns.AddCommand("counter", function()
  local o = ns.Newest()
  if o then ns.Whisper(o, true, "slash"); Refresh() else ns.Print("No opportunity waiting.") end
end)
ns.AddCommand("dismiss", function() Opportunist_DismissNewest() end)

-- Old cards go.
local timer = CreateFrame("Frame")
local acc = 0
timer:SetScript("OnUpdate", function(_, elapsed)
  acc = acc + elapsed
  if acc < 1 or #shown == 0 then return end
  acc = 0
  local limit = ns.DB().cardSecs or 90
  for i = #shown, 1, -1 do
    if GetTime() - shown[i].shownAt > (shown[i].sent and 15 or limit) then table.remove(shown, i) end
  end
  Refresh()
end)

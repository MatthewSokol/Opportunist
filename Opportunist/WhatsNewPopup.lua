-- The Welcome popup (first login after a fresh install) and the What's new popup (first login after an
-- upgrade with highlights, Core/WhatsNew.lua), each with Take the tour and Close. Shown once: closing it
-- saves lastSeenVersion. /opp whatsnew shows the highlights again.
local _, ns = ...
local W = ns.WhatsNewLogic

local frame, remember
local function Frame()
  if frame then return frame end
  frame = CreateFrame("Frame", "OpportunistWhatsNew", UIParent, "BackdropTemplate")
  frame:SetSize(380, 200)
  frame:SetPoint("CENTER", 0, 120)
  frame:SetFrameStrata("DIALOG")
  if frame.SetBackdrop then -- the cards' look
    frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    frame:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
  end
  frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving); frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  tinsert(UISpecialFrames, "OpportunistWhatsNew")
  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetSize(32, 32); icon:SetPoint("TOPLEFT", 12, -12)
  icon:SetTexture("Interface\\AddOns\\Opportunist\\Icon")
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  frame.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
  frame.version = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  frame.version:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -2)
  frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.text:SetPoint("TOPLEFT", 14, -56); frame.text:SetPoint("RIGHT", -14, 0)
  frame.text:SetJustifyH("LEFT"); frame.text:SetJustifyV("TOP")
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  frame.tour = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.tour:SetSize(120, 22); frame.tour:SetPoint("BOTTOMLEFT", 12, 12); frame.tour:SetText("Take the tour")
  frame.tour:SetScript("OnClick", function() frame:Hide(); ns.StartDemo() end)
  frame.close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.close:SetSize(90, 22); frame.close:SetPoint("BOTTOMRIGHT", -12, 12); frame.close:SetText("Close")
  frame.close:SetScript("OnClick", function() frame:Hide() end)
  -- Seen: remember this version in the saved data (never the tour's copy).
  frame:SetScript("OnHide", function()
    local db = rawget(_G, "OpportunistDB")
    if db and remember and W.Compare(remember, db.lastSeenVersion) > 0 then db.lastSeenVersion = remember end
  end)
  return frame
end

local function Show(kind, versions)
  local f = Frame()
  local running = W.Plain(ns.Version())
  if kind == "welcome" then
    f.title:SetText("Welcome to Opportunist")
    f.text:SetText("Spots players in chat asking for a craft, a cooldown, a portal or water you can do right now, rates "
      .. "their tip against the market, and lets you answer in one click.\n\nType /opp for settings, or take the two-minute tour.")
  else
    f.title:SetText("What's new in Opportunist")
    local lines, more = W.Lines(versions)
    local out, last = {}, nil
    for _, l in ipairs(lines) do
      if #versions > 1 and l.v ~= last then out[#out + 1] = "|cffffd100" .. l.v .. "|r"; last = l.v end
      out[#out + 1] = "- " .. l.text
    end
    if more then out[#out + 1] = "...and more: see the changelog." end
    f.text:SetText(table.concat(out, "\n"))
  end
  f.version:SetText("Version " .. (running or ns.Version()))
  f:SetHeight(110 + (f.text.GetStringHeight and f.text:GetStringHeight() or 60))
  f:Show()
end
ns.ShowWhatsNew = Show

-- After login settles, out of combat, once.
local pending
local function Check()
  local db = rawget(_G, "OpportunistDB")
  if not db then return end
  local kind, versions, keep = W.Pick(ns.WhatsNew, db.lastSeenVersion, ns.Version(), ns.freshInstall)
  remember = keep
  if not kind then db.lastSeenVersion = keep; return end
  if InCombatLockdown() then pending = { kind, versions }; return end
  Show(kind, versions)
end
ns.CheckWhatsNew = Check

local f = CreateFrame("Frame")
local done = false
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    if done then return end
    done = true
    C_Timer.After(4, Check)
  elseif event == "PLAYER_REGEN_ENABLED" and pending then
    local p = pending; pending = nil
    Show(p[1], p[2])
  end
end)
ns.RegisterEvents(f, { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" })

ns.AddCommand("whatsnew", function()
  remember = remember or W.Plain(ns.Version())
  Show("whatsnew", ns.WhatsNew)
end, "/opp whatsnew - the newest highlights, and a button for the tour")

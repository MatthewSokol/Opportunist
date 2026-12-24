-- The market window (/opp market): every service seen in chat on the left; on the right the chosen one's
-- icon and link, its price with the buyer's mats or the seller's, what buyers bid (WTB) and sellers ask (WTS),
-- and a graph over 24 hours, 7 days, 30 days or a year.
local _, ns = ...
local Market, Catalog = ns.Market, ns.Catalog

-- tick: how the x axis labels its times (a date() format)
local PERIODS = { { key = "24h", secs = 86400, slices = 24, tick = "%H:%M" },
  { key = "7d", secs = 7 * 86400, slices = 14, tick = "%a %d" },
  { key = "30d", secs = 30 * 86400, slices = 30, tick = "%b %d" },
  { key = "1y", secs = 365 * 86400, slices = 52, tick = "%b '%y" } }
local TICKS = { 0, 0.25, 0.5, 0.75, 1 } -- where the x axis has a label, as a share of the period
local MATS = {
  tip = { "Buyer", "The buyer hands over the materials and pays a fee for the work.", "with the buyer's mats" },
  price = { "Seller", "The crafter supplies the materials: a full price.", "with the seller's mats" },
}
local SERVICE_MODES = { tip = { "Tip", "What people tip for it.", "as a tip" }, price = { "Price", "What people charge or pay outright.", "at a set price" } }
local KIND_TEXT = { cd = "Profession cooldown", craft = "Profession recipe", item = "Crafted item", port = "Mage portal", svc = "Class skill", prof = "Any work in this profession" }
local ROWS, GRAPH_W, GRAPH_H = 14, 430, 150
local GOLD, GREEN, RED = { 1, 0.82, 0 }, { 0.3, 0.9, 0.3 }, { 1, 0.35, 0.35 }

local state = { period = 2, mode = nil, key = nil, filter = "", sort = "seen", offset = 0 }
ns.DEFAULTS.marketMine = false -- the market window's "Only what I can do"
local win, rows, list, ui = nil, {}, {}, {}
local rowKey = {} -- [row] = the key it shows, or nil on a header

local function Now() return time() end
local function Api(name) return rawget(_G, name) end

-- What a key really is, by its game name: the recipe (a spell, with what it makes), the class spell, the
-- profession, or the item. { name, spell, item, recipe = true when spell is a profession recipe }.
local function SpellName(id)
  local CS = Api("C_Spell")
  local name = CS and CS.GetSpellName and CS.GetSpellName(id)
  if not name and Api("GetSpellInfo") then name = GetSpellInfo(id) end
  return name
end
local function ItemName(id)
  local name = Api("GetItemInfo") and GetItemInfo(id)
  if not name then
    local CI = Api("C_Item")
    if CI and CI.RequestLoadItemDataByID then CI.RequestLoadItemDataByID(id) end
  end
  return name
end

local function Thing(key)
  local kind, id = key:match("^(%a+):(.+)$")
  local recipes = ns.CharDB().recipes
  if kind == "cd" then
    local c = Catalog.Cooldown(id) or {}
    for rid, r in pairs(recipes) do
      if r.cd == id then return { name = r.name, spell = rid, item = r.output or c.output, recipe = true } end
    end
    return { name = c.recipe or id, item = c.output, recipe = true }
  end
  if kind == "craft" then
    local r = recipes[tonumber(id)]
    return { name = r and r.name or SpellName(tonumber(id)) or ("Recipe " .. id), spell = tonumber(id), item = r and r.output, recipe = true }
  end
  if kind == "item" then return { name = ItemName(tonumber(id)) or ("Item " .. id), item = tonumber(id) } end
  if kind == "port" then
    for _, p in ipairs(Catalog.PORTALS) do
      if p.key == id then return { name = SpellName(p.spell) or ("Portal: " .. p.label), spell = p.spell } end
    end
  end
  if kind == "svc" then
    local s = Catalog.SERVICES[id] or {}
    return { name = (s.spell and SpellName(s.spell)) or s.name or id, spell = s.spell }
  end
  if kind == "prof" then
    for _, p in ipairs(Catalog.PROFESSIONS) do
      if p.key == id then return { name = (SpellName(p.spell) or p.name) .. " (general)", spell = p.spell, general = p.name } end
    end
  end
  return { name = key }
end

-- The item's icon when it makes one, else the spell's.
local function Icon(t)
  local CI, CS = Api("C_Item"), Api("C_Spell")
  local icon
  if t.item then
    icon = CI and CI.GetItemIconByID and CI.GetItemIconByID(t.item)
    if not icon and Api("GetItemIcon") then icon = GetItemIcon(t.item) end
  end
  if not icon and t.spell then
    icon = CS and CS.GetSpellTexture and CS.GetSpellTexture(t.spell)
    if not icon and Api("GetSpellTexture") then icon = GetSpellTexture(t.spell) end
  end
  return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function ItemLink(id)
  local _, link = Api("GetItemInfo") and GetItemInfo(id)
  return link
end
local function SpellLink(id)
  local CS = Api("C_Spell")
  if CS and CS.GetSpellLink then return CS.GetSpellLink(id) end
  if Api("GetSpellLink") then return GetSpellLink(id) end
end

-- The link for chat: the recipe or spell, else the item.
local function Link(t)
  return (t.spell and SpellLink(t.spell)) or (t.item and ItemLink(t.item))
end

local function IsService(key) return key:find("^port:") or key:find("^svc:") end
local function ModeLabel(key, mode) return (IsService(key) and SERVICE_MODES or MATS)[mode] end

local function Change(change)
  if not change then return "" end
  local pct = math.floor(change * 100 + (change >= 0 and 0.5 or -0.5))
  if pct == 0 then return "|cffccccccsteady|r" end
  return ("%s%+d%%|r"):format(pct > 0 and "|cff40ff40" or "|cffff6060", pct)
end

local function Text(parent, font, x, y, w)
  local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight")
  fs:SetPoint("TOPLEFT", x, y)
  if w then fs:SetWidth(w); fs:SetJustifyH("LEFT") end
  return fs
end

local function Button(parent, label, w, x, y, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22); b:SetPoint("TOPLEFT", x, y); b:SetText(label)
  b:SetScript("OnClick", onClick)
  return b
end

local function Tex(parent, layer, color, a)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetColorTexture(color[1], color[2], color[3], a or 1)
  return t
end

-- The list on the left: every key seen in the period, filtered and sorted.
-- Can this character do it? The recipe, spell, class or profession, not whether it's ready right now.
local function CanDo(key, known)
  local kind, id = key:match("^(%a+):(.+)$")
  local spellKnown = Api("IsPlayerSpell") or Api("IsSpellKnown")
  if kind == "cd" then for _, r in pairs(known.recipes) do if r.cd == id then return true end end return false end
  if kind == "craft" then return known.recipes[tonumber(id)] ~= nil end
  if kind == "item" then for _, r in pairs(known.recipes) do if r.output == tonumber(id) then return true end end return false end
  if kind == "port" then
    for _, p in ipairs(Catalog.PORTALS) do
      if p.key == id then return known.class == "MAGE" and p.faction == known.faction and (not spellKnown or spellKnown(p.spell)) end
    end
    return false
  end
  if kind == "svc" then local s = Catalog.SERVICES[id]; return s ~= nil and s.class == known.class end
  if kind == "prof" then return (known.profs or {})[id] and true or false end
  return false
end

-- Which profession or class a key belongs to: { key, label, order, spell (for the header icon) }.
local CLASSES = { MAGE = "Mage", ROGUE = "Rogue" }
local function ProfGroup(prof)
  for _, p in ipairs(Catalog.PROFESSIONS) do if p.key == prof then return { key = prof, label = p.name, order = 0, spell = p.spell } end end
  return { key = prof, label = prof:sub(1, 1):upper() .. prof:sub(2), order = 0 }
end
local function Group(key, recipes)
  local kind, id = key:match("^(%a+):(.+)$")
  local prof
  if kind == "cd" then prof = (Catalog.Cooldown(id) or {}).prof
  elseif kind == "craft" then prof = (recipes[tonumber(id)] or {}).prof
  elseif kind == "item" then for _, r in pairs(recipes) do if r.output == tonumber(id) then prof = r.prof end end
  elseif kind == "prof" then prof = id
  elseif kind == "port" then return { key = "MAGE", label = "Mage", order = 1 }
  elseif kind == "svc" then
    local class = (Catalog.SERVICES[id] or {}).class or "?"
    return { key = class, label = CLASSES[class] or class, order = 1, spell = (Catalog.SERVICES[id] or {}).spell }
  end
  if prof then return ProfGroup(prof) end
  return { key = "zother", label = "Crafted items, profession not known", order = 2 }
end
ns.MarketGroup = Group

local function BuildList()
  local period = PERIODS[state.period]
  local recipes, now = ns.CharDB().recipes, Now()
  list, state.total = {}, 0
  local known, mine, store = ns.Known(), ns.DB().marketMine, ns.MarketStore()
  for _, row in ipairs(Market.Keys(store, now, period.secs)) do
    if mine and not CanDo(row.key, known) then row = nil end
    local thing = row and Thing(row.key)
    if row then
    local label = thing.name
    local f = state.filter
    if f == "" or label:lower():find(f, 1, true) or Catalog.Label(row.key, recipes):lower():find(f, 1, true) or row.key:find(f, 1, true) then
      local mode = (row.stats and row.stats.n or 0) >= (row.full and row.full.n or 0) and "tip" or "price"
      local _, change = Market.Trend(store, row.key, mode, now, period.secs)
      list[#list + 1] = { key = row.key, label = label, thing = thing, mode = mode, stats = mode == "tip" and row.stats or row.full,
        n = row.n, change = change, group = Group(row.key, recipes) }
      state.total = state.total + row.n
    end
    end
  end
  -- Grouped by profession (then classes, then the rest), the general asks first in each, then by the sort.
  table.sort(list, function(a, b)
    local ga, gb = a.group, b.group
    if ga.order ~= gb.order then return ga.order < gb.order end
    if ga.label ~= gb.label then return ga.label < gb.label end
    if (a.thing.general ~= nil) ~= (b.thing.general ~= nil) then return a.thing.general ~= nil end
    if state.sort == "moves" then return math.abs(a.change or 0) > math.abs(b.change or 0) end
    if a.n ~= b.n then return a.n > b.n end
    return a.label < b.label
  end)
  local grouped, last = {}, nil
  for _, item in ipairs(list) do
    if item.group.key ~= last then
      last = item.group.key
      grouped[#grouped + 1] = { header = true, label = item.group.label, thing = { spell = item.group.spell } }
    end
    grouped[#grouped + 1] = item
  end
  list = grouped
  state.offset = math.max(0, math.min(state.offset, #list - ROWS))
end

local Refresh

local function ShowList()
  for i = 1, ROWS do
    local r, item = rows[i], list[i + state.offset]
    if item then
      rowKey[r] = item.key -- nil on a profession header
      r.name:SetText(item.header and ("|cffffd100" .. item.label .. "|r") or ("   " .. item.label))
      r.icon:SetShown(item.header == nil or item.thing.spell ~= nil)
      r.icon:SetTexture(Icon(item.thing))
      if item.header then r.price:SetText("")
      elseif item.thing.general then r.price:SetText(("|cffaaaaaa%d ask%s|r"):format(item.n, item.n == 1 and "" or "s")) -- mixed items: no one price
      else r.price:SetText(item.stats and item.stats.price and ns.Rough(item.stats.price) or "") end
      r.sel:SetShown(item.key == state.key)
      r:Show()
    else rowKey[r] = nil; r:Hide() end
  end
  ui.sortBtn:SetText(state.sort == "moves" and "Sort: biggest moves" or "Sort: most seen")
  ui.empty:SetShown(#list == 0)
  ui.empty:SetText(ns.DB().marketMine and "Nothing seen yet for what this character can do." or "Nothing seen yet. Spend some time in a city with Trade chat.")
  ui.mine:SetChecked(ns.DB().marketMine)
  ui.total:SetText(("Total data points: %d (last %s)"):format(state.total or 0, PERIODS[state.period].key))
end

local function Pick(key)
  state.key, state.mode = key, nil
  for _, item in ipairs(list) do if item.key == key then state.mode = item.mode end end
  Refresh()
end

-- The graph: three lines over the period, gold for the market price, green for what buyers bid (WTB), red
-- for what sellers ask (WTS). Each slice with data is a dot; dots are joined across empty slices.
local SERIES = { { "price", GOLD, 2.5 }, { "bid", GREEN, 1.5 }, { "offer", RED, 1.5 } }
local hitData = {} -- [hover column] = its slice of the series

-- "Dec 08 14:00 to 15:00": a slice's time span, in the period's tick format.
local function Span(s)
  local fmt = PERIODS[state.period].tick
  local a, b = date(fmt, s.from), date(fmt, s.to)
  return a == b and a or (a .. " to " .. b)
end

local function ShowSliceTip(hit)
  local s = hitData[hit]
  if not s then return end
  GameTooltip:SetOwner(hit, "ANCHOR_RIGHT")
  GameTooltip:AddLine(Span(s))
  local st = s.stats
  if not st then
    GameTooltip:AddLine("No data points", 0.6, 0.6, 0.6)
  else
    local text = ("%s from %d data point%s"):format(ns.Rough(st.price), st.n, st.n == 1 and "" or "s")
    ui.lastTip = text -- for the smoke tests
    GameTooltip:AddDoubleLine("Market price", text, GOLD[1], GOLD[2], GOLD[3], 1, 1, 1)
    if st.bid then GameTooltip:AddDoubleLine("Buyers bid (WTB)", ("%s from %d"):format(ns.Rough(st.bid), st.bidN), GREEN[1], GREEN[2], GREEN[3], 1, 1, 1) end
    if st.offer then GameTooltip:AddDoubleLine("Sellers ask (WTS)", ("%s from %d"):format(ns.Rough(st.offer), st.offerN), RED[1], RED[2], RED[3], 1, 1, 1) end
  end
  GameTooltip:Show()
end
local function ShowGraph(series)
  local top = 0
  for _, s in ipairs(series) do
    local st = s.stats
    if st then top = math.max(top, st.price or 0, st.bid or 0, st.offer or 0) end
  end
  top = top * 1.1
  local slot = GRAPH_W / #series
  local function Y(c) return math.max(1, c / top * GRAPH_H) end
  for _, def in ipairs(SERIES) do
    local field, set = def[1], ui.lines[def[1]]
    for _, d in ipairs(set.dots) do d:Hide() end
    for _, l in ipairs(set.segs) do l:Hide() end
    local lastX, lastY, n = nil, nil, 0
    for i, s in ipairs(series) do
      local v = s.stats and s.stats[field]
      if v and top > 0 then
        n = n + 1
        local x, y = (i - 0.5) * slot, Y(v)
        local dot = set.dots[n]
        dot:ClearAllPoints(); dot:SetPoint("CENTER", ui.graph, "BOTTOMLEFT", x, y); dot:Show()
        local seg = lastX and set.segs[n - 1]
        if seg then
          seg:SetStartPoint("BOTTOMLEFT", ui.graph, lastX, lastY)
          seg:SetEndPoint("BOTTOMLEFT", ui.graph, x, y)
          seg:Show()
        end
        lastX, lastY = x, y
      end
    end
  end
  for i, hit in ipairs(ui.hits) do
    hitData[hit] = series[i]
    hit:ClearAllPoints(); hit:SetPoint("BOTTOMLEFT", ui.graph, "BOTTOMLEFT", (i - 1) * slot, 0)
    hit:SetSize(slot, GRAPH_H); hit:SetShown(series[i] ~= nil)
  end
  ui.yTop:SetText(top > 0 and ns.Rough(math.floor(top)) or "")
  ui.yMid:SetText(top > 0 and ns.Rough(math.floor(top / 2)) or "")
  local period, now = PERIODS[state.period], Now()
  for i, frac in ipairs(TICKS) do
    ui.ticks[i]:SetText(frac == 1 and "now" or date(period.tick, now - math.floor(period.secs * (1 - frac))))
  end
  ui.noData:SetShown(top == 0)
end

local function ShowDetail()
  local key = state.key
  ui.detail:SetShown(key ~= nil)
  if not key then return end
  local period, db, now = PERIODS[state.period], ns.MarketStore(), Now()
  local thing = Thing(key)
  ui.icon.tex:SetTexture(Icon(thing))
  ui.icon.thing = thing
  ui.name:SetText(thing.name)
  local kind = key:match("^(%a+):")
  local makes = thing.recipe and thing.item and (ItemLink(thing.item) or ItemName(thing.item))
  local group = Group(key, ns.CharDB().recipes)
  local what = ({ cd = group.label .. " cooldown", craft = group.label .. " recipe",
    item = group.order == 2 and "Crafted item, profession not known" or (group.label .. " crafted item"),
    prof = "Asks for any " .. group.label:lower() .. " work, not one item", port = "Mage portal", svc = group.label .. " skill" })[kind]
  ui.kind:SetText((what or KIND_TEXT[kind] or "") .. (makes and (", makes " .. makes) or "") ..
    ((thing.item or thing.spell) and ". Shift-click the icon to link it." or ""))
  for i, b in ipairs(ui.periodBtns) do b:SetChecked(i == state.period) end
  local mode = state.mode or "tip"
  ui.modeLabel:SetText(IsService(key) and "Paid as:" or "Mats from:")
  for m, b in pairs(ui.modeBtns) do b.label:SetText(ModeLabel(key, m)[1]); b:SetChecked(m == mode); b.tip = ModeLabel(key, m)[2] end

  local st, change = Market.Trend(db, key, mode, now, period.secs)
  local lines = {}
  if not st then
    lines[1] = ("Nothing seen %s in the last %s."):format(ModeLabel(key, mode)[3], period.key)
  else
    local few = st.n < Market.MIN_N and "  |cffaaaaaa(too few to trust yet)|r" or ""
    if thing.general then -- many different items: only a rough guide, not a price
      lines[#lines + 1] = ("|cffffd100Typical tip on a general %s ask: %s|r   %s%s"):format(thing.general:lower(), ns.Rough(st.price),
        change and (Change(change) .. " on the " .. period.key .. " before") or "", few)
      lines[#lines + 1] = "|cffaaaaaaThese asks are for different items, so it's only a rough guide.|r"
    else
      lines[#lines + 1] = ("|cffffd100Market price: %s|r   %s%s"):format(ns.Rough(st.price), change and (Change(change) .. " on the " .. period.key .. " before") or "", few)
    end
    lines[#lines + 1] = ("|cff4ce64cBuyers (WTB):|r %s"):format(st.bid and ("%s typical, %d seen"):format(ns.Rough(st.bid), st.bidN) or "none seen")
    lines[#lines + 1] = ("|cffff5959Sellers (WTS):|r %s"):format(st.offer and ("%s typical, %d seen"):format(ns.Rough(st.offer), st.offerN) or "none seen")
    lines[#lines + 1] = ("Range %s to %s, middle half %s to %s"):format(ns.Rough(st.low), ns.Rough(st.high), ns.Rough(st.p25), ns.Rough(st.p75))
    local suggest = mode == "tip" and Market.Suggest(st)
    if suggest then lines[#lines + 1] = ("Suggested minimum tip: %s  (/opp tip ... suggest)"):format(ns.Rough(suggest)) end
    lines[#lines + 1] = ("%d data point%s in the last %s. Hover the graph to see each period's."):format(st.n, st.n == 1 and "" or "s", period.key)
    if st.shared > 0 then lines[#lines + 1] = ("%d of these came from other Opportunist players."):format(st.shared) end
  end
  local other = Market.Stats(db, key, mode == "tip" and "price" or "tip", now, period.secs)
  if other and other.price then
    lines[#lines + 1] = ("|cffaaaaaa%s%s: %s (%d seen)|r"):format(ModeLabel(key, mode == "tip" and "price" or "tip")[3]:sub(1, 1):upper(), ModeLabel(key, mode == "tip" and "price" or "tip")[3]:sub(2), ns.Rough(other.price), other.n)
  end
  ui.stats:SetText(table.concat(lines, "\n"))
  ShowGraph(Market.Series(db, key, mode, now, period.secs, period.slices))
end

Refresh = function()
  if not win then return end
  BuildList()
  if state.key == nil then
    for _, item in ipairs(list) do if item.key then state.key, state.mode = item.key, item.mode; break end end
  end
  ShowList()
  ShowDetail()
end

local function Build()
  win = CreateFrame("Frame", "OpportunistMarketFrame", UIParent, "BasicFrameTemplateWithInset")
  win:SetSize(720, 470); win:SetPoint("CENTER")
  win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
  win:SetFrameStrata("DIALOG"); win:Hide()
  tinsert(UISpecialFrames, "OpportunistMarketFrame")
  ns.AddDemoMark(win, "TOPRIGHT", -32, -6)
  local title = rawget(win, "TitleText") or Text(win, "GameFontHighlight", 10, -5)
  title:SetText(("Opportunist market (%s): tips and prices seen in chat"):format(ns.MarketScope()))
  ui.title = title

  -- left: search, sort, list
  local search = CreateFrame("EditBox", "OpportunistMarketSearch", win, "InputBoxTemplate")
  search:SetSize(130, 20); search:SetPoint("TOPLEFT", 20, -32); search:SetAutoFocus(false)
  search:SetScript("OnTextChanged", function(self) state.filter = (self:GetText() or ""):lower(); state.offset = 0; Refresh() end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  ui.search = search
  ui.sortBtn = Button(win, "Sort: most seen", 220, 12, -56, function()
    state.sort = state.sort == "seen" and "moves" or "seen"; Refresh()
  end)
  Text(win, "GameFontDisableSmall", 158, -36):SetText("search")
  for i = 1, ROWS do
    local r = CreateFrame("Button", "OpportunistMarketRow" .. i, win)
    r:SetSize(220, 22); r:SetPoint("TOPLEFT", 12, -104 - (i - 1) * 23)
    r.sel = Tex(r, "BACKGROUND", GOLD, 0.2); r.sel:SetAllPoints(); r.sel:Hide()
    local hl = Tex(r, "HIGHLIGHT", { 1, 1, 1 }, 0.08); hl:SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("LEFT", 2, 0)
    r.name = Text(r, "GameFontHighlightSmall", 24, -5, 130)
    r.price = r:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall"); r.price:SetPoint("TOPRIGHT", -4, -5)
    r:SetScript("OnClick", function(self) if rowKey[self] then Pick(rowKey[self]) end end)
    rows[i] = r
  end
  local mine = CreateFrame("CheckButton", "OpportunistMarketMine", win, "UICheckButtonTemplate")
  mine:SetSize(24, 24); mine:SetPoint("TOPLEFT", 10, -78)
  local mineText = rawget(mine, "Text") or Text(mine, "GameFontHighlightSmall", 26, -6)
  mineText:SetText("Only what this character can do")
  mine:SetScript("OnClick", function(self)
    ns.DB().marketMine = self:GetChecked() and true or false; state.offset = 0; state.key = nil; Refresh()
  end)
  ui.mine = mine
  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, delta) state.offset = state.offset - delta * 3; Refresh() end)
  ui.empty = Text(win, "GameFontDisable", 20, -112, 200)
  ui.total = Text(win, "GameFontDisableSmall", 16, -440, 220)
  ui.empty:SetText("Nothing seen yet. Spend some time in a city with Trade chat.")

  -- right: the chosen thing
  local d = CreateFrame("Frame", nil, win)
  d:SetPoint("TOPLEFT", 245, -28); d:SetPoint("BOTTOMRIGHT", -12, 10)
  ui.detail = d
  local icon = CreateFrame("Button", nil, d)
  icon:SetSize(40, 40); icon:SetPoint("TOPLEFT", 0, -2)
  icon.tex = icon:CreateTexture(nil, "ARTWORK"); icon.tex:SetAllPoints()
  icon:SetScript("OnEnter", function(self)
    local t = self.thing or {}
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if ns.demo then -- built by hand: other addons add the player's real data to item and spell tooltips
      ns.DemoTooltip(t); GameTooltip:Show(); return
    end
    -- a recipe you know shows its reagents; otherwise the item it makes, or the spell
    if t.spell and (t.recipe or not t.item) then GameTooltip:SetSpellByID(t.spell) elseif t.item then GameTooltip:SetItemByID(t.item) end
    GameTooltip:Show()
  end)
  icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
  icon:SetScript("OnClick", function(self)
    local link = Link(self.thing or {})
    local insert = Api("ChatEdit_InsertLink")
    if link and IsShiftKeyDown() and insert then insert(link) end
  end)
  ui.icon = icon
  ui.name = Text(d, "GameFontNormalLarge", 48, -4, 400)
  ui.kind = Text(d, "GameFontDisableSmall", 48, -26, 400)

  -- Two rows of radio buttons: the period, and who brings the mats.
  local function Radio(x, y, text, onClick)
    local b = CreateFrame("CheckButton", nil, d, "UIRadioButtonTemplate")
    b:SetSize(18, 18); b:SetPoint("TOPLEFT", x, y)
    b.label = Text(d, "GameFontHighlightSmall", x + 20, y - 3)
    b.label:SetText(text)
    b:SetScript("OnClick", function(self) self:SetChecked(true); onClick() end)
    return b
  end
  Text(d, "GameFontNormalSmall", 0, -53):SetText("Period:")
  ui.periodBtns = {}
  for i, p in ipairs(PERIODS) do
    ui.periodBtns[i] = Radio(60 + (i - 1) * 58, -50, p.key, function() state.period = i; Refresh() end)
  end
  ui.modeLabel = Text(d, "GameFontNormalSmall", 0, -75)
  ui.modeBtns = {
    tip = Radio(60, -72, MATS.tip[1], function() state.mode = "tip"; Refresh() end),
    price = Radio(176, -72, MATS.price[1], function() state.mode = "price"; Refresh() end),
  }
  for _, b in pairs(ui.modeBtns) do -- what each means, on hover
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip or ""); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  ui.stats = Text(d, "GameFontHighlight", 0, -100, 460)
  ui.stats:SetSpacing(3)

  local g = CreateFrame("Frame", nil, d)
  g:SetSize(GRAPH_W, GRAPH_H); g:SetPoint("BOTTOMLEFT", 0, 34)
  local bg = Tex(g, "BACKGROUND", { 0, 0, 0 }, 0.4); bg:SetAllPoints()
  ui.graph, ui.lines = g, {}
  for _, frac in ipairs({ 0.5, 1 / 1.1 }) do -- grid at the middle and the top value
    local grid = Tex(g, "BORDER", { 1, 1, 1 }, 0.08)
    grid:SetHeight(1); grid:SetPoint("BOTTOMLEFT", 0, GRAPH_H * frac); grid:SetPoint("RIGHT")
  end
  for _, def in ipairs(SERIES) do
    local set = { dots = {}, segs = {} }
    for i = 1, 52 do
      set.dots[i] = Tex(g, "OVERLAY", def[2]); set.dots[i]:SetSize(def[3] + 2.5, def[3] + 2.5); set.dots[i]:Hide()
      if g.CreateLine and i < 52 then -- no Line objects: dots only
        local l = g:CreateLine(nil, def[1] == "price" and "OVERLAY" or "ARTWORK")
        l:SetThickness(def[3]); l:SetColorTexture(def[2][1], def[2][2], def[2][3], 0.9); l:Hide()
        set.segs[i] = l
      end
    end
    ui.lines[def[1]] = set
  end
  -- Hover: one invisible column per period slice, with a tooltip of what went into it.
  ui.hits = {}
  for i = 1, 52 do
    local hit = CreateFrame("Button", nil, g) -- a Button: its HIGHLIGHT layer shows on hover
    hit:SetFrameLevel(g:GetFrameLevel() + 5)
    hit:EnableMouse(true)
    local hl = Tex(hit, "HIGHLIGHT", { 1, 1, 1 }, 0.08); hl:SetAllPoints()
    hit:SetScript("OnEnter", ShowSliceTip)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ui.hits[i] = hit
  end
  ui.yTop = g:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall"); ui.yTop:SetPoint("TOPLEFT", g, "TOPRIGHT", 4, 0)
  ui.yMid = g:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall"); ui.yMid:SetPoint("LEFT", g, "RIGHT", 4, 0)
  -- x axis: a time under each tick, a faint line up from the inner ones
  ui.ticks = {}
  for i, frac in ipairs(TICKS) do
    local x = GRAPH_W * frac
    local label = g:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    label:SetPoint(frac == 0 and "TOPLEFT" or frac == 1 and "TOPRIGHT" or "TOP", g, "BOTTOMLEFT", x, -2)
    ui.ticks[i] = label
    if frac > 0 and frac < 1 then
      local grid = Tex(g, "BORDER", { 1, 1, 1 }, 0.08)
      grid:SetWidth(1); grid:SetPoint("BOTTOMLEFT", x, 0); grid:SetPoint("TOP")
    end
  end
  ui.noData = g:CreateFontString(nil, "ARTWORK", "GameFontDisable"); ui.noData:SetPoint("CENTER")
  ui.noData:SetText("No data in this period")
  local legend = g:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall"); legend:SetPoint("TOP", g, "BOTTOM", 0, -16)
  legend:SetText("|cffffd100market price|r   |cff4ce64cbuyers bid (WTB)|r   |cffff5959sellers ask (WTS)|r")

  win:SetScript("OnShow", Refresh)
  -- Item names arrive from the server a moment after they're first asked for.
  local pending = false
  win:SetScript("OnEvent", function()
    if pending or not win:IsShown() then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; Refresh() end)
  end)
  ns.RegisterEvents(win, { "GET_ITEM_INFO_RECEIVED" })
end

-- Open the window. `filter` searches the list; `sort` is "seen" or "moves".
function ns.ShowMarket(filter, sort)
  if not win then Build() end
  state.filter = (filter or ""):lower()
  state.sort = sort or "seen"
  state.key, state.offset = nil, 0
  ui.search:SetText(state.filter)
  win:Show()
  Refresh()
end

function ns.MarketWindowState() return state, list, ui end -- for the smoke tests

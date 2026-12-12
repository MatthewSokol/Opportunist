-- Cooldowns for the AH: when you're in a city and a cooldown is ready (Arcanite, Mooncloth, the Salt Shaker...),
-- and buying its mats, crafting it and posting what it makes beats doing it for a tip in Trade by your threshold,
-- and you can pay for the mats, it tells you. Telling only: it never buys, crafts or posts for you.
-- AH prices come from Auctionator or TradeSkillMaster when one is installed.
local _, ns = ...
local Profit, Market, Catalog = ns.Profit, ns.Market, ns.Catalog

ns.DEFAULTS.cdProfit = { enabled = true, threshold = 50000, snoozeHours = 4 }
ns.CHAR_DEFAULTS.cdTold = {} -- [recipeID] = when you were last told about it

local function Api(name) return rawget(_G, name) end

-- The AH price of an item in copper, and where it came from, or nil.
local function Price(id)
  local A = Api("Auctionator")
  if A and A.API and A.API.v1 and A.API.v1.GetAuctionPriceByItemID then
    local ok, p = pcall(A.API.v1.GetAuctionPriceByItemID, "Opportunist", id)
    if ok and type(p) == "number" and p > 0 then return p, "Auctionator" end
  end
  local T = Api("TSM_API")
  if T and T.GetCustomPriceValue then
    for _, src in ipairs({ "DBMinBuyout", "DBMarket" }) do
      local ok, p = pcall(T.GetCustomPriceValue, src, "i:" .. id)
      if ok and type(p) == "number" and p > 0 then return p, "TSM" end
    end
  end
end
ns.AHPrice = Price

local function Source()
  if ns.demo then return "the tour's made-up AH" end
  local A, T = Api("Auctionator"), Api("TSM_API")
  if A and A.API and A.API.v1 then return "Auctionator" end
  if T then return "TSM" end
end

local function ItemName(id)
  local name = Api("GetItemInfo") and GetItemInfo(id)
  return name or ("item " .. id)
end

local function Have(id) return GetItemCount(id, true) end -- bags and bank

-- Every cooldown recipe this character knows, with its state: { recipeID, r, left, res, why, ok, margin, tip }.
function ns.CooldownDeals()
  local env = ns.demo and ns.demo.ah -- the tour's made-up AH prices, empty bags and gold
  local price, have = env and env.price or Price, env and env.have or Have
  local out, money = {}, env and env.money or (GetMoney and GetMoney() or 0)
  for rid, r in pairs(ns.CharDB().recipes) do
    if r.cd then
      local e = { recipeID = rid, r = r, left = ns.CooldownLeft(rid) }
      local tip = ns.MarketStats("cd:" .. r.cd, "tip")
      e.tip = tip and tip.n >= Market.MIN_N and tip.price or nil
      e.res, e.why = Profit.For(r, price, have, money)
      if e.res then e.ok, e.why, e.margin = Profit.Worth(e.res, ns.DB().cdProfit.threshold, e.tip) end
      out[#out + 1] = e
    end
  end
  table.sort(out, function(a, b) return a.r.name < b.r.name end)
  return out
end

-- "Buy 1 Arcanite Crystal and 1 Thorium Bar (32g), make Transmute: Arcanite, post Arcanite Bar at 60g:
-- about 25g profit, 15g more than a trade tip."
function ns.CooldownAdvice(e)
  local res, parts = e.res, {}
  for _, s in ipairs(res.shopping) do parts[#parts + 1] = ("%d %s"):format(s.n, ItemName(s.id)) end
  local buy = #parts > 0 and ("buy %s (%s), "):format(table.concat(parts, " and "), ns.Money(res.buy)) or "you have the mats: "
  local vs = e.tip and (", %s more than a trade tip (%s)"):format(ns.Money(e.margin), ns.Money(e.tip)) or ""
  return ("%s is ready: %scraft it, and post %s at %s. About %s profit after the AH cut%s."):format(
    e.r.name, buy, ItemName(e.r.output), ns.Money(res.sell), ns.Money(res.profit), vs)
end

local function Check()
  if ns.demo then return end -- paused during the tour
  local s = ns.DB().cdProfit
  if not (s.enabled and ns.InCity()) or InCombatLockdown() then return end
  local told, now = ns.CharDB().cdTold, time()
  for _, e in ipairs(ns.CooldownDeals()) do
    local last = told[e.recipeID]
    if e.left == 0 and e.ok and not (last and now - last < s.snoozeHours * 3600) then
      told[e.recipeID] = now
      ns.Notice(ns.CooldownAdvice(e))
      if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.TELL_MESSAGE) end
      ns.Journal("cd-profit", true, e.r.cd)
    end
  end
end
ns.CheckCooldownProfit = Check

-- Checked on arriving in a city, after a profession window is read, and every 5 minutes.
local f = CreateFrame("Frame")
f:SetScript("OnEvent", function() C_Timer.After(5, Check) end)
ns.RegisterEvents(f, { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "TRADE_SKILL_CLOSE" })
ns.OnLogin(function() C_Timer.NewTicker(300, Check) end)

ns.AddCommand("cd", function()
  local deals = ns.CooldownDeals()
  if #deals == 0 then ns.Print("No cooldowns known. Open your profession window once so I can read them."); return end
  local src = Source()
  ns.Print("your cooldowns for the AH (prices from %s, threshold %s over a trade tip):", src or "nothing: install Auctionator or TSM",
    ns.Money(ns.DB().cdProfit.threshold))
  for _, e in ipairs(deals) do
    local state = e.left > 0 and ("ready in %dh"):format(math.ceil(e.left / 3600)) or "ready"
    local text
    if not e.res then text = e.why
    elseif e.ok then text = ns.CooldownAdvice(e)
    else text = ("%s (profit %s%s)"):format(e.why, ns.Money(e.res.profit), e.tip and (", trade tip " .. ns.Money(e.tip)) or "") end
    DEFAULT_CHAT_FRAME:AddMessage(("  %s, %s: %s"):format(e.r.name, state, text))
  end
end, "/opp cd - your cooldowns: ready or not, and whether the AH beats a trade tip")

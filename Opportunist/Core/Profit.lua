-- Core/Profit: is a ready cooldown worth more crafted and sold on the AH than done for a tip in Trade?
-- No WoW API calls: prices and bag counts come in as functions.
--   recipe = { output = itemID, makes = how many, mats = { { id = itemID, n = count } } }
local _, ns = ...
ns = ns or _G.ns
local Profit = {}
ns.Profit = Profit

Profit.AH_CUT = 0.05 -- the auction house keeps 5% of a sale

-- What crafting and posting it is worth, or nil and why not.
-- { sell (each), revenue (after the cut), cost (every mat at AH price, bags included), profit, buy (what the
--   missing mats cost), shopping = { { id, n, each } }, afford }
function Profit.For(recipe, price, have, money)
  if not (recipe and recipe.output and recipe.mats and #recipe.mats > 0) then
    return nil, "no recipe details yet: open your profession window once"
  end
  local sell = price(recipe.output)
  if not sell then return nil, "no AH price for what it makes", recipe.output end
  local makes = recipe.makes or 1
  local res = { sell = sell, revenue = math.floor(sell * makes * (1 - Profit.AH_CUT)), cost = 0, buy = 0, shopping = {} }
  for _, m in ipairs(recipe.mats) do
    local each = price(m.id)
    if not each then return nil, "no AH price for a reagent", m.id end
    res.cost = res.cost + each * m.n
    local missing = math.max(0, m.n - (have(m.id) or 0))
    if missing > 0 then
      res.buy = res.buy + each * missing
      res.shopping[#res.shopping + 1] = { id = m.id, n = missing, each = each }
    end
  end
  res.profit = res.revenue - res.cost
  res.afford = (money or 0) >= res.buy
  return res
end

-- Worth telling you? It has to beat a customer's tip for the same cooldown (the trade rate, when known) by
-- at least `threshold`, and you have to be able to pay for what's missing.
-- Returns true, or false and why.
function Profit.Worth(res, threshold, tradeTip)
  local margin = res.profit - (tradeTip or 0)
  if margin < (threshold or 0) then
    return false, tradeTip and "the AH beats a trade tip by less than your threshold" or "the AH profit is under your threshold", margin
  end
  if not res.afford then return false, "you can't pay for the mats", margin end
  return true, nil, margin
end

return Profit

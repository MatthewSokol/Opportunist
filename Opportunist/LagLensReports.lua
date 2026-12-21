-- LagLens (optional): Opportunist's state at each LagLens snapshot and in /laglens api.
-- Only what Opportunist already keeps: no scans, no names, no chat text.
local _, ns = ...
local LL = rawget(_G, "LagLens")
if not (LL and LL.Provide) then return end

LL.Provide("Opportunist", function()
  local db = ns.DB() or {}
  local queued, outbox = 0, 0
  if ns.ShareQueued then queued, outbox = ns.ShareQueued() end
  return {
    enabled = db.enabled and true or false,
    tour = ns.demo and true or false,
    cards = ns.CardsShown and #ns.CardsShown() or 0,
    share_queued = queued,
    share_outbox = outbox,
  }
end)

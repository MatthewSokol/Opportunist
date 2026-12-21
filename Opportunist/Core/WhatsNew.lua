-- Core/WhatsNew: the highlights shown once after an upgrade, newest first, and which popup to show.
-- Add a version's lines when its candidate is made, from its CHANGELOG bullets; a fix-only patch adds none.
-- No WoW API calls (tested offline).
local _, ns = ...
ns = ns or _G.ns

ns.WhatsNew = {
  { v = "1.0.0",
    "Opportunist 1.0.0: the first full release, the same features as 0.3.0.",
  },
  { v = "0.3.0",
    "Water asks with no level go by the asker's level, when the game shows it.",
    "Offers like \"anyone need water?\" no longer make a card.",
    "A linked enchant matches only that enchant, not one with a similar name.",
  },
  { v = "0.2.0",
    "Take the tour: /opp demo shows every feature on made-up data.",
    "Water asks with a level count only when you can make that water.",
    "Market window: data point counts, and rounder prices (16g 50s).",
  },
}

local W = {}
ns.WhatsNewLogic = W
W.MAX_LINES = 8

-- "v1.2.0-3-gabc1234" or "1.2.0" -> 1, 2, 0; anything else -> nil.
function W.Parse(v)
  local a, b, c = tostring(v or ""):match("(%d+)%.(%d+)%.(%d+)")
  if a then return tonumber(a), tonumber(b), tonumber(c) end
end
function W.Plain(v)
  local a, b, c = W.Parse(v)
  return a and ("%d.%d.%d"):format(a, b, c) or nil
end
-- -1, 0 or 1; nil sorts before everything.
function W.Compare(x, y)
  local a = { W.Parse(x) }; local b = { W.Parse(y) }
  if not a[1] then return b[1] and -1 or 0 end
  if not b[1] then return 1 end
  for i = 1, 3 do if a[i] ~= b[i] then return a[i] < b[i] and -1 or 1 end end
  return 0
end

-- What to show at login: "welcome", "whatsnew" (with its versions) or nil, and the version to remember after.
-- fresh = no saved data before this login.
function W.Pick(list, lastSeen, running, fresh)
  local newest = list[1] and list[1].v
  local remember = W.Compare(newest, running) > 0 and newest or (W.Plain(running) or newest)
  if fresh then return "welcome", nil, remember end
  local since = {}
  for _, e in ipairs(list) do if W.Compare(e.v, lastSeen) > 0 then since[#since + 1] = e end end
  if #since == 0 then return nil, nil, remember end
  return "whatsnew", since, remember
end

-- The bullets to show: newest version first, at most 3 a version and MAX_LINES in all; true when some were left out.
function W.Lines(versions)
  local out, more = {}, false
  for _, e in ipairs(versions) do
    for i = 1, math.min(#e, 3) do
      if #out >= W.MAX_LINES then more = true; break end
      out[#out + 1] = { v = e.v, text = e[i] }
    end
    if #e > 3 then more = true end
  end
  return out, more
end

-- Problems with the table: versions descending and X.Y.Z, lines at most 90 characters, none newer than `toc`.
function W.Check(list, toc)
  local bad = {}
  for i, e in ipairs(list) do
    if not (type(e.v) == "string" and e.v:match("^%d+%.%d+%.%d+$")) then bad[#bad + 1] = "bad version " .. tostring(e.v) end
    if i > 1 and W.Compare(list[i - 1].v, e.v) <= 0 then bad[#bad + 1] = "not newest first at " .. tostring(e.v) end
    for _, line in ipairs(e) do if #line > 90 then bad[#bad + 1] = "over 90 characters: " .. line end end
  end
  if toc and list[1] and W.Compare(list[1].v, toc) > 0 then bad[#bad + 1] = list[1].v .. " is newer than the TOC's " .. toc end
  return bad
end

return W

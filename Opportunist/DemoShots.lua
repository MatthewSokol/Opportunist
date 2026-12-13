-- Development only: /opp demo shots hides the DEMO marker (and the tour panel) for listing screenshots.
-- Loaded from a #@do-not-package@ block in the .toc; package.ps1 leaves it out and verify-zip.ps1 fails if it ships.
local _, ns = ...

-- /opp demo shots [step]: on, at that step (or where the tour is); /opp demo shots off: back to normal.
function ns.DemoShots(arg)
  arg = arg or ""
  if arg == "whatsnew" then ns.ShowWhatsNew("whatsnew", ns.WhatsNew); return end -- no DEMO mark to hide
  local at
  for i, s in ipairs(ns.DemoSteps()) do if s.key == arg then at = i end end
  if not ns.demo then ns.StartDemo(at) elseif at then ns.DemoGo(at) end
  ns.demo.shots = arg ~= "off"
  ns.UpdateDemoMarks()
  local p = rawget(_G, "OpportunistDemoPanel")
  if p then p:SetShown(not ns.demo.shots) end
  ns.Print("Screenshot mode %s. /opp demo next and back still step through.", ns.demo.shots and "on: no DEMO marker" or "off")
end

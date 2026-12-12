-- Development only: /opp demo shots hides the DEMO marker (and the tour panel) for listing screenshots.
-- Loaded from a #@do-not-package@ block in the .toc; package.ps1 leaves it out and verify-zip.ps1 fails if it ships.
local _, ns = ...

function ns.DemoShots()
  if not ns.demo then ns.StartDemo() end
  ns.demo.shots = not ns.demo.shots
  ns.UpdateDemoMarks()
  local p = rawget(_G, "OpportunistDemoPanel")
  if p then p:SetShown(not ns.demo.shots) end
  ns.Print("Screenshot mode %s. /opp demo next and back still step through.", ns.demo.shots and "on: no DEMO marker" or "off")
end

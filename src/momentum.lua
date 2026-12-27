-- =====================================================================
-- Attack of Opportunity tracker
-- ---------------------------------------------------------------------
-- Mirrors the mechanic used by the icesus.core HUD: the server advertises
-- an available attack of opportunity through GMCP Char.Status, in the
-- fields `momentum` and `special_momentum`. When either is a non-empty
-- string, a skill is ready to fire with:  use <skillname>
--
-- This script keeps a global, aoo, in sync with those fields so the F1
-- key (and anything else) can read them without depending on the full
-- icesus.core HUD being installed. If icesus.core *is* loaded it sets the
-- exact same GMCP fields, so this works either way.
-- =====================================================================

aoo = aoo or {}
aoo.momentum        = aoo.momentum        or ""
aoo.specialMomentum = aoo.specialMomentum or ""

-- Pull the current values out of GMCP into our globals.
function aoo.update()
  local s = gmcp and gmcp.Char and gmcp.Char.Status
  if not s then return end
  aoo.momentum        = s.momentum         or ""
  aoo.specialMomentum = s.special_momentum or ""
end

-- True if any attack of opportunity is currently available.
function aoo.available()
  return (aoo.momentum ~= "" and aoo.momentum ~= nil)
      or (aoo.specialMomentum ~= "" and aoo.specialMomentum ~= nil)
end

-- Fire the available skill. Prefers special momentum (usually the rarer /
-- stronger proc); falls back to normal momentum. Returns true if it sent.
function aoo.use()
  aoo.update()  -- make sure we're current before acting
  local skill = nil
  if aoo.specialMomentum and aoo.specialMomentum ~= "" then
    skill = aoo.specialMomentum
  elseif aoo.momentum and aoo.momentum ~= "" then
    skill = aoo.momentum
  end
  if skill then
    send("use " .. skill)
    cecho("\n<green>[aoo]<reset> used <yellow>" .. skill .. "<reset>.\n")
    return true
  else
    cecho("\n<grey>[aoo]<reset> no attack of opportunity available.\n")
    return false
  end
end

-- Keep the globals fresh whenever Char.Status arrives over GMCP.
if aoo.handler then killAnonymousEventHandler(aoo.handler) end
aoo.handler = registerAnonymousEventHandler("gmcp.Char.Status", "aoo.update")

-- Prime once on (re)load in case Status already arrived.
aoo.update()

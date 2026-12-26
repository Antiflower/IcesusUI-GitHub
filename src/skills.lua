SKILL_LOOP_HP_FLOOR       = 0.30
SKILL_LOOP_WATCH_INTERVAL = 1.0

skill_loop = skill_loop or {}
-- skill_loop.last_cmd  persists across combats; set by skill_loop_start()
-- skill_loop.cmd       is the command currently being looped
-- skill_loop.active    / .paused / .sacrifice as before

-- Prefer server status directly; do not depend on core event-handler order.
function skill_loop_in_combat()
  local s = gmcp and gmcp.Char and gmcp.Char.Status
  if s and s.state ~= nil then return s.state == "combat" end
  return icesus and icesus.state and icesus.state.inCombat or false
end

function skill_loop_cancel_recovery()
  if skill_loop.recovery_timer then
    killTimer(skill_loop.recovery_timer)
    skill_loop.recovery_timer = nil
  end
end

function skill_loop_send(cmd)
  skill_loop_cancel_recovery()
  -- A saved sacrifice command can also return through loop or auto-start.
  -- Those paths restore the command text without the original HP flag.
  if not skill_loop.sacrifice and cmd:lower():find("%s+to%s+sacrifice%f[%A]") then
    skill_loop.sacrifice = true
    return skill_loop_check_hp()
  end
  send(cmd, false)
end

-- Unknown/missing busy information is NOT evidence that a skill is idle.
function skill_loop_reported_idle()
  local s = gmcp and gmcp.Char and gmcp.Char.Status
  local c = gmcp and gmcp.Char and gmcp.Char.Casting
  if not s or s.state ~= "combat" then return false end
  if s.busy ~= false and s.busy ~= 0 and s.busy ~= "0" then return false end
  if c and (c.active == true or c.active == 1 or c.active == "1") then return false end
  return true
end

function skill_loop_consider_recovery()
  if not skill_loop.active or skill_loop.paused or not skill_loop_reported_idle() then
    skill_loop_cancel_recovery()
    return
  end
  if skill_loop.recovery_timer then return end
  -- Only a new status event arms this one-shot retry. Never poll stale idle
  -- data forever, and allow time for the server to acknowledge a normal use.
  skill_loop.recovery_timer = tempTimer(2.0, function()
    skill_loop.recovery_timer = nil
    if not skill_loop.active or skill_loop.paused or not skill_loop_reported_idle() then return end
    if skill_loop.sacrifice then
      skill_loop_check_hp()
    else
      skill_loop_send(skill_loop.cmd)
    end
  end)
end

function skill_loop_cancel_watch()
  skill_loop_cancel_recovery()
  if skill_loop.watch_timer then
    killTimer(skill_loop.watch_timer)
    skill_loop.watch_timer = nil
  end
end

function skill_loop_hp_ratio()
  if not icesus or not icesus.state then return 1.0 end
  local v = icesus.state.vitals
  if not v or not v.hpmax or v.hpmax == 0 then return 1.0 end
  return v.hp / v.hpmax
end

function skill_loop_check_hp()
  if not skill_loop or not skill_loop.active then return end

  local ratio = skill_loop_hp_ratio()

  if ratio >= SKILL_LOOP_HP_FLOOR then
    if skill_loop.paused then
      skill_loop.paused = false
      skill_loop_cancel_watch()
      cecho("\n<green>[LOOP]<reset> HP recovered (" ..
            math.floor(ratio * 100) .. "%) — resuming sacrifice loop.\n")
    end
    skill_loop_send(skill_loop.cmd)
  else
    if not skill_loop.paused then
      skill_loop.paused = true
      cecho("\n<red>[LOOP]<reset> HP at " ..
            math.floor(ratio * 100) .. "% — sacrifice paused until above " ..
            math.floor(SKILL_LOOP_HP_FLOOR * 100) .. "%.\n")
    end

    if not skill_loop.watch_timer then
      skill_loop.watch_timer = tempTimer(SKILL_LOOP_WATCH_INTERVAL, function()
        skill_loop.watch_timer = nil
        if not skill_loop or not skill_loop.active then return end
        if not skill_loop_in_combat() then
          skill_loop.active = false
          skill_loop.paused = false
          cecho("\n<orange>[LOOP]<reset> Loop stopped — left combat while paused.\n")
          return
        end
        skill_loop_check_hp()
      end, false)
    end
  end
end

-- Central entry point used by every skill alias.
-- cmd      : full command string to send (e.g. "kick orc")
-- sacrifice: boolean — use the HP-gated sacrifice path
function skill_loop_start(cmd, sacrifice)
  skill_loop           = skill_loop or {}
  skill_loop.fleeing   = false -- explicit user restart releases the flee lock
  skill_loop.active    = true
  skill_loop.paused    = false
  skill_loop.sacrifice = sacrifice or false
  skill_loop.cmd       = cmd
  skill_loop.last_cmd  = cmd   -- remember for auto-start and "loop" alias

  skill_loop_cancel_watch()
  cecho("\n<cyan>[LOOP]<reset> Looping: <white>" .. cmd .. "<reset>\n")

  if sacrifice then
    skill_loop_check_hp()
  else
    skill_loop_send(cmd)
  end
end

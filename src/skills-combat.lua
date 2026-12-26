-- Stop the loop whenever GMCP reports we've left combat.
function skill_loop_on_status()
  if not skill_loop or not skill_loop.active then return end
  if not skill_loop_in_combat() then
    skill_loop.active = false
    skill_loop.paused = false
    skill_loop_cancel_watch()
    cecho("\n<orange>[LOOP]<reset> Loop stopped — left combat.\n")
    return
  end
  skill_loop_consider_recovery()
end

function skill_loop_on_casting()
  -- Casting updates can veto a pending retry; only Status arms recovery.
  if not skill_loop_reported_idle() then skill_loop_cancel_recovery() end
end

function skill_loop_on_disconnect()
  skill_loop.active = false
  skill_loop.paused = false
  skill_loop_cancel_watch()
end

for _, name in ipairs({"skill_loop_status_handler", "skill_loop_casting_handler", "skill_loop_disconnect_handler"}) do
  if _G[name] then pcall(killAnonymousEventHandler, _G[name]) end
end
skill_loop_cancel_watch()
skill_loop_status_handler = registerAnonymousEventHandler("gmcp.Char.Status", "skill_loop_on_status")
skill_loop_casting_handler = registerAnonymousEventHandler("gmcp.Char.Casting", "skill_loop_on_casting")
skill_loop_disconnect_handler = registerAnonymousEventHandler("sysDisconnectionEvent", "skill_loop_on_disconnect")

-- Display-only interpolation. Server snapshots remain authoritative.
if smoothCooldowns then smoothCooldowns.unload() end
smoothCooldowns = {handlers={}, generation=0}
local S = smoothCooldowns

function S.stop()
  S.generation = S.generation + 1
  if S.timer then killTimer(S.timer); S.timer=nil end
end

function S.reset()
  S.stop()
  S.received=nil
end

function S.arm()
  if S.timer or not S.received or not S.core then return end
  local active=false
  for _, c in ipairs(S.core.state.cooldowns or {}) do
    if (tonumber(c.remaining) or 0) > getEpoch()-S.received then active=true end
  end
  if not active then return end
  local generation=S.generation
  S.timer=tempTimer(0.25,function()
    S.timer=nil
    if generation~=S.generation or icesus~=S.core then return end
    S.core.refreshCooldowns()
    S.arm()
  end)
end

function S.detach()
  S.reset()
  local core=S.core
  if core then
    if core.refreshCooldowns==S.render then core.refreshCooldowns=S.originalRender end
    if core.onCooldowns==S.receive then core.onCooldowns=S.originalReceive end
  end
  S.core=nil
end

function S.attach()
  if not icesus or type(icesus.refreshCooldowns)~='function'
      or type(icesus.onCooldowns)~='function' then return end
  if S.core==icesus and icesus.refreshCooldowns==S.render
      and icesus.onCooldowns==S.receive then return end
  S.detach()
  local core=icesus
  S.core=core
  S.originalRender=core.refreshCooldowns
  S.originalReceive=core.onCooldowns
  local originalRender, originalReceive=S.originalRender,S.originalReceive
  S.render=function(...)
    if not S.received then return originalRender(...) end
    local authoritative=core.state.cooldowns
    local display={}
    local elapsed=math.max(0,getEpoch()-S.received)
    for i,c in ipairs(authoritative or {}) do
      local item={}
      for k,v in pairs(c) do item[k]=v end
      -- Round up: never display zero while a fraction of a second remains.
      item.remaining=math.ceil(math.max(0,(tonumber(c.remaining) or 0)-elapsed))
      display[i]=item
    end
    core.state.cooldowns=display
    local ok,err=pcall(originalRender,...)
    core.state.cooldowns=authoritative
    if not ok then error(err) end
  end
  S.receive=function(...)
    local packet=gmcp and gmcp.Char and gmcp.Char.Cooldowns
    if type(packet)~='table' or type(packet.cooldowns)~='table' then return end
    S.stop()
    S.received=getEpoch()
    originalReceive(...)
    S.arm()
  end
  core.refreshCooldowns=S.render
  core.onCooldowns=S.receive
  -- Do not timestamp cached GMCP as fresh data on install/reload.
end

local function register(event,fn)
  S.handlers[#S.handlers+1]=registerAnonymousEventHandler(event,fn)
end
function S.unload()
  S.detach()
  if S.attachTimer then killTimer(S.attachTimer); S.attachTimer=nil end
  for _,id in ipairs(S.handlers) do killAnonymousEventHandler(id) end
  S.handlers={}
end
local function scheduleAttach()
  if S.attachTimer then killTimer(S.attachTimer) end
  S.attachTimer=tempTimer(0,function() S.attachTimer=nil; S.attach() end)
end
register('sysLoadEvent',scheduleAttach)
register('sysInstallPackage',scheduleAttach)
register('sysConnectionEvent',function() S.reset(); scheduleAttach() end)
register('sysDisconnectionEvent',S.reset)
register('sysExitEvent',S.reset)
register('sysUninstallPackage',function(_,name)
  if name=='IcesusUI' then S.unload()
  elseif name=='Icesus' then S.detach() end
end)
S.attach()

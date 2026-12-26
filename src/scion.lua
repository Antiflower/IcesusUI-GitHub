scion_invokes = scion_invokes or {}
local S = scion_invokes
if S.cancelScan then S.cancelScan() end
if S.handlers then for _, id in ipairs(S.handlers) do killAnonymousEventHandler(id) end end
if S.responseTrigger then killTrigger(S.responseTrigger) end
S.scan, S.lastSent = nil, nil
S.effects, S.failed, S.duplicateKeys = {}, {}, {}
S.blockedUntil = nil
S.putrefyLast = nil
S.soulRendLast = nil
S.rooms = {}
S.roomsFile = getMudletHomeDir() .. "/scion-room-targets.lua"
if io.exists(S.roomsFile) then
  local ok = pcall(table.load, S.roomsFile, S.rooms)
  if not ok then S.rooms = {}; echo("\n[Scion] Could not load room aliases.\n") end
end
function S.saveRooms()
  local ok, err = pcall(table.save, S.aliasesFile, S.aliases)
  if not ok then echo("\n[Scion] Could not save room aliases: " .. tostring(err) .. "\n") end
  return ok
end
S.statusWords = {stunned=true, unconscious=true, prone=true, poisoned=true, wounded=true,
  burning=true, mindless=true, frozen=true, electrocuted=true, fighting=true}
function S.statusSuffix(text)
  if text == "on one knee" or text == "wreathed in sulfuric haze" then return true end
  local found = false
  for word in text:gmatch("%a+") do
    if word ~= "and" then
      if not S.statusWords[word] then return false end
      found = true
    end
  end
  return found
end
function S.nameKey(name)
  local key = name:lower():match("^%s*(.-)%s*$")
  while true do
    local base, suffix = key:match("^(.-)%s*%(([^()]*)%)$")
    if not base or not S.statusSuffix(suffix) then break end
    key = base:gsub("%s+$", "")
  end
  return (key:gsub("%s+", " "))
end
function S.isWounded(enemy)
  for status in (enemy.name or ""):lower():gmatch("%(([^()]*)%)") do
    if S.statusSuffix(status) and status:find("%f[%a]wounded%f[%A]") then return true end
  end
  return false
end

function scion_invokes.lowestEnemy(enemies)
  local best, lowest
  for _, enemy in ipairs(enemies or {}) do
    local hp = tonumber(enemy.hp)
    local name = type(enemy.name) == "string" and enemy.name:match("^%s*(.-)%s*$") or ""
    if hp and hp >= 0 and hp <= 100 and name ~= "" and name ~= "?"
        and not name:find("[%c;]") and (lowest == nil or hp < lowest) then
      best, lowest = name, hp
    end
  end
  return best, lowest
end



function S.roomId()
  local room = gmcp and gmcp.Room and gmcp.Room.Info
  return room and type(room.id) == "string" and room.id ~= "" and room.id or nil
end
function S.inCombat()
  local state = icesus and icesus.state
  local status = gmcp and gmcp.Char and gmcp.Char.Status
  return state and state.inCombat and (not status or status.state == "combat")
end
function S.validAlias(alias)
  return type(alias) == "string" and alias ~= "" and not alias:find("[%c;=]") and not S.statusSuffix(alias:lower())
end
function S.stableAlias(alias)
  return S.validAlias(alias) and not alias:match("%s%d+$") and not alias:match("^%d+[%.%s]")
end
-- Creature descriptions identify reusable knowledge; room IDs only guard in-flight work.
S.aliasesFile = getMudletHomeDir() .. "/scion-creature-aliases.lua"
S.aliases = {}
if io.exists(S.aliasesFile) then
  local ok = pcall(table.load, S.aliasesFile, S.aliases)
  if not ok then S.aliases={} end
else
  for _, entries in pairs(S.rooms) do
    for key, entry in pairs(entries) do
      if type(entry)=="string" then entry={alias=entry,aliases={entry}} end
      if type(entry)=="table" then
        key=S.nameKey(key)
        local merged=S.aliases[key] or {aliases={}}
        local seen={}
        for _, alias in ipairs(merged.aliases) do seen[alias]=true end
        for _, alias in ipairs(entry.aliases or {entry.alias}) do
          if S.stableAlias(alias) and not seen[alias] then
            merged.aliases[#merged.aliases+1]=alias; seen[alias]=true
          end
        end
        if not merged.alias and S.stableAlias(entry.alias) then merged.alias=entry.alias end
        S.aliases[key]=merged
      end
    end
  end
end
-- Dictionary records preserve the long description and rejection history.
for key, entry in pairs(S.aliases) do
  entry.description = entry.description or key
  entry.rejected = entry.rejected or {}
  entry.confirmed = entry.confirmed ~= false
  entry.source = entry.source or "migrated show id cache"
end
function S.confirmAliases(key, description, aliases, preferred)
  local old=S.aliases[key] or {}
  local rejected=old.rejected or {}
  local clean, seen={}, {}
  for _, alias in ipairs(aliases or {}) do
    if S.stableAlias(alias) and not seen[alias] then
      clean[#clean+1]=alias; seen[alias]=true
      rejected[alias]=nil -- a fresh parser response supersedes an old failure
    end
  end
  S.aliases[key]={description=description or key, aliases=clean,
    alias=seen[preferred] and preferred or nil, rejected=rejected,
    confirmed=true, source="show id", confirmedAt=getEpoch()}
end
function S.rejectAlias(key, alias)
  if not S.stableAlias(alias) then return end -- room numbers are ephemeral
  local entry=S.aliases[key] or {description=key,aliases={}}
  entry.rejected=entry.rejected or {}
  entry.rejected[alias]={reason="not found by game parser", at=getEpoch()}
  entry.needsRefresh=true
  if entry.alias==alias then entry.alias=nil end
  S.aliases[key]=entry
end
function S.remember(arg)
  local alias, description = arg:match("^%s*(.-)%s*=%s*(.+)$")
  if not alias then alias, description = arg:match("^%s*(.-)%s*$"), S.pending end
  local room = S.roomId()
  if not room or not description or (not arg:find("=",1,true) and S.pendingRoom ~= room) then
    echo("\n[Scion] Use srname alias = full description in the target's room.\n"); return
  end
  if not S.stableAlias(alias) then echo("\n[Scion] Use an unnumbered target alias.\n"); return end
  local key=S.nameKey(description)
  local entry=S.aliases[key] or {aliases={},rejected={}}
  entry.aliases[#entry.aliases+1]=alias
  entry.alias,entry.description,entry.manual,entry.confirmed=alias,description,true,true
  entry.rejected=entry.rejected or {}; entry.rejected[alias]=nil
  entry.needsRefresh=nil; entry.source="manual override"
  S.aliases[key]=entry
  S.saveRooms()
  echo("\n[Scion] Saved reusable creature alias.\n")
end
function S.cancelScan()
  local scan = S.scan
  S.scan = nil
  if scan then
    for _, id in ipairs(scan.triggers) do killTrigger(id) end
    if scan.timer then killTimer(scan.timer) end
  end
end
function S.parseIdRow(line)
  local description, alias = line:match("^  (.-)%s%s+([^ ].-)%s*$")
  if not description or description == "Item" or alias == "" or alias:find("[%c;=]") then return end
  return S.nameKey(description), alias
end
function S.enemyCount(key)
  local count, wounded = 0, false
  for _, enemy in ipairs(icesus.state.enemies or {}) do
    if S.nameKey(enemy.name or "") == key then
      count = count + 1
      wounded = wounded or S.isWounded(enemy)
    end
  end
  return count, wounded
end
function S.requestValid(request)
  return S.inCombat() and S.roomId()==request.room and S.enemyCount(request.key)>0
end
function S.token(key, ordinal) return key .. "#" .. tostring(ordinal or 1) end
local function failed(key,alias)
  return (S.failed[key] or {})[alias:lower()]
end
local ruinUntil
-- A short combat name may refer to multiple creatures. Only clear a unique
-- match, and never treat the ordinary putrefied-wound damage tick as consumption.
local function consumePutrefy(name)
  local who=S.nameKey(name)
  local match,seen=nil,{}
  for _,enemy in ipairs(icesus.state.enemies or {}) do
    local key=S.nameKey(enemy.name or "")
    seen[key]=(seen[key] or 0)+1
    local token=S.token(key,seen[key])
    local fx=S.effects[token] or {}
    local known=fx.putrefyName
    local matchesName=known==who or (not known and
      (" "..key:gsub("[,%.]"," ").." "):find(" "..who.." ",1,true))
    if matchesName then
      if match then return end
      match=token
    end
  end
  if match and S.effects[match] and S.effects[match].putrefy then
    S.effects[match].putrefy=nil
    echo("\n[Scion] Ruinous Touch consumed Putrefy on "..name..".\n")
  end
end
function S.invokeTarget(request, alias)
  if not S.requestValid(request) or not S.validAlias(alias) then return false end
  if request.allowed then request.allowed[request.token]=nil end
  request.tried[alias]=true
  request.alias, request.at = alias, getEpoch()
  S.lastSent = request
  send("invoke " .. request.spell .. " at " .. alias)
  return true
end
function S.responseLine(line)
  if line:match("let the ruinous energies flow into [%a]+%.%s*$") then
    ruinUntil=getEpoch()+3
  elseif ruinUntil then
    if getEpoch()>ruinUntil then ruinUntil=nil
    else
      local name=line:match("^(.+)'s? putrid wounds violently erupt open and start flowing blood and pus!%s*$")
      if name then ruinUntil=nil;consumePutrefy(name) end
    end
  end
  if line:match("^.+ arrives from .+%.$") or line:match("^.+ leaves to .+%.$") then
    ruinUntil=nil
    S.failed={}
    if S.lastSent then S.lastSent.allowed=nil end
    return
  end
  local last = S.lastSent
  if not last or getEpoch() - last.at > 5 then return end
  local success = (last.spell == "soul rend" and
      (line:find("^You rend .-'s soul asunder") or line:find("soul has already been rent asunder",1,true)))
    or (last.spell == "putrefy" and
      (line:find("as you invoke a magical infection",1,true) or line:find("already affected by putrefy",1,true)))
  if line:match("^You aren't in combat with .+%.$") or line:match("^You are not in combat with .+%.$") then
    S.lastSent=nil
    S.failed[last.key]=S.failed[last.key] or {}
    S.failed[last.key][last.alias:lower()]=true
    echo("\n[Scion] Wrong combat target. Next press will prefer another alias.\n")
    return
  end
  if success then
    local same=S.roomId()==last.room and S.enemyCount(last.key)==last.count
    local already=(last.spell=="putrefy" and line:find("already affected by putrefy",1,true))
      or (last.spell=="soul rend" and line:find("soul has already been rent asunder",1,true))
    if same then
      local effects=S.effects[last.token] or {}
      effects.count=last.count
      effects[last.spell]=true -- Last observed application, never a casting restriction.
      if last.spell=="putrefy" then
        local target=line:match("invoke a magical infection on (.-)'s? wounds")
          or line:match("^(.+) is already affected by putrefy")
        effects.putrefyName=target and S.nameKey(target) or nil
      end
      S.effects[last.token]=effects
    end
    if last.spell == "soul rend" then
      S.soulRendLast = last.token
    else
      S.putrefyLast = last.token
    end
    S.lastSent = nil
    -- Continue the original keypress only on an explicit already-affected reply.
    if already and same and last.allowed and next(last.allowed) and S.inCombat() then
      S.targetSpell(last.spell,last.allowed,last.tried)
    end
  elseif line == "Sunlight hinders your ability to conjure up your natural powers." then
    S.lastSent = nil -- the game answered; preserve this target for a later attempt
  elseif last.spell == "soul rend" and line:match("^.+ soul holds nothing valuable to you%.$") then
    S.soulRendLast = last.token -- completed attempt, not a permanent exclusion
    S.lastSent = nil
  elseif line:find("You cannot invoke anything yet.",1,true) then
    S.lastSent = nil -- retry the same eligible target on the next press
  elseif line:find("doesn't have any wounds to infect",1,true) then
    -- A rejected invocation is not evidence about another numbered creature.
    if last.spell=="putrefy" then S.putrefyLast=last.token end
    S.lastSent = nil
  elseif line:match("^You can't see (.+) here%.$") == last.alias then
    S.rejectAlias(last.key,last.alias)
    S.saveRooms(); S.lastSent = nil
  elseif line:find("^You ") and (line:find("enough",1,true) or line:find("cannot invoke",1,true)) then
    S.lastSent = nil
  end
end
-- Prefer the room's numbered handle. A conflicting count is a reason to
-- rank the available rows, not to discard the player's request.
local function pickAlias(scan)
  local rows={}
  for _,row in ipairs(scan.rows) do
    if row.key==scan.key then rows[#rows+1]=row end
  end
  local entry=S.aliases[scan.key] or {}
  local best,score
  local function consider(alias,rank)
    if not S.validAlias(alias) then return end
    if scan.tried[alias] then rank=rank-2000 end
    if failed(scan.key,alias) or (entry.rejected or {})[alias] then rank=rank-1000 end
    if not score or rank>score then best,score=alias,rank end
  end
  for i,row in ipairs(rows) do
    local handle=row.alias
    if not handle:match("%s%d+$") then
      local count,ordinal=0,0
      for _,item in ipairs(scan.rows) do
        if item.alias:gsub("%s%d+$","")==handle then
          count=count+1
          if item==row then ordinal=count end
        end
      end
      if count>1 then handle=handle.." "..ordinal end
    end
    local rank=50+(i==scan.ordinal and 10 or 0)
    if S.isWounded(row) and scan.spell=="putrefy" then rank=rank+100 end
    if row.name:lower():find("fighting",1,true) then rank=rank+15 end
    consider(handle,rank)
  end
  local function cached(alias)
    if not S.stableAlias(alias) then return end
    local rank=alias:find(" ",1,true) and 40 or 20
    if scan.key:find(alias:lower(),1,true) then rank=rank+10 end
    if alias==entry.alias then rank=rank+5 end
    if #rows==1 and alias:find(" ",1,true) and not rows[1].alias:match("%s%d+$") then rank=rank+115 end
    if entry.manual and alias==entry.alias and #rows<=1 then rank=200 end
    consider(alias,rank)
  end
  cached(entry.alias)
  for _,alias in ipairs(entry.aliases or {}) do cached(alias) end
  if not best then
    local short=scan.key:match("^([^,%(]+)") or scan.key
    consider(short:match("([%a'%-]+)%s*$"),0)
  end
  return best
end
function S.finishScan(scan)
  if S.scan~=scan then return end
  S.cancelScan()
  if not S.requestValid(scan) then return end
  local alias=pickAlias(scan)
  if alias and scan.tried[alias] then return end
  if not alias then echo("\n[Scion] No usable target name. Use srname to supply one.\n");return end
  S.invokeTarget(scan,alias)
end
function S.lookupLine(scan,raw)
  if S.scan~=scan then return end
  if raw=="Names recognized by the parser, on the ground:" then
    scan.started=true;deleteLine();return
  end
  if not scan.started then return end
  if raw=="Use 'show id <object>' to see every name for a single item." then
    deleteLine();S.finishScan(scan);return
  end
  if raw:match("^%s*Item%s+Name to type%s*$") then deleteLine();return end
  local key,alias=S.parseIdRow(raw)
  if key then
    local description=raw:match("^  (.-)%s%s+[^ ].-%s*$")
    scan.rows[#scan.rows+1]={key=key,alias=alias,name=description}
    deleteLine()
  end
end
function S.scanRoom(request)
  if S.scan then return end
  local scan = {}
  for k,v in pairs(request) do scan[k]=v end
  scan.names, scan.rows, scan.triggers, scan.phase = {}, {}, {}, "ground"
  S.scan = scan
  scan.triggers[1] = tempRegexTrigger("^.*$", function() S.lookupLine(scan, matches[1]) end)
  scan.timer = tempTimer(5, function()
    if S.scan == scan then
      S.cancelScan(); echo("\n[Scion] Alias lookup timed out; no invocation sent.\n")
    end
  end)
  send("show id ground", false)
end
function S.candidates(spell,allowed)
  local out, seen, fallback = {}, {}, {}
  for _,enemy in ipairs(icesus.state.enemies or {}) do
    local key=S.nameKey(enemy.name or "")
    seen[key]=(seen[key] or 0)+1
    local token=S.token(key,seen[key])
    if (not allowed or allowed[token]) and key~="" and key~="something" and key~="?" and not key:find("[%c;]") then
      local list=spell=="putrefy" and not S.isWounded(enemy) and fallback or out
      list[#list+1]={key=key,name=enemy.name,ordinal=seen[key],token=token,count=S.enemyCount(key)}
    end
  end
  if #out>0 then return out end
  if not allowed then return fallback end
  return out
end
function S.targetSpell(spell,allowed,tried)
  if S.scan then return end
  if not S.inCombat() then echo("\n[Scion] No active combat target.\n"); return end
  local room = S.roomId()
  if not room then return end
  S.lastSent=nil
  local choices = S.candidates(spell,allowed)
  if allowed and #choices==0 then return end
  if not allowed then
    allowed={}
    for _,candidate in ipairs(choices) do allowed[candidate.token]=true end
  end
  local request
  local previous = spell == "soul rend" and S.soulRendLast or S.putrefyLast
  -- Lua's and/or selection would use Putrefy's cursor for a nil Soul Rend cursor.
  if spell == "soul rend" then previous = S.soulRendLast end
  local passed = previous == nil
  local counts = {}
  for _, enemy in ipairs(icesus.state.enemies or {}) do
    local key=S.nameKey(enemy.name or ""); counts[key]=(counts[key] or 0)+1
    local token=S.token(key,counts[key])
    if passed then
      for _, candidate in ipairs(choices) do if candidate.token==token then request=candidate; break end end
    end
    if request then break end
    if token==previous then passed=true end
  end
  request=request or choices[1]
  if not request then
    echo("\n[Scion] No active combat target.\n");return
  end
  request.room,request.spell,request.allowed=room,spell,allowed
  request.tried=tried or {}
  S.pending, S.pendingRoom = request.name, room
  S.scanRoom(request)
end
function S.soulRend() S.targetSpell("soul rend") end
function S.putrefy() S.targetSpell("putrefy") end
function S.resetEncounter()
  ruinUntil=nil
  S.cancelScan(); S.lastSent=nil; S.effects={}; S.failed={}; S.duplicateKeys={}; S.putrefyLast=nil; S.soulRendLast=nil
end
S.responseTrigger = tempRegexTrigger("^.*$", function() S.responseLine(matches[1]) end)
S.handlers = {}
local function register(event, fn)
  S.handlers[#S.handlers+1] = registerAnonymousEventHandler(event, fn)
end
register("gmcp.Char.Status", function()
  if not S.inCombat() then S.resetEncounter(); return end
  for token,effects in pairs(S.effects) do
    if S.enemyCount(token:match("^(.*)#%d+$"))~=effects.count then S.effects[token]=nil end
  end
  for key in pairs(S.failed) do if S.enemyCount(key)==0 then S.failed[key]=nil end end
end)
register("gmcp.Room.Info", function()
  if S.encounterRoom ~= S.roomId() then S.resetEncounter() end
  S.encounterRoom = S.roomId()
end)
register("gmcp.Char.EnemyDeath", function()
  S.cancelScan(); S.lastSent=nil
  S.soulRendLast=nil; S.putrefyLast=nil -- restart with fresh room numbering after deaths
  for token,fx in pairs(S.effects) do if fx.count>1 then S.effects[token]=nil end end
  local dead=gmcp.Char.EnemyDeath and gmcp.Char.EnemyDeath.name
  if type(dead)=="string" then
    local key=S.nameKey(dead)
    S.effects[S.token(key,1)]=nil
    S.failed[key]=nil
  end
end)
register("sysDisconnectionEvent", S.resetEncounter)
S.encounterRoom = S.roomId()
register("sysUninstallPackage", function(_, package)
  if package ~= "IcesusUI" then return end
  S.cancelScan()
  if S.responseTrigger then killTrigger(S.responseTrigger); S.responseTrigger=nil end
  for _, id in ipairs(S.handlers) do killAnonymousEventHandler(id) end
  S.handlers={}
end)

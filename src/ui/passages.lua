-- Observe only. One outgoing attempt can have at most one result. Never
-- queue commands, infer reverse links, set locks or write to the map.
local T={history={},counts={},ttl=5,limit=200,paused=false}
U.trail=T
local short={n="north",ne="northeast",e="east",se="southeast",s="south",
  sw="southwest",w="west",nw="northwest",u="up",d="down"}
local function direction(s)
  return short[s] or (compass[s] and s)
end
local function roomPacket()
  local r=gmcp and gmcp.Room and gmcp.Room.Info
  if type(r)=="table" and type(r.id)=="string" and r.id~="" and r.id~="0" then return r end
end
local function valid(hex)
  return type(hex)=="string" and hex~="" and hex~="0"
end
local function countEvent(key)
  T.counts[key]=(T.counts[key] or 0)+1
end
local function cancel()
  if T.pending then countEvent("uncertain") end
  T.pending=nil
end
local function pending()
  if T.pending and getEpoch()-T.pending.time>T.ttl then cancel() end
  return T.pending
end
local function record(result,kind)
  local a=T.pending
  T.pending=nil
  a.result,a.kind,a.time=result,kind,getEpoch()
  countEvent(kind)
  local list=T.history
  list[#list+1]=a
  if #list>T.limit then table.remove(list,1) end
end
local function doorCommand(command)
  local verb,object=command:match("^(%a+) (.+)$")
  if verb~="open" and verb~="close" and verb~="lock" and verb~="unlock" then return end
  local dir=object:match("^door (%a+)$") or object:match("^(%a+) door$") or object:match("^gate (%a+)$")
    or object:match("^(%a+) gate$") or object:match("^(%a+)$")
  return dir and direction(dir),verb
end
function T.sent(raw)
  if T.paused or S.disconnected or U.mode=="off" or type(raw)~="string" then return end
  local r=roomPacket()
  local prior=pending()
  if not r then cancel();return end
  local cmd=raw:match("^%s*(.-)%s*$")
  if cmd=="" or #cmd>96 or cmd:find("[;\r\n]") then cancel();return end
  local exits=type(r.exits)=="table" and r.exits or {}
  local dir=direction(cmd:lower())
  local key,verb
  if exits[cmd]~=nil then key=cmd
  elseif dir then key=dir
  else
    for i,name in ipairs(exits) do if name==cmd then key=cmd;break end end
    if not key then key,verb=doorCommand(cmd:lower()) end
  end
  local saved
  for _,link in ipairs(igoto and igoto.links and igoto.links[r.id] or {}) do
    if link.cmd==cmd then key=key or cmd;saved=link.destHex;break end
  end
  if not key then cancel();return end
  -- Rapid repeated attempts have ambiguous replies. Discard both.
  local now=getEpoch()
  T.lastRoom=r.id
  if prior or (T.hold and now<T.hold) then
    cancel()
    T.hold=now+T.ttl
    return
  end
  local dest=exits[key]
  if dest==nil then dest=saved end
  T.pending={time=now,from=r.id,room=r.name or "Unknown room",cmd=key,
    dest=valid(dest) and dest or nil,verb=verb}
  countEvent("attempts")
end
function T.arrived()
  local r=roomPacket()
  if not r then cancel();return end
  if T.hold and T.lastRoom and T.lastRoom~=r.id then T.hold=nil end
  T.lastRoom=r.id
  local a=pending()
  if not a or a.from==r.id then return end
  if not a.verb and a.dest==r.id then record("Passed","passed") else cancel() end
end

-- These recognizers require a pending movement or directional door command.
-- Use fixed summaries instead of retaining arbitrary game lines.
local doorStates={locked="Locked",closed="Closed",shut="Closed",open="Open",unlocked="Unlocked"}
local results={open="Open",close="Closed",lock="Locked",unlock="Unlocked"}
local function classify(a,s)
  if #s>160 or s:find("[:%[%]<>]") then return end
  s=s:lower():gsub("[.!]+$","")
  if s:find(" says ") or s:find(" tells ") then return end
  if s=="you are too exhausted to continue walking" or s=="you are too tired to move" then
    return "Exhausted","temporary"
  end
  local road=s:match("^the road does not lead (%a+) from here, so you stand still$")
  if road and direction(road)==a.cmd then return "Road ends","refused" end
  if s:match("^as there is different terrain to .-you stand still$") then return "Terrain change","refused" end
  if s=="you cannot cross this terrain" or s=="you cannot enter that terrain"
    or s=="the terrain is impassable" or s=="you cannot swim across that"
    or s=="you cannot climb that steep slope" then return "Terrain blocked","refused" end
  if s=="you cannot go that way" or s=="you can't go that way" or s=="you cannot go in that direction"
     or s=="you can't go in that direction" or s=="there is no exit in that direction"
     or s=="you cannot move in that direction" or s=="you cannot go there" then
    return "No passage","refused"
  end
  if s:match("^[%a '%-]+ blocks your way$") or s:match("^[%a '%-]+ prevents you from passing$")
    or s:match("^[%a '%-]+ blocks your path$") then return "Blocked","refused" end
  local target,state=s:match("^(.+) is (%a+)$")
  if target and doorStates[state] then
    target=target:gsub("^the ",""):gsub("^a ","")
    local d=target:match("^door to the (%a+)$") or target:match("^gate to the (%a+)$")
      or target:match("^(%a+) door$") or target:match("^(%a+) gate$")
    if d and direction(d) and direction(d)~=a.cmd then return end
    if target=="door" or target=="gate" or target=="trapdoor" or (d and direction(d))
      or target:match("^[%a %-]+ door$") or target:match("^[%a %-]+ gate$") then
      if state=="locked" or state=="closed" or state=="shut" or a.verb then
        return doorStates[state],"door"
      end
    end
  end
  if a.verb then
    local obj=s:match("^you "..a.verb.." the (.+)$")
    if obj=="door" or obj=="gate" or obj=="door to the "..a.cmd or obj=="gate to the "..a.cmd then
      return results[a.verb],"door"
    end
    if s=="it is locked" or s=="it's locked" then return "Locked","door" end
  end
end
function T.text(s)
  local a=pending()
  if not a or type(s)~="string" then return end
  local r=roomPacket()
  if not r or a.from~=r.id then cancel();return end
  local result,kind=classify(a,s)
  if result then
    record(result,kind)
    R.failure(a)
  end
end
function T.latest(hex,cmd,dest)
  local now=getEpoch()
  for i=#T.history,1,-1 do
    local v=T.history[i]
    if v.from==hex and v.cmd==cmd then
      if v.dest and valid(dest) and v.dest~=dest then return end
      if now-v.time>(v.kind=="temporary" and 20 or 300) then return end
      return v
    end
  end
end
function T.report()
  pending()
  local c=T.counts
  echo(string.format("\n[Passages] %s | %d passed | %d refusals | %d door observations | %d inconclusive\n",
    (T.paused or U.mode=="off") and "paused" or "listening",c.passed or 0,
    (c.refused or 0)+(c.temporary or 0),c.door or 0,c.uncertain or 0))
  for i=math.max(1,#T.history-9),#T.history do
    local v=T.history[i]
    echo(string.format("%s  %s  /  %s  /  %s\n",os.date("%H:%M:%S",math.floor(v.time)),v.room,v.cmd,v.result))
  end
end
function T.clear()
  T.pending,T.hold,T.history,T.counts,T.lastRoom=nil,nil,{},{},nil
end
function T.pause(value)
  T.paused=value
  cancel()
  T.hold=nil
end
on("sysDataSendRequest",function(_,cmd)
  if R.job and not R.job.preview and cmd~=R.job.sending then R.cancel("Other command sent. Stopped.") end
  T.sent(cmd)
  local j=R.job
  if j and j.sending==cmd and j.expected then j.attempt=T.pending end
end)
T.trigger=tempRegexTrigger([[^(?i:(?:you |the |as there |there is |it[' ]|.{0,65}(?:door|gate) |.{1,65} (?:blocks|prevents) )[^\r\n]{0,160})$]],function()
  if T.pending then T.text(matches[1]) end
end)

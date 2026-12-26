-- Surface routes use server coordinates. No Mudlet rooms or exits are created.
local R={}
U.routes=R
local dirs={{1,0,"east"},{0,1,"south"},{-1,0,"west"},{0,-1,"north"},
  {1,1,"southeast"},{1,-1,"northeast"},{-1,1,"southwest"},{-1,-1,"northwest"}}
local function key(x,y) return y*1600+x end
local function xy(k) return k%1600,math.floor(k/1600) end
local costs={}
local function cost(chars,n)
  for c in chars:gmatch(".") do costs[c]=n end
end
cost("-|/\\=+",2)
cost(".",3)
cost("pmM_?*c",4)
cost("fedwtT",5)
cost("FEDWhg",7)
cost("HsSzZa",10)
-- Run Anywhere's road geometry applies to guesses. A recorded exit takes priority.
local roads={["-"]=true,["|"]=true,["/"]=true,["\\"]=true,["+"]=true,["="]=true,["."]=true,c=true}
local function tile(x,y) return A.rows[y+1]:sub(x+1,x+1) end
local function along(t,dx,dy)
  if t=="-" then return dy==0 end
  if t=="|" then return dx==0 end
  if t=="/" then return dx==-dy end
  if t=="\\" then return dx==dy end
  return true
end
local function plausible(x,y,a,b,t,finish)
  if not finish and (t=="c" or t=="*" or t=="?") then return false end
  local from=tile(x,y)
  if roads[from] and roads[t] and
    (not along(from,a-x,b-y) or not along(t,a-x,b-y)) then return false end
  return a==x or b==y or costs[tile(a,y)] or costs[tile(x,b)]
end
local function distance(x,y,g)
  return math.max(math.abs(x-g.x),math.abs(y-g.y))
end
local function at(hex)
  local s=icesus.mapper.idMap.seen[hex]
  if type(s)~="string" then return end
  local x,y=(s.."|"):match("|Outworld|[^|]*|(%d+),(%d+),0|")
  if x then return tonumber(x),tonumber(y) end
end
local function entrances(fn)
  P.seed()
  for k,v in pairs(P.saved) do if not P.observed[k] then fn(v) end end
  for _,v in pairs(P.observed) do fn(v) end
end
local function choices(hits)
  table.sort(hits,function(a,b)
    if a.name~=b.name then return a.name<b.name end
    if a.x~=b.x then return a.x<b.x end
    return a.y<b.y
  end)
  R.list={}
  if #hits==0 then return "No outdoor matches." end
  local lines={"Use gt plan #1 to preview or gt ow #1 to travel."}
  for i=1,math.min(20,#hits) do
    local v=hits[i]
    R.list[i]=v
    lines[#lines+1]="#"..i.." "..v.name.." @"..v.x..","..v.y
  end
  if #hits>20 then lines[#lines+1]="Showing 20 of "..#hits..". Narrow with gt list <text>." end
  return table.concat(lines,"\n")
end
local function search(query)
  local hits={}
  entrances(function(v)
    if v.area:lower():find(query,1,true) then hits[#hits+1]=v end
  end)
  for k,n in pairs(igoto.nicks or {}) do
    local x,y=at(n.hex)
    if x and k:lower():find(query,1,true) then
      hits[#hits+1]={x=x,y=y,name=k.." [nickname]",outside=n.hex}
    end
  end
  return choices(hits)
end
function R.resolve(text)
  text=text:lower()
  if text=="treasure" then return A.treasure,"Examine a treasure paper first (la paper)." end
  if text:sub(1,1)=="#" then
    local v=R.list and R.list[tonumber(text:match("^#(%d+)$") or "")]
    if v then return v end
    return nil,"Choose a number from gt list <text>."
  end
  local x,y=text:match("^(%d+)%s*[, ]%s*(%d+)$")
  if x then
    x,y=tonumber(x),tonumber(y)
    if coord(x,y) then return {x=x,y=y,name=x..","..y} end
    return nil,"Outside the atlas."
  end
  local nick=igoto.nicks and igoto.nicks[text]
  if nick then
    x,y=at(nick.hex)
    if x then return {x=x,y=y,name=nick.name or text,outside=nick.hex} end
    return nil,"Indoor or unlocated bookmark. Use regular goto."
  end
  local exact,partial={},{}
  local area,gx,gy=text:match("^(.+)%s+@(%d+),(%d+)$")
  if area then text=area end
  local function consider(v)
    if area and (v.x~=tonumber(gx) or v.y~=tonumber(gy)) then return end
    local name=v.area:lower()
    if name==text then exact[#exact+1]=v
    elseif name:find(text,1,true) then partial[#partial+1]=v end
  end
  entrances(consider)
  local hits=#exact>0 and exact or partial
  if #hits==1 then return hits[1] end
  if #hits==0 then return nil,"No outdoor nickname or recorded entrance matched." end
  return nil,"Several entrances match.\n"..choices(hits)
end
-- A room event can change the ID table between timer slices. Take a list of
-- keys once and read the current signature when each slice actually runs.
local unindexed
local function indexBatch()
  for i=1,512 do
    local id=table.remove(unindexed)
    if not id then unindexed=nil;return end
    local x,y=at(id)
    if coord(x,y) then R.known[key(x,y)]=id end
  end
end
function R.stopIndex()
  if R.indexTimer then killTimer(R.indexTimer);R.indexTimer=nil end
  unindexed=nil
  R.index,R.known=nil,nil
end
function R.warm()
  local seen=icesus.mapper.idMap.seen
  if R.index==seen then return end
  R.stopIndex()
  R.index,R.known=seen,{}
  unindexed={}
  for id in pairs(seen) do unindexed[#unindexed+1]=id end
  local function resume()
    R.indexTimer=nil
    if not unindexed or icesus.mapper.idMap.seen~=seen then return end
    indexBatch()
    if unindexed then R.indexTimer=tempTimer(0.01,resume) end
  end
  resume()
end
local function exits(k,cache)
  if cache[k] then return cache[k] end
  local s=R.index[R.known[k]]
  if not s then return end
  local list={}
  for cmd,id in (s:match("|Outworld|([^|]*)") or ""):gmatch("([^,=]+)=([%x]+)") do list[cmd]=id end
  cache[k]=list
  return list
end
-- Binary heap ordered by estimated total terrain cost.
local function push(heap,node)
  local i=#heap+1
  while i>1 do
    local j=math.floor(i/2)
    if heap[j].f<=node.f then break end
    heap[i]=heap[j];i=j
  end
  heap[i]=node
end
local function pop(heap)
  local top,last=heap[1],table.remove(heap)
  if #heap>0 then
    local i=1
    while i*2<=#heap do
      local j=i*2
      if heap[j+1] and heap[j+1].f<heap[j].f then j=j+1 end
      if heap[j].f>=last.f then break end
      heap[i]=heap[j];i=j
    end
    heap[i]=last
  end
  return top
end
-- A refusal describes one outgoing edge. Never remove the opposite exit.
local function obstacle(v)
  return v.result=="Blocked" or v.result=="No passage" or v.result=="Locked"
    or v.result=="Closed" or v.result=="Terrain blocked"
end
local function recent()
  local blocked,now={},getEpoch()
  for _,v in ipairs(U.trail.history) do
    if now-v.time<=300 then
      local from=blocked[v.from] or {}
      blocked[v.from]=from
      if obstacle(v) then from[v.cmd]=v.dest or true
      elseif v.kind=="passed" or v.result=="Open" or v.result=="Unlocked" then
        from[v.cmd]=nil
      end
    end
  end
  return blocked
end
function R.plan(room,g,pause,avoid,roadsOnly)
  if not loadAtlas() then return nil,"Terrain file unavailable." end
  if roadsOnly and not roads[tile(g.x,g.y)] then
    return nil,"Destination is off road. Preview without roads to allow open land."
  end
  R.warm()
  while unindexed do
    if pause then pause() else indexBatch() end
  end
  local x,y=tonumber(room.coords[1]),tonumber(room.coords[2])
  local start,goal=key(x,y),key(g.x,g.y)
  R.known[start]=room.id
  local cache={[start]=room.exits or {}}
  local danger=igoto.danger or {}
  local blocked=recent()
  local open,best={{k=start,d=0,f=0}},{[start]=0}
  local count=0
  while #open>0 do
    local n=pop(open)
    if n.k==goal then
      local steps,unknown={},0
      while n.prev do
        steps[#steps+1]=n
        if not n.confirmed then unknown=unknown+1 end
        n=n.prev
      end
      for j=1,math.floor(#steps/2) do
        local m=#steps-j+1
        steps[j],steps[m]=steps[m],steps[j]
      end
      return steps,unknown
    end
    if best[n.k]==n.d then
      count=count+1
      if count>160000 then return nil,"Search limit reached. Try a closer waypoint." end
      if pause and count%900==0 then pause() end
      local i,j=xy(n.k)
      local links=exits(n.k,cache)
      local refusals=blocked[R.known[n.k]]
      local skipped=avoid and avoid[n.k]
      for _,d in ipairs(dirs) do
        local a,b,dir=i+d[1],j+d[2],d[3]
        local id=links and links[dir]
        local denied=refusals and refusals[dir]
        if coord(a,b) and (not links or usable(id)) and not (skipped and skipped[dir])
          and not (denied and (denied==true or not id or denied==id)) then
          local k=key(a,b)
          local t=tile(a,b)
          local c=costs[t]
          local known=R.known[k]
          local confirmed=id and known==id
          if c and (not roadsOnly or roads[t]) and (id or plausible(i,j,a,b,t,k==goal))
            and not (avoid and avoid.tiles[k]) and not danger[id] and not danger[known] and (not id or not known or confirmed)
            and not (id and R.index[id] and not confirmed) then
            local new=n.d+c+(confirmed and 0 or 2)
            if not best[k] or new<best[k] then
              best[k]=new
              push(open,{k=k,prev=n,dir=dir,d=new,confirmed=confirmed,id=id,
                f=new+2*distance(a,b,g)})
            end
          end
        end
      end
    end
  end
  return nil,"No eligible land route found."
end
local function tell(msg) echo("\n[Outworld] "..msg.."\n") end
local function showPath(path)
  A.path,A.signature=path,nil
  if A.key then mapView() end
end
function R.cancel(reason)
  local j=R.job
  R.job=nil
  if j and j.timer then killTimer(j.timer) end
  if A.path then showPath(nil) end
  if j and reason then tell(reason) end
end
local function later(j,delay,fn)
  if j.timer then killTimer(j.timer) end
  j.generation=(j.generation or 0)+1
  local generation=j.generation
  j.timer=tempTimer(delay,function()
    if R.job~=j or generation~=j.generation then return end
    j.timer=nil
    fn(j)
  end)
end
local function surface()
  local r=gmcp and gmcp.Room and gmcp.Room.Info
  local x,y=live()
  if x and usable(r.id) and type(r.exits)=="table" then return r,key(x,y) end
end
function R.combatStatus(s)
  local j=R.job
  if j and not j.preview and s and (s.state=="combat" or
    (type(s.enemies)=="table" and next(s.enemies)) or
    (type(s.enemy)=="string" and s.enemy:find("%S"))) then
    R.cancel("Combat reported. Travel stopped.")
    return true
  end
end
local function ready()
  local c=gmcp.Char or {}
  local v=c.Vitals or {}
  local ep,maximum=tonumber(v.moves),tonumber(v.maxmoves or (c.Maxstats or {}).maxmoves)
  if not ep or not maximum or maximum<=0 or ep<=maximum*(igoto.pauseEP or 0.05) then
    return false,"Endurance low or unavailable. Rest and run goto ow again."
  end
  if (c.Status or {}).state~="idle" then return false,"Wait until idle before travelling." end
  if igoto.walk and igoto.walk.active then return false,"Regular goto is running." end
  return true
end
local planJourney
local function detour(j,why)
  local step=j.steps[j.pos]
  if not step then return R.cancel("Area entrance blocked. Stopped outside.") end
  if j.replans>=4 then return R.cancel("Four detours attempted. Stopped.") end
  local skip=j.avoid[j.k] or {}
  if skip[step.dir] then return R.cancel("Repeated blockage. Stopped.") end
  skip[step.dir]=true
  j.avoid[j.k]=skip
  if why=="Terrain blocked" then j.avoid.tiles[step.k]=true end
  j.replans=j.replans+1
  j.expected,j.attempt=nil,nil
  showPath(nil)
  tell(why.." ("..step.dir.."). Looking for a detour "..j.replans.."/4.")
  -- Allow late Room.Info packets and stop commands to cancel the retry.
  later(j,0.35,function()
    local r,k=surface()
    if not r or r.id~=j.here or k~=j.k then return R.cancel("Position changed. Stopped.") end
    local ok,msg=ready()
    if not ok then return R.cancel(msg) end
    planJourney(j,r)
  end)
end
function R.failure(observation)
  local j=R.job
  if not j or j.preview or j.attempt~=observation or not j.expected or observation.verb
    or observation.dest~=j.expected or observation.from~=j.here then return end
  if observation.kind=="temporary" then return R.cancel("Exhausted. Rest before travelling.") end
  local step=j.steps[j.pos]
  if not step then return R.cancel("Entrance refused. Stopped outside.") end
  if observation.cmd~=step.dir then return end
  if obstacle(observation) or observation.result=="Terrain change" or observation.result=="Road ends" then
    detour(j,observation.result)
  end
end
local function advance(j)
  if R.combatStatus((gmcp.Char or {}).Status) then return end
  if igoto.walk and igoto.walk.active then return R.cancel("Regular goto is running.") end
  local r,k=surface()
  if not r or r.id~=j.here or k~=j.k then return R.cancel("Position changed. Stopped.") end
  local g=j.goal
  local step=j.steps[j.pos]
  local cmd,id
  if step then
    cmd=step.dir
    id=r.exits[cmd]
    local expected=(step.k==key(g.x,g.y) and g.outside) or R.known[step.k] or step.id
    if not usable(id) then return detour(j,"Exit unavailable") end
    if id==r.id or (expected and expected~=id)
      or (not expected and R.index[id]) then
      return R.cancel("Exit "..cmd.." missing or changed. Stopped before moving.")
    end
  else
    if k~=key(g.x,g.y) or (g.outside and r.id~=g.outside) then
      return R.cancel("Destination no longer matches the map.")
    end
    if not g.cmd then return R.cancel("Arrived at "..g.name..".") end
    cmd,id=g.cmd,g.inside
    if not cmd:match("^[%a][%a '%-]*$") or r.exits[cmd]~=id or not usable(id) then
      return R.cancel("Entrance changed or missing. Stopped outside.")
    end
  end
  if (igoto.danger or {})[id] then return R.cancel("Danger flag ahead. Stopped.") end
  if j.rooms%20==0 or not step or j.pos==1 then
    local ok,why=ready()
    if not ok then return R.cancel(why) end
  end
  if step then j.moves=j.moves+1 end
  j.expected,j.sending,j.attempt=id,cmd,nil
  later(j,igoto.STEP_TIMEOUT or 3,function() R.cancel("No movement confirmation. Stopped.") end)
  send(cmd,false)
  j.sending=nil
end
function R.arrived()
  local j=R.job
  if not j then
    local room,k=surface()
    if room and R.index and R.index[room.id] then R.known[k]=room.id end
    return
  end
  local r,k=surface()
  local packet=gmcp.Room and gmcp.Room.Info
  if r and r.id==j.here and k==j.k then return end
  if not j.expected or not packet or packet.id~=j.expected then
    return R.cancel("Position changed outside the route. Stopped.")
  end
  local step=j.steps[j.pos]
  if not step then
    if not r and packet.area==j.goal.area then return R.cancel("Entered "..j.goal.area..".") end
    return R.cancel("Entry destination differs from the record. Stopped.")
  end
  if not r or k~=step.k then return R.cancel("Unexpected coordinates. Stopped.") end
  R.known[k]=r.id
  j.pos,j.here,j.k,j.expected,j.attempt=j.pos+1,r.id,k,nil,nil
  A.path[k]=nil
  j.rooms=j.rooms+1
  -- Yield to other GMCP handlers. Keep a settling pause only at checkpoints.
  later(j,j.rooms%20==0 and 0.18 or 0,advance)
end
local travelWarning="Warning! Mixing irun and gt ow can send two moves.\nWait for irun to pause or use irun stop before gt ow."
local function launch(text,preview)
  local dest=text:match("^roads%s+(.+)$")
  if dest then text=dest end
  if text=="" then
    local usage="goto plan or goto ow followed by an area, nickname or x,y."
    return tell(preview and usage or usage.."\n"..travelWarning)
  end
  if R.job and not R.job.preview then return tell("Use goto stop before changing routes.") end
  if igoto.walk and igoto.walk.active then
    if not preview and icesusRuns and icesusRuns.isTravelling and icesusRuns.isTravelling() then
      return tell(travelWarning)
    end
    return tell("Stop regular goto first.")
  end
  R.cancel()
  local room,k=surface()
  if not room then return tell("Start outdoors with live GMCP coordinates.") end
  local goal,msg=R.resolve(text)
  if not goal then return tell(msg) end
  if goal.inside and (igoto.danger or {})[goal.inside] then return tell("Entrance destination is marked dangerous.") end
  local j={goal=goal,preview=preview,here=room.id,k=k,avoid={tiles={}},replans=0,moves=0}
  j.roadsOnly,j.rooms=dest~=nil,0
  R.job=j
  planJourney(j,room)
end
planJourney=function(j,room)
  local goal,preview=j.goal,j.preview
  j.pos=1
  local task=coroutine.create(function() return R.plan(room,goal,coroutine.yield,j.avoid,j.roadsOnly) end)
  local function resume()
    local started=U.performance.start()
    local ok,result,unknown=coroutine.resume(task)
    U.performance.finish("outdoor",started)
    if not ok then return R.cancel("Planning failed: "..tostring(result)) end
    if coroutine.status(task)~="dead" then return later(j,0.01,resume) end
    if not result then return R.cancel(unknown) end
    local path={}
    for _,step in ipairs(result) do path[step.k]=true end
    j.steps=result
    showPath(path)
    tell(string.format("%s %s at %d,%d | %d steps | %d unconfirmed%s",
      (j.roadsOnly and "[roads] " or "")..(preview and "Preview" or "Going to"),goal.name,goal.x,goal.y,#result,unknown,
      goal.cmd and " | entry after verification" or ""))
    if preview then return end
    if j.moves+#result>(igoto.MAX_STEPS or 500) then return R.cancel("Route too long. Choose a nearer waypoint.") end
    advance(j)
  end
  resume()
end
function R.unhook()
  R.cancel()
  if R.owner and R.owner.cmd==R.wrapper then R.owner.cmd=R.original end
  R.owner=nil
end
function R.hook()
  if not igoto or type(igoto.cmd)~="function" then
    if R.owner then R.unhook() end
    return
  end
  if R.owner==igoto and igoto.cmd==R.wrapper then return end
  R.unhook()
  local original=igoto.cmd
  R.owner,R.original=igoto,original
  R.wrapper=function(raw)
    local arg=(raw or ""):match("^%s*(.-)%s*$")
    local mode,rest=arg:lower():match("^(%S+)%s*(.-)$")
    if mode=="list" then return tell(search(rest)) end
    if mode=="treasure" then
      if rest=="" then return launch("treasure",false) end
      return U.treasure.command(rest)
    end
    if mode=="ow" or mode=="plan" then return launch(rest,mode=="plan") end
    if arg:lower()=="stop" then R.cancel("Stopped.") end
    if mode=="help" or not mode then
      tell("la paper solves a map. gt treasure show | map | retry | clear. gt plan treasure previews. gt treasure travels.")
      tell("gt list [text] finds outdoor destinations. gt plan [roads] <#N | area | nickname | x,y> previews. gt ow travels. Area names include entry. gt stop cancels.")
      tell(travelWarning)
    elseif R.job then
      if not R.job.preview then return tell("Use goto stop before changing routes.") end
      R.cancel()
    end
    return original(raw)
  end
  igoto.cmd=R.wrapper
end
R.hook()

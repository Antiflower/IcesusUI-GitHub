-- Adapted from Run Anywhere. Match the drawing in server coordinates.
do
  local Q={}
  U.treasure=Q
  local file=getMudletHomeDir and getMudletHomeDir().."/IcesusUI-treasure.txt"
  local function target(x,y)
    if coord(x,y) then return {name="Treasure",x=x,y=y} end
  end
  if file then
    local f=io.open(file,"r")
    if f then
      local x,y=f:read("*n","*n")
      f:close()
      A.treasure=target(x,y)
    end
  end
  local function mark(v)
    A.treasure,A.signature=v,nil
    if A.key then mapView() end
    if not file then return end
    local f=io.open(file,"w")
    if f then
      local ok=f:write(v and (v.x.." "..v.y) or "")
      if f:close() and ok then return end
    end
    tell("Could not save the treasure change to this profile.")
  end
  local angles={east=0,northeast=45,north=90,northwest=135,west=180,
    southwest=225,south=270,southeast=315}
  local function hintFilter(hint)
    local dir,town=(hint or ""):lower():match("it is (%a+) of (.-) which is the nearest town")
    if not angles[dir] then return end
    local places={}
    entrances(function(v)
      local n=v.area:lower()
      if n==town or n:sub(-#town-1)==" "..town then places[#places+1]=v end
    end)
    if #places==0 then return end
    return function(x,y)
      for _,p in ipairs(places) do
        local angle=math.deg(math.atan2(p.y-y,x-p.x))
        if math.abs((angle-angles[dir]+180)%360-180)<=45 then return true end
      end
      return false
    end
  end
  function Q.solve(lines,hint,pause)
    local runs,anchor,x,y,count={},nil,nil,nil,0
    for j,row in ipairs(lines) do
      if #row>160 then return nil,"Drawing too wide." end
      for i in row:gmatch("()X") do
        if x then return nil,"Multiple X marks." end
        x,y=i,j
      end
      for i,s in row:gmatch("()([^ X]+)") do
        local v={i=i,j=j,s=s}
        runs[#runs+1]=v
        count=count+#s
        if not anchor or #s>#anchor.s then anchor=v end
      end
    end
    if not x or count<20 then return nil,"Incomplete drawing. Examine the paper again." end
    if not loadAtlas() then return nil,"Terrain unavailable." end
    local filter=hintFilter(hint)
    local total,consistent,checks=0,0,0
    local last,preferred
    for row,line in ipairs(A.rows) do
      local pos=1
      while true do
        local col=line:find(anchor.s,pos,true)
        if not col then break end
        pos=col+1
        local dx,dy=col-anchor.i,row-anchor.j
        local tx,ty=dx+x-1,dy+y-1
        local ok=coord(tx,ty)
        for _,run in ipairs(runs) do
          local r,i=A.rows[dy+run.j],dx+run.i
          if not r or i<1 or r:sub(i,i+#run.s-1)~=run.s then ok=false;break end
        end
        if ok then
          total=total+1
          last=target(tx,ty)
          if not filter or filter(tx,ty) then
            preferred,consistent=last,consistent+1
            if consistent>1 then return nil,"Several locations match. No marker placed." end
          end
        end
        checks=checks+1
        if pause and checks%1500==0 then pause() end
      end
      if pause and row%200==0 then pause() end
    end
    if total==0 then return nil,"No exact terrain match." end
    if consistent==1 then return preferred end
    if total==1 then return last,"The town clue disagrees with the terrain match." end
    return nil,"Ambiguous map. No marker placed."
  end
  local function show()
    local v=A.treasure
    if not v then return tell("No solved location. Examine a paper with la paper.") end
    local x,y=live()
    local dist=x and string.format(" | %.1f tiles straight-line",math.sqrt((v.x-x)^2+(v.y-y)^2)) or ""
    tell("X Treasure "..v.x..", "..v.y..dist..". gt treasure map to view, gt plan treasure to preview.")
  end
  local function cancel()
    if Q.timer then killTimer(Q.timer) end
    if Q.lines then killTrigger(Q.lines) end
    Q.lines,Q.timer,Q.task=nil,nil,nil
  end
  local function solve()
    cancel()
    local task=coroutine.create(function() return Q.solve(Q.last,Q.hint,coroutine.yield) end)
    Q.task=task
    local function resume()
      if Q.task~=task then return end
      local ok,v,msg=coroutine.resume(task)
      if not ok then Q.task=nil;return tell("Treasure search failed: "..tostring(v)) end
      if coroutine.status(task)~="dead" then Q.timer=tempTimer(0,resume);return end
      Q.timer,Q.task=nil,nil
      mark(v)
      if msg then tell(msg) end
      if v then show() end
    end
    resume()
  end
  Q.trigger=tempRegexTrigger("tantalizing 'X' in the center",function()
    cancel()
    if R.job and R.job.goal==A.treasure then R.cancel("Reading a new map.") end
    if A.treasure then mark(nil) end
    Q.last,Q.hint={},nil
    local rows=Q.last
    local function finish()
      if rows==Q.last and Q.lines then solve() end
    end
    Q.lines=tempLineTrigger(1,32,function()
      local s=getCurrentLine()
      if s:find("which is the nearest town",1,true) then Q.hint=s;return finish() end
      if #rows>=30 or not s:match("^[ X%^~%-|/\\%+=#%*%?%.\"_adDeEfFgGhHiImMpPrRsStTVwWzZcl]+$") then return finish() end
      rows[#rows+1]=s
    end)
    Q.timer=tempTimer(3,finish)
  end)
  function Q.command(arg)
    if arg=="clear" then
      cancel()
      if R.job and R.job.goal==A.treasure then R.cancel() end
      mark(nil)
      return tell("Treasure cleared.")
    elseif arg=="retry" then
      if not Q.last or Q.lines then return tell("Read a complete map first.") end
      return solve()
    elseif arg=="show" then return show()
    elseif arg=="map" then
      if not A.treasure then return show() end
      S.action("treasure")
      return tell("X marks the treasure. Use iui center to return to your position.")
    end
    tell("Use gt treasure show | map | clear | retry.")
  end
  function Q.stop()
    cancel()
    killTrigger(Q.trigger)
  end
end

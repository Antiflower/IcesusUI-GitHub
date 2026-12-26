-- The original .dat and id map are the baseline. Each changed room has one
-- current row, including its directed exits. Restore identities before links.
do
  local live={pending={},tiles={},symbols={},reverse={},original={}}
  U.liveMap=live
  local path
  local sql,json
  local db,mapper,index
  -- A separately installed older core still uses plain XYZ tables and string keys.
  local legacy={
    pack=function(x,y,z) return {x,y,z} end,
    xyz=function(p) return p[1],p[2],p[3] end,
    set=function(_,area,cells,x,y,z,value) cells[x..","..y..","..z]=value or nil end
  }
  local coords
  local statements={}
  local perf=U.performance
  local function check(code)
    if code~=sql.OK and code~=sql.DONE then error(db:errmsg()) end
  end
  local function exec(statement)
    check(db:exec(statement))
  end
  local function transaction(write)
    exec("BEGIN IMMEDIATE")
    local ok,err=pcall(function()
      write()
      exec("COMMIT")
    end)
    if not ok then db:exec("ROLLBACK"); error(err) end
  end
  local function prepared(query)
    if not statements[query] then statements[query]=assert(db:prepare(query),db:errmsg()) end
    return statements[query]
  end
  local function insert(query,rows)
    if not next(rows) then return end
    local stmt=prepared(query)
    local ok,err=pcall(function()
      for k,v in pairs(rows) do
        check(stmt:bind_values(k,v))
        check(stmt:step())
        check(stmt:reset())
      end
    end)
    stmt:reset()
    if not ok then error(err) end
  end
  local function baseline()
    local parts={}
    for _,file in ipairs({"Icesus.map.dat","Icesus.idmap.lua"}) do
      local a=lfs.attributes(getMudletHomeDir().."/"..file)
      parts[#parts+1]=a and (a.size.."/"..a.modification) or "-"
    end
    return table.concat(parts,",")
  end
  local function initialVisits()
    local out=index.areaToInt.Outworld
    for hex,id in pairs(index.idToRoom) do
      local sig=index.seen[hex]
      local x,y
      if sig then
        x,y=sig:match("^[^|]*|Outworld|[^|]*|(%d+),(%d+),0|")
      elseif out and roomExists(id) and getRoomArea(id)==out then
        -- The core can invalidate a signature when a neighbour changes.
        -- Pre-created neighbours have no server name or outgoing exits.
        local p=index.placed[hex]
        if p and (getRoomName(id) or "")~="" and next(getRoomExits(id) or {}) then
          local px,py,pz=coords.xyz(p)
          if pz==0 then x,y=px,-py end
        end
      end
      local key=A.tileKey(tonumber(x),tonumber(y))
      if key then live.tiles[key]=1 end
    end
  end
  local function openDatabase()
    sql=require("lsqlite3")
    json=require("yajl")
    path=getMudletHomeDir().."/IcesusUI-map.sqlite3"
    db=assert(sql.open(path))
    db:busy_timeout(8)
    exec("PRAGMA synchronous=FULL")
    exec([[CREATE TABLE IF NOT EXISTS source (id INTEGER PRIMARY KEY, stamp TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS migrations (name TEXT PRIMARY KEY);
      CREATE TABLE IF NOT EXISTS rooms (hex TEXT PRIMARY KEY, data TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS symbols (id INTEGER PRIMARY KEY, original TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS visits (tile INTEGER PRIMARY KEY, explored INTEGER NOT NULL);]])
    local stamp
    for row in db:nrows("SELECT stamp FROM source WHERE id=1") do stamp=row.stamp end
    if stamp then
      assert(stamp==baseline(),"Map baseline changed. Keeping the existing live database separate.")
    else
      initialVisits()
      transaction(function()
        insert("INSERT INTO source VALUES(?,?)",{[1]=baseline()})
        insert("INSERT OR IGNORE INTO visits VALUES(?,?)",live.tiles)
      end)
      live.tiles={}
    end
    for row in db:nrows("SELECT tile FROM visits") do A.visit(row.tile) end
    if icesusAscii then
      for row in db:nrows("SELECT id,original FROM symbols") do icesusAscii.original[row.id]=row.original end
    end
  end

  local function snapshot(hex)
    local id=index.idToRoom[hex]
    if not id then return {removed=true} end
    assert(roomExists(id),"Room unavailable: "..id)
    local area=getRoomArea(id)
    return {id=id,area=area>0 and getRoomAreaName(area) or "",name=getRoomName(id) or "",
      pos={getRoomCoordinates(id)},placed=index.placed[hex]~=nil,sig=index.seen[hex],
      env=getRoomEnv(id),symbol=icesusAscii and icesusAscii.original[id] or getRoomChar(id),weight=getRoomWeight(id),
      exits=getRoomExits(id) or {},special=getSpecialExitsSwap(id) or {},stubs=getExitStubs1(id) or {}}
  end
  local function restoreRoom(hex,r,areas)
    local id=r.id
    if not roomExists(id) then assert(addRoom(id),"Cannot restore room "..id) end
    index.idToRoom[hex]=id
    index.next_id=math.max(index.next_id,id+1)
    index.seen[hex]=r.sig
    index.placed[hex]=r.placed and coords.pack(unpack(r.pos)) or nil
    local area=-1
    if r.area~="" then
      area=areas[r.area] or addAreaName(r.area)
      assert(area and area>0,"Cannot restore area "..r.area)
      areas[r.area],index.areaToInt[r.area]=area,area
      if r.area=="Outworld" and not index.gridmoded[area] then
        setGridMode(area,true)
        index.gridmoded[area]=true
      end
    end
    if getRoomArea(id)~=area then setRoomArea(id,area) end
    if getRoomName(id)~=r.name then setRoomName(id,r.name) end
    local x,y,z=getRoomCoordinates(id)
    if x~=r.pos[1] or y~=r.pos[2] or z~=r.pos[3] then setRoomCoordinates(id,unpack(r.pos)) end
    if r.env and getRoomEnv(id)~=r.env then setRoomEnv(id,r.env) end
    if r.symbol and getRoomChar(id)~=r.symbol then setRoomChar(id,r.symbol) end
    if r.weight and getRoomWeight(id)~=r.weight then setRoomWeight(id,r.weight) end
  end
  local function restoreLinks(r)
    local id=r.id
    local exits=getRoomExits(id) or {}
    local special=getSpecialExitsSwap(id) or {}
    for dir in pairs(exits) do
      if not r.exits[dir] then setExit(id,-1,dir) end
    end
    local wanted={}
    for _,dir in ipairs(r.stubs) do wanted[dir]=true end
    for _,dir in pairs(getExitStubs1(id) or {}) do
      if wanted[dir] then wanted[dir]=nil else setExitStub(id,dir,false) end
    end
    for dir in pairs(wanted) do setExitStub(id,dir,true) end
    for dir,dest in pairs(r.exits) do
      if exits[dir]~=dest then assert(setExit(id,dest,dir),"Cannot restore exit "..dir) end
    end
    for cmd,dest in pairs(special) do
      if r.special[cmd]~=dest then removeSpecialExit(id,cmd) end
    end
    for cmd,dest in pairs(r.special) do
      if special[cmd]~=dest then addSpecialExit(id,dest,cmd) end
    end
  end
  local function restore()
    local areas=getAreaTable()
    local rows={}
    local vacated={}
    local function invalidate(p)
      if not p then return end
      local x,y,z=coords.xyz(p)
      vacated[x]=vacated[x] or {}
      vacated[x][y]=vacated[x][y] or {}
      vacated[x][y][z]=true
    end
    live.roomCount=0
    for hex,id in pairs(index.idToRoom) do
      live.reverse[id]=hex
      live.roomCount=live.roomCount+1
    end
    for row in db:nrows("SELECT hex,data FROM rooms") do
      local r=json.to_value(row.data)
      if r.removed then
        local id=index.idToRoom[row.hex]
        if id then
          live.reverse[id]=nil
          live.roomCount=live.roomCount-1
          invalidate(index.placed[row.hex])
        end
        index.idToRoom[row.hex],index.seen[row.hex],index.placed[row.hex]=nil,nil,nil
      else
        assert(not live.reverse[r.id] or live.reverse[r.id]==row.hex,"Conflicting room identity")
        if not index.idToRoom[row.hex] then live.roomCount=live.roomCount+1 end
        local old=index.placed[row.hex]
        if old then
          local x,y,z=coords.xyz(old)
          if not r.placed or x~=r.pos[1] or y~=r.pos[2] or z~=r.pos[3]
            or not index.seen[row.hex] or not index.seen[row.hex]:find("|"..r.area.."|",1,true) then
            invalidate(old)
          end
        end
        live.reverse[r.id]=row.hex
        rows[row.hex]=r
      end
    end
    -- A pre-placed neighbour may have no saved area. Recheck only positions
    -- affected by a change, including other rooms sharing those coordinates.
    if next(vacated) then
      for x,ys in pairs(vacated) do
        for y,zs in pairs(ys) do
          for z in pairs(zs) do
            for area,cells in pairs(index.areaCoords) do coords.set(index,area,cells,x,y,z,false) end
          end
        end
      end
      for hex,p in pairs(index.placed) do
        local x,y,z=coords.xyz(p)
        local ys=vacated[x]
        if ys and ys[y] and ys[y][z] and not rows[hex] then
          local id=index.idToRoom[hex]
          if id and roomExists(id) then
            local area=getRoomArea(id)
            index.areaCoords[area]=index.areaCoords[area] or {}
            coords.set(index,area,index.areaCoords[area],x,y,z,true)
          end
        end
      end
    end
    for hex,r in pairs(rows) do
      restoreRoom(hex,r,areas)
      if r.placed then
        local area=getRoomArea(r.id)
        index.areaCoords[area]=index.areaCoords[area] or {}
        coords.set(index,area,index.areaCoords[area],r.pos[1],r.pos[2],r.pos[3],true)
      end
    end
    for _,r in pairs(rows) do restoreLinks(r) end
  end

  local function report(err)
    if not live.error then cecho("\n<red>[IcesusUI] Map storage error: "..tostring(err).."<reset>\n") end
    live.error=tostring(err)
  end
  local function status()
    local h=icesus.hud
    if not h or not h.mapSaveBadge or not h.mapModeBtn then return end
    local off=icesus.settings and icesus.settings.mapperEnabled==false
    local label=live.error and "Write failed" or off and "Mapping off" or "Map live"
    local colour=live.error and "#ff7878" or off and "#d9ad69" or "#79debb"
    h.mapSaveBadge:echo("<center><span style='color:"..colour.."'>"..label.."</span></center>")
    h.mapModeBtn:echo("<center>"..A.visitCount.." seen</center>")
    if live.hud~=h then
      live.hud=h
      local function details() S.action("data") end
      h.mapSaveBadge:setClickCallback(details)
      h.mapModeBtn:setClickCallback(details)
      h.mapSaveBadge:setToolTip("Live room and exit storage. Click for map data.")
      h.mapModeBtn:setToolTip("Outworld squares explored. Grey terrain is unvisited.")
    end
  end
  -- Lua tables and exit lists can be enumerated in a different order after a reload.
  local function equal(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
  end
  local function changedSnapshot(hex)
    local row=snapshot(hex)
    local stmt=prepared("SELECT data FROM rooms WHERE hex=?")
    check(stmt:bind_values(hex))
    local code=stmt:step()
    local data=code==sql.ROW and stmt:get_value(0)
    stmt:reset()
    if code~=sql.ROW then check(code) end
    if data then
      local previous=json.to_value(data)
      if previous.stubs and row.stubs then
        table.sort(previous.stubs)
        table.sort(row.stubs)
      end
      if equal(previous,row) then perf.add("skipped");return end
    end
    return json.to_string(row)
  end
  local function flush()
    if not live.ready or not (next(live.pending) or next(live.tiles) or next(live.symbols)) then return end
    local ok,err=pcall(function()
      local rows={}
      for hex in pairs(live.pending) do rows[hex]=changedSnapshot(hex) end
      if not (next(rows) or next(live.tiles) or next(live.symbols)) then return end
      local started=perf.start()
      local before=db:total_changes()
      transaction(function()
        insert("INSERT OR REPLACE INTO rooms VALUES(?,?)",rows)
        insert("INSERT OR IGNORE INTO visits VALUES(?,?)",live.tiles)
        insert("INSERT OR IGNORE INTO symbols VALUES(?,?)",live.symbols)
      end)
      perf.add("writes",db:total_changes()-before)
      perf.finish("db",started)
    end)
    if ok then
      live.pending,live.tiles,live.symbols,live.error={},{},{},nil
      mapper.dirty,mapper.dirtyCount,mapper.dirtySince=false,0,nil
    else
      perf.add("failures")
      report(err)
      if not live.retry then live.retry=tempTimer(5,function() live.retry=nil;flush() end) end
    end
    status()
  end
  live.flush=flush
  function live.visit(key)
    live.tiles[key]=1
    if not live.processing then flush() end
  end
  local function track(hex)
    if type(hex)~="string" or hex=="" or hex=="0" then return end
    local id=index.idToRoom[hex]
    if id then
      if not live.reverse[id] then live.roomCount=live.roomCount+1 end
      live.reverse[id]=hex
    elseif live.known==hex then
      live.reverse[live.previousId]=nil
      live.roomCount=live.roomCount-1
    end
    if id or live.known==hex then live.pending[hex]=true end
  end
  function live.changed(ids)
    if not live.ready then return end
    for id in pairs(ids) do track(live.reverse[id]) end
    if not live.processing then flush() end
  end
  local function processRoom(r)
    local before={}
    for _,dest in pairs(r.exits or {}) do
      if type(dest)=="string" and dest~="0" then
        before[dest]={index.idToRoom[dest],index.placed[dest],index.seen[dest]}
      end
    end
    live.previousId=index.idToRoom[r.id]
    live.known=live.previousId and r.id
    live.original.onRoomInfo(r)
    if mapper.dirty then
      track(r.id)
      local weights={[r.id]=index.idToRoom[r.id]}
      for dest,old in pairs(before) do
        if old[1]~=index.idToRoom[dest] or old[2]~=index.placed[dest] or old[3]~=index.seen[dest] then
          track(dest)
          weights[dest]=index.idToRoom[dest]
        end
      end
      if igoto and igoto.refreshWeights then igoto.refreshWeights(weights) end
    end
    if icesus.settings.outworldMode~="off" then A.record(r) end
  end
  local function arrive(r)
    if not live.ready or type(r)~="table" or not r.id or icesus.settings.mapperEnabled==false then
      return live.original.onRoomInfo(r)
    end
    local started=perf.start()
    live.processing=true
    local ok,err=pcall(processRoom,r)
    live.processing,live.known,live.previousId=false,nil,nil
    if not ok then error(err) end
    flush()
    perf.finish("room",started)
  end
  local function position(id)
    if mapper.readPosition then return mapper.readPosition(id) end
    local x,y,z=getRoomCoordinates(id)
    if x and y and z then return {x,y,z} end
  end
  local function sync(area,overrides)
    local started=perf.start()
    local positions,cells={},{}
    for k,v in pairs(assert(getAreaRooms(area),"Area unavailable")) do
      local id=type(v)=="number" and v or k
      assert(getRoomArea(id)==area,"Area changed during layout")
      local p=overrides and overrides[id] or position(id)
      assert(p,"Missing position for room "..id)
      positions[id]=coords.pack(p[1],p[2],p[3])
      coords.set(index,area,cells,p[1],p[2],p[3],true)
      perf.add("indexed")
    end
    for id in pairs(overrides or {}) do assert(positions[id],"Target outside area") end
    perf.finish("sync",started)
    return function()
      for id,p in pairs(positions) do
        local hex=live.reverse[id]
        if hex then index.placed[hex]=p end
      end
      index.areaCoords[area]=cells
      if overrides then live.changed(overrides) end
    end
  end
  local function info()
    flush()
    echo("\n[IcesusUI] "..(live.error or "Live map storage is active. Rooms and exits are recorded as they change.").."\n")
  end
  local added={}
  local function replace(name,fn)
    if mapper[name]==nil then added[name]=true else live.original[name]=mapper[name] end
    mapper[name]=fn
  end
  -- Existing profiles need one weight pass. New rooms use processRoom directly.
  local queue
  local function weightBatch(drain)
    live.weightTimer=nil
    if not live.ready or not queue then return end
    if not (igoto and igoto.refreshWeights) then return end
    if not live.error then
      local rooms={}
      for i=1,384 do
        local hex=table.remove(queue)
        if not hex then break end
        rooms[hex]=index.idToRoom[hex]
      end
      igoto.refreshWeights(rooms)
      if #queue==0 and not live.error then
        local ok=pcall(exec,"INSERT OR IGNORE INTO migrations VALUES('weights-v1')")
        if ok then queue=nil;live.weightState="Ready";return end
      end
    end
    if not drain then live.weightTimer=tempTimer(live.error and 5 or 0.02,weightBatch) end
  end
  function live.startWeights()
    if not live.ready or live.weightState then return end
    for row in db:nrows("SELECT name FROM migrations WHERE name='weights-v1'") do
      live.weightState="Ready"
    end
    if live.weightState then return end
    if not (igoto and igoto.refreshWeights) then return end
    live.weightState="Indexing"
    queue={}
    for hex in pairs(index.idToRoom) do queue[#queue+1]=hex end
    live.weightTimer=tempTimer(0.02,weightBatch)
  end
  function live.finishWeights()
    if not queue then return end
    if live.weightTimer then killTimer(live.weightTimer);live.weightTimer=nil end
    while queue and #queue>0 and not live.error do weightBatch(true) end
    if queue then live.weightTimer=tempTimer(1,weightBatch) end
  end
  local function close()
    R.stopIndex()
    if live.retry then killTimer(live.retry);live.retry=nil end
    if live.weightTimer then killTimer(live.weightTimer);live.weightTimer=nil end
    queue,live.weightState=nil,nil
    for query,stmt in pairs(statements) do stmt:finalize();statements[query]=nil end
    if db then db:close();db=nil end
    live.ready=false
  end
  local function activate()
    if not mapper.booted or not mapper.idMap or live.ready then return end
    local started=perf.start()
    index=mapper.idMap
    index.seen=index.seen or {}
    local ok,err=pcall(function()
      if mapper.dirty and not lfs.attributes(getMudletHomeDir().."/IcesusUI-map.sqlite3") then
        mapper.flushSave(true)
        assert(not mapper.dirty,"Existing changes could not be saved before migration")
      end
      openDatabase()
      restore()
    end)
    if not ok then close();report(err);return end
    if mapper.saveTimer then killTimer(mapper.saveTimer);mapper.saveTimer=nil end
    live.ready=true
    live.error=nil
    replace("onRoomInfo",arrive)
    replace("preparePositionSync",sync)
    replace("refreshSaveUI",status)
    replace("noteDirty",function()
      if live.processing then mapper.dirty=true else flush() end
    end)
    replace("flushSave",flush)
    for _,name in ipairs({"saveCommand","autosaveCommand","toggleSaveMode","setSaveMode","saveTimingCommand"}) do
      replace(name,info)
    end
    status()
    if icesusAscii then icesusAscii.refresh() end
    local room=gmcp and gmcp.Room and gmcp.Room.Info
    if room and room.id then arrive(room) end
    R.warm()
    live.startWeights()
    perf.finish("startup",started)
  end
  function live.stop()
    if not mapper then return end
    flush()
    close()
    for name in pairs(added) do mapper[name]=nil end
    for name,fn in pairs(live.original) do mapper[name]=fn end
    if mapper.booted and not mapper.saveTimer then mapper.startSaveTimer() end
    if live.hud then
      live.hud.mapSaveBadge:setClickCallback(function() mapper.saveCommand() end)
      live.hud.mapModeBtn:setClickCallback(function() mapper.toggleSaveMode() end)
      mapper.refreshSaveUI()
    end
  end
  local function switchMap(fn,...)
    flush()
    if live.error then return info() end
    local previous=mapper.idMap
    fn(...)
    if previous==mapper.idMap or not live.ready then return end
    close()
    local archived=path.."."..os.time()..".bak"
    local ok,err=os.rename(path,archived)
    if not ok then report(err);return end
    A.visited,A.visitCount,A.key={},0,nil
    live.reverse={}
    index=mapper.idMap
    live.roomCount=0
    for hex,id in pairs(index.idToRoom) do live.reverse[id]=hex;live.roomCount=live.roomCount+1 end
    local opened,failure=pcall(openDatabase)
    if not opened then close();report(failure);return end
    live.ready=true
    R.warm()
    live.startWeights()
    status()
  end
  local function attach()
    if mapper or not (icesus and icesus.mapper and icesus.mapper.install) then return end
    mapper=icesus.mapper
    coords=mapper.coordinates or legacy
    replace("install",function()
      live.original.install()
      activate()
      if live.ready and mapper.saveTimer then killTimer(mapper.saveTimer);mapper.saveTimer=nil end
    end)
    replace("reset",function(...) return switchMap(live.original.reset,...) end)
    replace("restoreCommand",function(...) return switchMap(live.original.restoreCommand,...) end)
    activate()
  end
  on("sysLoadEvent",attach)
  on("sysInstallPackage",attach)
  on("sysExitEvent",function() flush();close() end)
  attach()
end

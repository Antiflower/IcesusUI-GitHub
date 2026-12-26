-- Bounded counters: no samples retained, no profiling timer.
do
  local perf={times={},totals={}}
  U.performance=perf
  perf.start=getEpoch or os.clock
  function perf.finish(name,start)
    local ms=math.max(0,(perf.start()-start)*1000)
    local t=perf.times[name] or {n=0,total=0,peak=0}
    t.n,t.total,t.peak=t.n+1,t.total+ms,math.max(t.peak,ms)
    perf.times[name]=t
  end
  function perf.add(name,n)
    perf.totals[name]=(perf.totals[name] or 0)+(n or 1)
  end
  local function line(label,value)
    cecho(string.format("  <light_steel_blue>%-23s<reset> %s\n",label,value))
  end
  local function timing(name,label)
    local v=perf.times[name]
    if not v then return line(label,"No samples yet") end
    line(label,string.format("%d calls   %.2f ms avg   %.2f ms peak",v.n,v.total/v.n,v.peak))
  end
  local function total(name,label)
    line(label,perf.totals[name] or 0)
  end
  local pages={{"","Overview"},{"map","Map"},{"db","Database"},{"routes","Routes"},{"memory","Memory"},{"reset","Reset stats"}}
  function perf.show(query)
    local tab=(query or ""):lower():match("^%s*(.-)%s*$")
    if tab=="reset" then
      perf.times,perf.totals={},{}
      echo("\n[IcesusUI] Performance counters reset.\n")
      tab=""
    end
    local live=U.liveMap or {}
    local atlas=U.sidebar.atlas
    local idMap=icesus.mapper and icesus.mapper.idMap
    cecho("\n<orange>IcesusUI performance<reset>  <light_steel_blue>Since load or last reset<reset>\n")
    for _,page in ipairs(pages) do
      local key,label=unpack(page)
      cecho("  ")
      if key==tab then cecho("<gold>["..label.."]<reset>")
      else cechoLink("<sky_blue>["..label.."]<reset>",function() perf.show(key) end,
        key=="reset" and "Clear performance counters only" or "Show "..label,true) end
    end
    echo("\n\n")
    if tab=="" or tab=="map" then
      line("Outdoor tiles visited",atlas.visitCount)
      timing("room","Room processing")
      timing("frame","ASCII text")
      if tab=="map" then
        timing("sync","Indoor preparation")
        timing("startup","Storage startup")
        total("indexed","Position records read")
        total("draw","Map refreshes")
      end
    end
    if tab=="" or tab=="db" then
      line("Storage",live.error or (live.ready and "Live" or "Waiting for mapper"))
      timing("db","Database commits")
      if tab=="db" then
        local size=lfs.attributes(getMudletHomeDir().."/IcesusUI-map.sqlite3","size") or 0
        line("Database file",string.format("%.2f MiB",size/1048576))
        total("writes","Rows written")
        total("skipped","Unchanged rooms skipped")
        total("failures","Write failures")
        line("Pending records",table.size(live.pending or {})+table.size(live.tiles or {})+table.size(live.symbols or {}))
      end
    end
    if tab=="" or tab=="routes" then
      timing("prepare","Travel preparation")
      timing("path","Native path search")
      if tab=="routes" then
        timing("outdoor","Outdoor search slice")
        timing("weights","Terrain updates")
        total("checked","Weights checked")
        total("changed","Weights changed")
        line("Initial terrain pass",live.weightState or "Waiting")
      end
    end
    if tab=="" or tab=="memory" then
      line("Profile Lua memory",string.format("%.1f MiB",collectgarbage("count")/1024))
      if tab=="memory" then
        if idMap then
          line("Room IDs",table.size(idMap.idToRoom))
          line("Room positions",table.size(idMap.placed))
          line("Room signatures",table.size(idMap.seen))
          line("Areas",table.size(idMap.areaToInt))
        end
        line("Terrain rows",atlas.rows and #atlas.rows or 0)
        echo("  Memory covers all profile scripts. Native map memory is separate.\n")
      end
    end
    if tab~="" and tab~="memory" and tab~="routes" and tab~="map" and tab~="db" then
      echo("  Select a page above.\n")
    end
    echo("\n")
  end
end

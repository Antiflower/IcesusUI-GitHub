-- A tile may have multiple entrances and several personal names.
local P={saved={},observed={},visible={}}
A.pins=P
local function coord(x,y)
  return x and y and x>=0 and x<1600 and y>=0 and y<1200 and x%1==0 and y%1==0
end
local function usable(id)
  return type(id)=="string" and id~="0" and id:match("^%x+$")
end
local function fileName()
  return getMudletHomeDir().."/IcesusUI-entrances.tsv"
end
local function put(store,x,y,outside,inside,cmd,area)
  if not coord(x,y) or not usable(outside) or not usable(inside) or inside==outside
    or not area or area=="" or area=="Outworld" or not cmd or cmd=="" then return end
  local key=outside.."/"..inside.."/"..cmd
  local line=table.concat({x,y,outside,inside,cmd,area},"\t")
  if store[key] and store[key].line==line then return end
  store[key]={x=x,y=y,name=area.." ("..cmd..")",line=line,area=area,cmd=cmd,outside=outside,inside=inside}
  return line
end
local function loadPins()
  if P.loaded then return end
  P.loaded=true
  local f=io.open(fileName(),"r")
  if not f then return end
  for line in f:lines() do
    local x,y,o,i,c,a=line:match("^(%d+)\t(%d+)\t(%x+)\t(%x+)\t([^\t]+)\t([^\t]+)$")
    if a then put(P.observed,tonumber(x),tonumber(y),o,i,c,a) end
  end
  f:close()
end
-- The core stores a compact Room.Info signature for every visited room.
-- Only seed an entrance if both rooms advertise the crossing.
function P.seed()
  loadPins()
  local m=icesus and icesus.mapper
  local seen=m and m.booted and m.idMap and m.idMap.seen
  if not seen or seen==P.index or not next(seen) then return end
  P.index,P.saved=seen,{}
  -- Start from the smaller indoor set to skip the many terrain-to-terrain exits.
  for inside,s in pairs(seen) do
    if type(s)=="string" and not s:find("|Outworld|",1,true) then
      local area,back=s:match("^[^|]*|([^|]+)|([^|]*)")
      for outside in (back or ""):gmatch("=([%x]+)") do
        local other=seen[outside]
        if type(other)=="string" and other:find("|Outworld|",1,true) then
          local exits,x,y=(other.."|"):match("^[^|]*|Outworld|([^|]*)|(%d+),(%d+),0|")
          for cmd,id in (exits or ""):gmatch("([^,=]+)=([%x]+)") do
            if id==inside then put(P.saved,tonumber(x),tonumber(y),outside,inside,cmd,area) end
          end
        end
      end
    end
  end
end
local function snapshot(r)
  if not r or not usable(r.id) or type(r.area)~="string" or r.area=="" then return end
  local v={id=r.id,area=r.area:gsub("%c"," "),exits={}}
  if r.coords~=nil then
    if type(r.coords)~="table" or tonumber(r.coords[3] or 0)~=0 then return end
    v.x,v.y=tonumber(r.coords[1]),tonumber(r.coords[2])
    if not coord(v.x,v.y) then return end
  elseif r.area=="Outworld" then return end
  for cmd,id in pairs(type(r.exits)=="table" and r.exits or {}) do
    if type(cmd)=="string" and usable(id) then v.exits[cmd:gsub("%c"," ")]=id end
  end
  return v
end
function P.arrive(r)
  local prev,now=P.previous,snapshot(r)
  P.previous=now
  if now and now.x then A.last={now.x,now.y} end
  if not prev or not now or (prev.x and now.x) or (not prev.x and not now.x) then return end
  local out,inside=prev.x and prev or now,prev.x and now or prev
  loadPins()
  for cmd,id in pairs(out.exits) do
    if id==inside.id then
      local line=put(P.observed,out.x,out.y,out.id,id,cmd,inside.area)
      if line then
        local f=io.open(fileName(),"a")
        local ok=f and f:write(line,"\n")
        if f then ok=f:close() and ok end
        if not ok then echo("\n[IcesusUI] Entrance saved in memory only. Check profile write access.\n") end
      end
    end
  end
end
function P.collect(x,y,dx,dy)
  P.seed()
  local grid,list={},{}
  local function add(i,j,name,landmark)
    if not coord(i,j) or math.abs(i-x)>dx or math.abs(j-y)>dy then return end
    local k=j*1600+i
    local v=grid[k]
    if not v then
      v={x=i,y=j,names={},dist=(i-x)^2+(j-y)^2}
      grid[k]=v
      list[#list+1]=v
    end
    v.symbol=landmark and (v.symbol or "L") or "?"
    v.names[#v.names+1]=name
  end
  for key,v in pairs(P.saved) do if not P.observed[key] then add(v.x,v.y,v.name) end end
  for _,v in pairs(P.observed) do add(v.x,v.y,v.name) end
  if A.treasure then
    local i,j=A.treasure.x,A.treasure.y
    add(i,j,"Treasure")
    if grid[j*1600+i] then grid[j*1600+i].symbol="X" end
  end
  local ids=icesus.mapper.idMap.idToRoom
  local area=getAreaTable and getAreaTable().Outworld
  for hex,name in pairs(nicknameIndex()) do
    local id=ids[hex]
    if area and id and roomExists(id) and getRoomArea(id)==area then
      local i,j,z=getRoomCoordinates(id)
      if z==0 and j then add(i,-j,name,true) end
    end
  end
  table.sort(list,function(a,b)
    if a.dist~=b.dist then return a.dist<b.dist end
    if a.y~=b.y then return a.y<b.y end
    return a.x<b.x
  end)
  local sig={}
  for _,v in ipairs(list) do
    table.sort(v.names)
    v.label=v.symbol.."  "..v.x..", "..v.y.."  "..table.concat(v.names," / ")
    sig[#sig+1]=v.label
  end
  P.visible,P.grid=list,grid
  return table.concat(sig,"\n")
end
function P.report()
  if not A.key then S.action("atlas") end
  if not A.key then return end
  echo("\n[Atlas] X treasure   ? entrance   L landmark   Shared squares show both names.\n")
  if #P.visible==0 then echo("No marked places in this view.\n") end
  for _,v in ipairs(P.visible) do echo(v.label.."\n") end
end

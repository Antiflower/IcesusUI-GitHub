-- The core owns the database and the current room. Only the view moves here.
local S={}
local E,nicknameIndex
U.sidebar=S
local function escape(s)
  return (tostring(s or ""):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"))
end
local function count(t)
  local n=0
  for _ in pairs(t or {}) do n=n+1 end
  return n
end
local function currentRoom()
  local m=icesus.mapper
  local r=gmcp and gmcp.Room and gmcp.Room.Info
  local index=m and m.idMap
  if not (r and r.id and index and index.idToRoom) then return end
  local id=index.idToRoom[r.id]
  if id and id==getPlayerRoom() and roomExists(id) then return id end
end
function S.zoomFor(width,height,dx,dy)
  local size=math.min(width,height)
  return math.min(100,math.max(6,math.ceil(math.max((dx+3)*size/width,(dy+3)*size/height))))
end
local function focus(fit)
  local id=currentRoom()
  if not id then
    echo("\n[IcesusUI] Waiting for a mapped room matching your current location.\n")
    return
  end
  centerview(id)
  if not fit then return end
  local area=getRoomArea(id)
  local x,y,z=getRoomCoordinates(id)
  if (icesus.state.room.area or ""):lower()=="outworld" then
    -- A whole-world fit makes both paths and the player marker illegible.
    setMapZoom(22,area)
    return
  end
  local dx,dy=0,0
  local rooms=getAreaRooms(area) or {}
  -- Player-centred extent on this floor. Never scan the entire world on movement.
  for _,other in pairs(rooms) do
    local a,b,c=getRoomCoordinates(other)
    if c==z and a and b then
      dx=math.max(dx,math.abs(a-x))
      dy=math.max(dy,math.abs(b-y))
    end
  end
  setMapZoom(S.zoomFor(S.plan.width,S.plan.map-44,2*dx,2*dy),area)
end
local function fileStamp(name)
  local a=lfs.attributes(getMudletHomeDir().."/"..name)
  if not a then return "not found" end
  return string.format("%.1f MiB &nbsp; %s",a.size/1048576,os.date("%b %d %H:%M",a.modification))
end
local function storage()
  local m=icesus.mapper or {}
  local t=m.idMap or {}
  local id=currentRoom()
  local coord="Location pending"
  if id then
    local x,y,z=getRoomCoordinates(id)
    coord=string.format("Room %s &nbsp; · &nbsp; X %s &nbsp; Y %s &nbsp; Z %s",id,x,y,z)
  end
  local live=U.liveMap or {}
  local state=live.error or (live.ready and "Live" or "Waiting for mapper")
  if icesus.settings and icesus.settings.mapperEnabled==false then state="Mapping paused" end
  return string.format([[<span style="color:#efbc64"><b>MAP DATA</b></span> &nbsp; %s<br>
    %s<br>%d indexed rooms · %d areas<br>
    %d explored outdoors · grey terrain is unvisited<br>
    <span style="color:#98c5e7">IcesusUI-map.sqlite3</span> &nbsp; %s]],
    escape(state),coord,live.roomCount or count(t.idToRoom),count(t.areaToInt),S.atlas.visitCount,
    fileStamp("IcesusUI-map.sqlite3"))
end
function S.header()
  if not S.plan then return end
  local room=icesus.state.room or {}
  local title=room.area or room.name or "Icesus"
  local r=gmcp and gmcp.Room and gmcp.Room.Info
  local nick=not S.disconnected and currentRoom() and nicknameIndex()[r.id]
  if nick then title="★ "..nick.."  ·  "..title end
  local w=U.widgets.mapTitle
  if title~=S.title then
    w:echo("<b>"..escape(title).."</b>")
    S.title=title
  end
  w:setToolTip(escape(title.."  ·  "..(room.name or "").."  ·  Click to switch atlas / room map"))
end
function S.refreshData()
  if S.info and S.plan then U.widgets.mapInfo:echo(storage()) end
  E.render()
end
local function mapView(force)
  local p=S.plan
  local w=U.widgets
  if not p then return end
  U.performance.add("draw")
  local x,y,mark=S.atlas.position()
  local key=table.concat({p.x,p.width,p.map,tostring(S.info),tostring(S.showExits),mark or ""},":")
  if S.showExits or S.info or not x then S.atlas.hide() end
  if not S.showExits then E.hide() end
  if S.showExits then
    w.mapInfo:hide()
    if force or key~=S.key then createMapper("main",p.x,30,0,0) end
    E.render()
  elseif S.info then
    if force or key~=S.key then createMapper("main",p.x,30,0,0) end
    place(w.mapInfo,p.x,30,p.width,p.map-30)
    w.mapInfo:setFontSize(p.map<215 and 10 or 12)
    S.refreshData()
    w.mapInfo:show()
  elseif x then
    w.mapInfo:hide()
    if force or key~=S.key then createMapper("main",p.x,30,0,0) end
    S.atlas.draw(p,x,y,mark)
  else
    w.mapInfo:hide()
    if force or key~=S.key then createMapper("main",p.x,30,p.width,p.map-30) end
  end
  S.key=key
  w.exits:echo(S.showExits and '<center><b><span style="color:#efbc64">MAP</span></b></center>' or "<center><b>EXITS</b></center>")
  w.data:echo(S.info and "<center>MAP</center>" or "<center>DATA</center>")
end
function S.action(arg)
  if not S.plan then return end
  S.showExits=arg=="exits" and not S.showExits or false
  if not S.showExits then E.page=1 end
  S.info=arg=="data" and not S.info or false
  S.counts,S.index=nil,nil
  S.atlas.control(arg)
  mapView(arg=="map")
  if S.atlas.key then return end
  if arg=="center" or arg=="fit" then focus(arg=="fit") end
  if arg=="plus" or arg=="minus" then
    local id=currentRoom()
    if not id then return end
    local area=getRoomArea(id)
    local zoom=getMapZoom(area)
    if zoom then setMapZoom(math.max(3,math.min(100,zoom*(arg=="plus" and 0.8 or 1.25))),area) end
  end
end
local controls={{"minus","−",32,"Zoom out"},{"plus","+",32,"Zoom in"},
  {"center","CENTER",76,"Return to your mapped room"},{"fit","FIT",44,"Fit this floor or show the local Outworld"},
  {"exits","EXITS",64,"Toggle live exits and area landmarks"},
  {"data","DATA",60,"Map files, current position and save status"}}
local function toolbar(p)
  if not U.widgets.mapTitle then
    local title=label("mapTitle")
    title:setClickCallback(function()
      if S.atlas.native then S.action("auto")
      elseif S.atlas.key then S.action(S.atlas.preview and "auto" or "native")
      else S.action("atlas") end
    end)
    title:setStyleSheet("background:#14243a;color:#c4e6ff;padding-left:9px;border-bottom:2px solid #efbc64;")
    label("mapInfo"):setStyleSheet("background:#101a2b;color:#d5e4f4;padding-left:12px;")
    for _,item in ipairs(controls) do
      local key=item[1]
      local w=label(key)
      w:setStyleSheet("QLabel{background:#1b3049;color:#c3e4ff;border-left:1px solid #101b31;border-bottom:2px solid #305379;} QLabel:hover{background:#2c4969;}")
      w:setFontSize((key=="plus" or key=="minus") and 13 or 10)
      w:echo("<center><b>"..item[2].."</b></center>")
      w:setToolTip(item[4])
      w:setClickCallback(function() S.action(key) end)
    end
  end
  local x=p.x+p.width
  for i=#controls,1,-1 do
    local c=controls[i]
    x=x-c[3]
    local w=U.widgets[c[1]]
    place(w,x,0,c[3],30)
    w:show()
  end
  place(U.widgets.mapTitle,p.x,0,x-p.x,30)
  U.widgets.mapTitle:show()
  S.header()
  mapView()
end

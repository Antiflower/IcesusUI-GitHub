icesusAscii = icesusAscii or {}
local A = icesusAscii
A.path = getMudletHomeDir() .. "/icesus-ascii-symbol-backup.lua"
A.original = A.original or {}
if next(A.original) == nil and io.exists(A.path) then table.load(A.path, A.original) end
local bundled=true
local display
A.rows=nil
function A.terrain(forDisplay)
  if not A.rows then
    local path="/IcesusUI/terrain.txt"
    local f=io.open(getMudletHomeDir()..path,"r")
    if not f then return end
    local rows={}
    for line in f:lines() do
      line=line:gsub("\r$","")
      if #line~=1600 or #rows>=1200 or line:find("[^a-zA-Z .%-%^~/#|\\=+?*_]") then f:close();return end
      rows[#rows+1]=line
    end
    f:close()
    if #rows~=1200 then return end
    if bundled then
      display=rows
      -- Three display-only marks overlay the original routing terrain.
      rows={}
      for i,line in ipairs(display) do rows[i]=line end
      for _,cell in ipairs({{746,590,"p"},{1031,638,"f"},{550,877,"t"}}) do
        local x,y,c=unpack(cell)
        rows[y]=display[y]:sub(1,x-1)..c..display[y]:sub(x+1)
      end
    end
    A.rows=rows
  end
  if forDisplay then return display end
  return A.rows
end
A.enabled = getMapUserData("icesusAsciiEnabled") ~= "false"
function A.apply(id,area)
  if not A.enabled or getRoomArea(id) ~= (area or getAreaTable().Outworld) then return end
  local x,y,z = getRoomCoordinates(id)
  if z ~= 0 or x ~= math.floor(x) or y ~= math.floor(y) then return end
  local rows=A.terrain()
  local row = rows and rows[1-y]
  if not row or x < 0 or x >= #row then return end
  local char = row:sub(x+1,x+1)
  if char == " " then return end
  local current=getRoomChar(id) or ""
  if A.original[id] == nil then
    A.original[id]=current
    local live=IcesusUI and IcesusUI.liveMap
    if live and live.ready then live.symbols[id]=current else A.backupDirty=true end
  end
  if current ~= char then setRoomChar(id, char);return true end
end
function A.persistBackup()
  local live=IcesusUI and IcesusUI.liveMap
  if live and live.ready and next(live.symbols) then live.flush() end
  if A.backupDirty then table.save(A.path,A.original); A.backupDirty=false end
end
function A.refresh()
  if A.batch then killTimer(A.batch);A.batch=nil end
  if not A.enabled then return end
  local area=getAreaTable().Outworld
  if not area then return end
  local rooms=getAreaRooms(area) or {}
  local cursor
  local function chunk()
    A.batch=nil
    for i=1,400 do
      local k,id=next(rooms,cursor)
      if not k then A.persistBackup();return end
      cursor=k
      if roomExists(id) then A.apply(id,area) end
    end
    A.batch=tempTimer(0.01,chunk)
  end
  chunk()
end
function A.live()
  if not A.enabled then return end
  if A.timer then killTimer(A.timer) end
  A.timer=tempTimer(0.15,function()
    A.timer=nil
    local r=gmcp and gmcp.Room and gmcp.Room.Info
    local m=icesus and icesus.mapper and icesus.mapper.idMap
    if not r or not m then return end
    local area=m.areaToInt.Outworld
    if not area then return end
    local id=m.idToRoom[r.id]
    if id then A.apply(id,area) end
    for _,hex in pairs(r.exits or {}) do
      local dest=m.idToRoom[hex]
      if dest then A.apply(dest,area) end
    end
    A.persistBackup()
  end)
end
function A.toggle(on)
  A.enabled=on
  setMapUserData("icesusAsciiEnabled",tostring(on))
  if on then A.refresh() else
    for id,char in pairs(A.original) do if roomExists(id) then setRoomChar(id,char) end end
    if A.batch then killTimer(A.batch);A.batch=nil end
    A.persistBackup()
  end
  if icesus and icesus.mapper and icesus.mapper.noteDirty then icesus.mapper.noteDirty() end
  cecho("<cyan>ASCII terrain symbols " .. (on and "on" or "off") .. ".<reset>\n")
end
if A.handler then killAnonymousEventHandler(A.handler) end
A.handler=registerAnonymousEventHandler("gmcp.Room.Info",A.live)
if A.alias then killAlias(A.alias) end
A.alias=tempAlias("^ascii map (on|off)$",function() A.toggle(matches[2]=="on") end)
if not bundled then A.refresh() end

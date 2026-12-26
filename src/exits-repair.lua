-- Repair cached rooms whose live cardinal links were lost from the map.
mapper_exit_repair = mapper_exit_repair or {}
local R=mapper_exit_repair
if R.handler then killAnonymousEventHandler(R.handler) end
local directions={north=true,south=true,east=true,west=true,northeast=true,northwest=true,southeast=true,southwest=true,up=true,down=true,['in']=true,out=true}
function R.missing(exits, mapped, ids)
  for dir,hex in pairs(exits or {}) do
    local dest=ids[hex]
    if directions[dir] and dest and roomExists(dest) and mapped[dir]~=dest then return true end
  end
  return false
end
function R.check()
  local mapper=icesus and icesus.mapper
  local room=gmcp and gmcp.Room and gmcp.Room.Info
  if not mapper or not room or not mapper.idMap then return false end
  if icesus.settings and icesus.settings.mapperEnabled==false then return false end
  local m=mapper.idMap
  local id=m.idToRoom[room.id]
  if not id or not roomExists(id) then return false end
  if not R.missing(room.exits,getRoomExits(id) or {},m.idToRoom) then return false end
  -- Delegate rebuilding to the core mapper so its full/roads/off policies apply.
  if m.seen then m.seen[room.id]=nil end
  mapper.onRoomInfo(room)
  if igoto and igoto.invalidateRoute then igoto.invalidateRoute() end
  return true
end
R.handler=registerAnonymousEventHandler('gmcp.Room.Info',R.check)

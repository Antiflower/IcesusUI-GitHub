-- A connected profile reload can miss the login-only character snapshot.
local requestedBase,requestedRoom=false,false
local function restoreRoom()
  if requestedRoom or not (gmcp and gmcp.Char and gmcp.Char.Base) then return end
  requestedRoom=true
  if not (gmcp.Room and gmcp.Room.Info) then sendGMCP("Room.Info") end
  if not gmcp.Char.Status then sendGMCP("Char.Status") end
  if not gmcp.Char.Vitals then sendGMCP("Char.Vitals") end
end
local function recoverSidebar()
  if not icesus or not gmcp then return end
  if icesus.booted then restoreRoom();return end
  if requestedBase then return end
  local char = gmcp and gmcp.Char
  if char and char.Base then return end
  if not ((char and (char.Status or char.Vitals)) or (gmcp.Party and gmcp.Party.Info)
      or (gmcp.Room and gmcp.Room.Info)) then return end
  requestedBase = true
  sendGMCP("Char.Base")
end
on("gmcp.Char.Status",recoverSidebar)
on("gmcp.Char.Vitals",recoverSidebar)
on("gmcp.Party.Info",recoverSidebar)
on("gmcp.Room.Info",recoverSidebar)
on("gmcp.Char.Base",function()
  if requestedBase then restoreRoom() end
  schedule()
end)
on("sysLoadEvent",recoverSidebar)
on("sysDisconnectionEvent",function() requestedBase,requestedRoom=false,false end)

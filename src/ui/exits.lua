-- Exit commands come from this packet only. Nicknames and recorded links use
-- server IDs, while Mudlet's room and area lookups use local numeric IDs.
E={page=1,widgets={}}
S.exits=E
local compass={}
for i,k in ipairs({"north","northeast","east","southeast","south","southwest","west","northwest","up","down","in","out"}) do
  compass[k]=i
end
local function liveID(ids,hex)
  if type(hex)~="string" or hex=="" or hex=="0" then return end
  local id=ids[hex]
  if id and roomExists(id) then return id end
end
function nicknameIndex()
  local byID={}
  for key,n in pairs(igoto and igoto.nicks or {}) do
    if type(n)=="table" and type(n.hex)=="string" then
      local a=byID[n.hex] or {}
      a[#a+1]=tostring(n.name or key)
      byID[n.hex]=a
    end
  end
  for hex,names in pairs(byID) do
    table.sort(names)
    byID[hex]=table.concat(names,", ")
  end
  return byID
end
local function roomName(id)
  local name=id and getRoomName(id)
  if not name or not name:find("%S") then return "Destination unknown" end
  return name
end
function E.read()
  local r=gmcp and gmcp.Room and gmcp.Room.Info
  local v={rows={},advertised=0,stars=0,title="Waiting for current room"}
  if S.disconnected or not r then return v end
  local ids=icesus.mapper.idMap.idToRoom
  local source=currentRoom()
  local names=nicknameIndex()
  v.id=r.id
  v.here=source and names[r.id]
  v.title=(v.here and "★ "..v.here.."  ·  " or "")..(r.name or "Current room")
  local function add(kind,command,dest,rank)
    if source and U.trail and (kind=="Direction" or kind=="Special" or kind=="Personal") then
      local observed=U.trail.latest(r.id,command,(r.exits or {})[command])
      if observed then dest=observed.result.."  ·  "..dest end
    end
    v.rows[#v.rows+1]={kind=kind,cmd=command,dest=dest,rank=rank}
  end
  local function destination(hex)
    if not source then return "Map position pending" end
    local id=liveID(ids,hex)
    return (id and names[hex] and "★ "..names[hex].."  ·  " or "")..roomName(id)
  end
  local exits=type(r.exits)=="table" and r.exits or {}
  local offered,byCommand={},{}
  for key,value in pairs(exits) do
    local cmd,hex=key,value
    if type(key)=="number" then cmd,hex=value,false end
    if type(cmd)=="string" and cmd~="" then
      local order=compass[cmd]
      add(order and "Direction" or "Special",cmd,destination(hex),order or 20)
      byCommand[cmd]=v.rows[#v.rows]
      offered[cmd]=hex
      v.advertised=v.advertised+1
    end
  end
  if source then
    for _,link in ipairs(igoto and igoto.links and igoto.links[r.id] or {}) do
      if type(link.cmd)=="string" and offered[link.cmd]==nil then
        add("Personal",link.cmd,destination(link.destHex),30)
      elseif byCommand[link.cmd] then
        local row=byCommand[link.cmd]
        if not offered[link.cmd] or offered[link.cmd]=="0" or offered[link.cmd]=="" then
          add("Personal",link.cmd,destination(link.destHex),30)
        elseif offered[link.cmd]~=link.destHex then
          add("Conflict",link.cmd,"Saved link differs from live exit",30)
        else
          row.dest=row.dest.."  ·  saved link"
        end
      end
    end
    local area=getRoomArea(source)
    if area and area>0 then
      for hex,nick in pairs(names) do
        local id=liveID(ids,hex)
        if id and getRoomArea(id)==area then
          v.stars=v.stars+1
          add("Landmark",nick,(hex==r.id and "Here  ·  " or "")..roomName(id),hex==r.id and 39 or 40)
        end
      end
    end
  end
  table.sort(v.rows,function(a,b)
    if a.rank~=b.rank then return a.rank<b.rank end
    return a.cmd:lower()<b.cmd:lower()
  end)
  return v
end

local function box(key)
  if not E.widgets[key] then
    local w=label("exit."..key)
    E.widgets[key]=w
    w:setFontSize(11)
  end
  return E.widgets[key]
end
function E.hide()
  for _,w in pairs(E.widgets) do w:hide() end
  E.last=nil
end
local function draw(key,x,y,width,height,text,css,tip)
  local w=box(key)
  place(w,x,y,width,height)
  w:setStyleSheet("border:none;padding-left:10px;"..css)
  local color=css:match("color:(#%x+)")
  w:echo(color and ('<span style="color:'..color..'">'..text..'</span>') or text)
  w:setToolTip(escape(tip or ""))
  w:show()
  return w
end
local palette={Direction="#88cafd",Special="#69dcc8",Landmark="#f4c56d",Personal="#c3a4fa",Conflict="#ff9a92"}
function E.render()
  if not S.plan or not S.showExits then return end
  local p,v=S.plan,E.read()
  local x,y,w,h=p.x,30,p.width,p.map-30
  local size=math.max(1,math.floor((h-62)/26))
  if E.room~=v.id then E.page=1 end
  E.room=v.id
  local pages=math.max(1,math.ceil(#v.rows/size))
  E.page=math.min(pages,math.max(1,E.page))
  local sig={x,w,h,E.page,v.title,v.advertised,v.stars}
  for _,row in ipairs(v.rows) do sig[#sig+1]=row.kind.."|"..row.cmd.."|"..row.dest end
  local signature=table.concat(sig,"\n")
  if E.last==signature then return end
  E.hide()
  draw("background",x,y,w,h,"","background:#101a2b;")
  draw("name",x,y,w,32,"<b>"..escape(v.title).."</b>","background:#182b43;color:#e3efff;",v.title)
  local first=(E.page-1)*size
  local last=math.min(first+size,#v.rows)
  for i=first+1,last do
    local row=v.rows[i]
    local slot=i-first
    local top=y+32+(slot-1)*26
    local bg="background:"..(slot%2==1 and "#101a2b" or "#131f33")..";color:"
    local tip=row.kind.."  ·  "..row.cmd.."  →  "..row.dest
    local cmdW=math.floor(w*0.26)
    local kind=row.kind=="Landmark" and "★ Landmark" or row.kind
    draw(slot.."kind",x,top,98,26,escape(kind),bg..palette[row.kind]..";",tip)
    draw(slot.."cmd",x+98,top,cmdW,26,"<b>"..escape(row.cmd).."</b>",bg.."#f1f6ff;",tip)
    draw(slot.."dest",x+98+cmdW,top,w-98-cmdW,26,escape(row.dest),bg.."#c2d6e8;",tip)
  end
  if last==0 then
    draw("empty",x,y+34,w,30,"No exits reported","background:#101a2b;color:#afc7df;")
  end
  local footer=string.format("%d live exit%s   ·   %d area landmark%s",v.advertised,v.advertised==1 and "" or "s",v.stars,v.stars==1 and "" or "s")
  local fy=y+h-30
  draw("count",x,fy,w,30,footer,"background:#182b43;color:#9fbcd8;")
  if pages>1 then
    draw("page",x+w-111,fy,69,30,E.page.." / "..pages,"background:#182b43;color:#e4eefa;")
    for _,delta in ipairs({-1,1}) do
      local step=delta
      local b=draw("turn"..step,x+w-(step<0 and 151 or 41),fy,40,30,step<0 and "◀" or "▶",
        "background:#243d59;color:#f4c56d;",step<0 and "Previous page" or "Next page")
      b:setClickCallback(function() E.page=(E.page-1+step)%pages+1;E.render() end)
    end
  end
  E.last=signature
end

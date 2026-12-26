-- Public terrain is a display layer. Coordinates are zero-based, Y south.
local A={size=10,visited={},visitCount=0}
S.atlas=A
function A.tileKey(x,y)
  if x and y and x>=0 and x<1600 and y>=0 and y<1200 and x%1==0 and y%1==0 then
    return y*1600+x
  end
end
function A.visit(key)
  if not key or A.visited[key] then return false end
  A.visited[key]=true
  A.visitCount=A.visitCount+1
  return true
end
function A.record(r)
  local c=r and r.coords
  if not r or r.area~="Outworld" or type(c)~="table" or tonumber(c[3] or 0)~=0 then return end
  local key=A.tileKey(tonumber(c[1]),tonumber(c[2]))
  if A.visit(key) and U.liveMap then U.liveMap.visit(key) end
end
local function loadAtlas()
  if A.rows then return true end
  if icesusAscii and icesusAscii.terrain then
    A.rows=icesusAscii.terrain(true)
    if A.rows then return true end
  end
  if A.failed then return false end
  A.failed=true
  local f=io.open(getMudletHomeDir().."/IcesusUI/terrain.txt","rb")
  if not f then return false end
  local rows={}
  for line in f:lines() do
    line=line:gsub("\r$","")
    if #line~=1600 or #rows>=1200 or line:find("[^a-zA-Z .%-%^~/#|\\=+?*_]") then
      f:close()
      return false
    end
    rows[#rows+1]=line
  end
  f:close()
  if #rows~=1200 then return false end
  A.failed,A.rows=nil,rows
  return true
end
local function live()
  local r=not S.disconnected and gmcp and gmcp.Room and gmcp.Room.Info
  local c=r and r.coords
  if type(c)~="table" or tonumber(c[3] or 0)~=0 then return end
  local x,y=tonumber(c[1]),tonumber(c[2])
  if x and y and x%1==0 and y%1==0 and x>=0 and y>=0 and x<1600 and y<1200 then
    A.last={x,y}
    return x,y
  end
end
function A.position()
  local x,y=live()
  if A.native or not (x or A.preview) or not loadAtlas() then return end
  if A.pan then return A.pan[1],A.pan[2],"+" end
  if x then return x,y,"@" end
  if A.last then return A.last[1],A.last[2],"*" end
  return 700,500,"+"
end
local colors={}
local function tint(chars,rgb)
  for c in chars:gmatch(".") do colors[c]="<"..rgb..">" end
end
tint("p_","148,171,95")
tint("mM","191,205,107")
tint("efdw","67,177,117")
tint("EFDW","40,133,96")
tint("sS","88,154,139")
tint("hHg","192,149,106")
tint("^G","163,176,197")
tint("tT","152,184,190")
tint("iI","184,240,255")
tint("~Pl","74,138,222")
tint("rR","93,200,251")
tint("azZV","229,123,86")
tint(".","209,174,121")
tint("-|/\\=+","255,215,123")
tint("#c?*","233,158,242")
local marks={["@"]="<255,255,255:207,44,58>",["*"]="<14,20,33:255,206,105>",["+"]="<12,21,37:122,210,255>"}
local pins={["?"]="<233,158,242>",L="<13,22,34:255,201,92>"}
local roadGlyphs="-|/\\+"
local landmarkGold="<255,183,0>"
function A.frame(x,y,marker,dx,dy)
  local lines={}
  for j=y-dy,y+dy do
    local row=A.rows[j+1] or ""
    local parts,last={},nil
    for i=x-dx,x+dx do
      local ch=i>=0 and row:sub(i+1,i+1) or " "
      if ch=="" then ch=" " end
      local explored=i>=0 and i<1600 and A.visited[j*1600+i]
      local tag=explored and (colors[ch] or "<140,153,175>") or "<135,135,135>"
      local pin=i>=0 and i<1600 and A.pins.grid and A.pins.grid[j*1600+i]
      if A.treasure and A.treasure.x==i and A.treasure.y==j and not (i==x and j==y and marker=="@") then
        parts[#parts+1]="<38,16,5:255,175,40>X<r>"
        last=nil
      elseif i==x and j==y then
        parts[#parts+1]=marks[marker]..marker.."<r>"
        last=nil
      elseif pin and pin.symbol=="L" and roadGlyphs:find(ch,1,true) then
        parts[#parts+1]=landmarkGold..ch.."<r>"
        last=nil
      elseif pin then
        parts[#parts+1]=pins[pin.symbol]..pin.symbol.."<r>"
        last=nil
      elseif A.path and i>=0 and i<1600 and A.path[j*1600+i] and ch~="?" then
        parts[#parts+1]="<18,30,43:94,225,228>"..ch.."<r>"
        last=nil
      else
        if tag~=last then parts[#parts+1]=tag;last=tag end
        parts[#parts+1]=ch
      end
    end
    lines[#lines+1]=table.concat(parts)
  end
  return table.concat(lines,"\n")
end
function A.hide()
  if U.widgets.terrain then
    U.widgets.terrain:hide()
    U.widgets.atlasFoot:hide()
  end
  A.key=nil
end
function A.draw(p,x,y,mark)
  local key=table.concat({p.x,p.map,p.width,x,y,mark,A.size,A.visitCount},",")
  local cw,ch=calcFontSize(A.size,"Consolas")
  local h=p.map-54
  local dx=math.floor(((p.width-10)/cw-1)/2)
  local dy=math.floor(((h-4)/ch-1)/2)
  local sig=A.pins.collect(x,y,dx,dy)
  if key==A.key and sig==A.signature then return end
  A.signature=sig
  local w=U.widgets.terrain
  if not w then
    w=Geyser.MiniConsole:new({name="icesusui.terrain",x=0,y=0,width=400,height=150,
      autoWrap=false,fontSize=A.size,color="#0b101c"})
    U.widgets.terrain=w
    w:setFont("Consolas")
    w:disableScrollBar()
    setWindowWrap(w.name,500)
    local foot=label("atlasFoot")
    foot:setStyleSheet("background:#101d30;color:#adc6dc;border-top:1px solid #263751;")
    foot:setFontSize(9)
    foot:setClickCallback(A.pins.report)
  end
  local left=math.floor((p.width-(2*dx+1)*cw)/2)
  local top=math.floor((h-(2*dy+1)*ch)/2)
  place(w,p.x+left,30+top,p.width-left,h-top)
  w:setFontSize(A.size)
  w:show()
  clearWindow(w.name)
  local started=U.performance.start()
  local frame=A.frame(x,y,mark,dx,dy)
  U.performance.finish("frame",started)
  decho(w.name,frame)
  local foot=U.widgets.atlasFoot
  place(foot,p.x,p.map-24,p.width,24)
  local status=mark=="@" and "@ You" or mark=="*" and "* Last outdoors" or "+ Preview"
  local first=A.pins.visible[1]
  local near=first and first.label or "Grey = unvisited"
  if A.treasure then near="X Treasure "..A.treasure.x..", "..A.treasure.y end
  if #near>37 then near=near:sub(1,34):gsub("[\128-\255]+$","").."..." end
  foot:echo("<center><b>"..status.." &nbsp; "..x..", "..y.."</b> &nbsp; · &nbsp; "..escape(near).." &nbsp; · &nbsp; <span style='color:#79deeb'>Pins "..#A.pins.visible.."</span></center>")
  foot:setToolTip("Grey = unvisited. Colour = explored. Click for pins. ? entrance, L landmark, gold road or crossing for a bookmark.\n"..escape(sig))
  foot:show()
  A.key,A.dx,A.dy=key,dx,dy
end
local steps={north={0,-1},south={0,1},east={1,0},west={-1,0}}
function A.control(arg)
  local x,y=A.position()
  if arg=="treasure" and A.treasure then
    A.native,A.preview,A.pan=false,true,{A.treasure.x,A.treasure.y}
  elseif arg=="atlas" then
    A.native,A.preview,A.pan=false,true,nil
    if not loadAtlas() then echo("\n[IcesusUI] Terrain file missing or invalid.\n") end
  elseif arg=="native" then
    A.native,A.preview,A.pan=true,false,nil
  elseif arg=="auto" then
    A.native,A.preview,A.pan=false,false,nil
  elseif x then
    if steps[arg] then
      A.pan={math.max(0,math.min(1599,x+steps[arg][1]*(A.dx or 20))),
             math.max(0,math.min(1199,y+steps[arg][2]*(A.dy or 8)))}
    elseif arg=="center" then A.pan=nil
    elseif arg=="fit" then A.pan=nil;A.size=10
    elseif arg=="plus" then A.size=math.min(16,A.size+1)
    elseif arg=="minus" then A.size=math.max(7,A.size-1) end
  end
end

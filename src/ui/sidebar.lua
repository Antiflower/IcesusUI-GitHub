-- Preserve the core's original constraints, including percentage anchors.
local function position(widget,x,y,w,h)
  if not widget then return end
  if not S.original[widget] then
    S.original[widget]={widget.x,widget.y,widget.width,widget.height}
  end
  place(widget,x,y,w,h)
end
-- The core writes a separate point size into the level, race and guild span.
-- Fit each new identity update without changing the underlying HUD settings.
local function compactFonts(h)
  if S.restoreFonts then return end
  local id,carry=h.identityLabel,h.carryLabel
  local identitySize,carrySize=id.fontSize,carry.fontSize
  local original,ownEcho=id.echo,rawget(id,"echo")
  local full=id.message
  local function render(self,text,...)
    full=text or full
    local small=full and full:gsub("font%-size:%s*[%d.]+pt","font-size:11pt")
    return original(self,small,...)
  end
  S.restoreFonts=function(same)
    if id.echo==render then
      id.echo=ownEcho
      if same then
        id.message=full
        id:setFontSize(identitySize)
      end
    end
    if same then carry:setFontSize(carrySize) end
  end
  id.echo=render
  id:setFontSize(math.min(12,identitySize))
  carry:setFontSize(math.min(10,carrySize))
end
local function banner(h,p,L)
  local id,carry=h.identityLabel,h.carryLabel
  local slim=id and carry and id.fontSize and carry.fontSize and L.T>=68
  p.bannerHeight=slim and 68 or L.T
  position(h.banner,0,0,p.x,p.bannerHeight)
  position(h.bannerBg,0,0,"100%",p.bannerHeight)
  local width=math.min(icesus.config.expMaxW or 720,math.max(200,p.x-390))
  if slim then
    compactFonts(h)
    position(id,id.x,1,id.width,22)
    position(carry,carry.x,1,carry.width,22)
    -- Center the thinner gauge beside two full-size rows of function keys.
    p.keyY,p.keyHeight=24,42
    position(h.expGauge,16,32,width,24)
  else
    position(h.expGauge,16,46,width,32)
  end
end
local function partyPanel()
  local p=partyinfo
  if p and p.config.mode~="floating" and p.hud and p.state.inParty and p.cells then
    return p.hud.panel
  end
end
function S.geometry(w,h,party)
  if w<1120 or h<690 then return end
  local width=math.min(620,math.max(456,math.floor(w*0.285)))
  local formation=party and (h<800 and 161 or 188) or 0
  local map=math.floor(h*(party and 0.33 or 0.46))
  map=math.max(175,math.min(map,h-formation-325))
  local combat=h-map-formation
  local target=math.min(250,combat-162-59)
  return {width=width,x=w-width,map=map,party=formation,combat=combat,
    y=map+formation,target=target,height=h}
end
local function formation(p,panel)
  if not panel then return end
  position(panel,p.x,p.map,p.width,p.party)
  local cw=math.floor((p.width-12)/3)
  local ch=math.floor((p.party-28)/3)
  local bar=math.floor((cw-8)/3)
  for r,row in ipairs(partyinfo.cells) do
    for c,cell in ipairs(row) do
      local x,y=3+(c-1)*(cw+3),20+(r-1)*(ch+3)
      position(cell.bg,x,y,cw,ch)
      position(cell.nameLbl,x+3,y+1,cw-6,math.floor(ch/2))
      for j,key in ipairs({"hp","sp","ep"}) do
        position(cell[key],x+3+(j-1)*(bar+1),y+math.floor(ch/2),bar,math.floor(ch/2)-3)
      end
    end
  end
end
local function bottom(h,p,L)
  local gw=icesus.state.guild.stripW or 0
  position(h.bottom,0,-L.B,p.x-gw,L.VITALS_H)
  if gw>0 then position(h.guildStrip,p.x-gw,-L.B,gw,L.VITALS_H) end
  position(h.locationLabel,0,-L.LOC_H,p.x-L.BADGE_W-L.MODE_W,L.LOC_H)
  position(h.mapSaveBadge,p.x-L.BADGE_W-L.MODE_W,-L.LOC_H,L.BADGE_W,L.LOC_H)
  position(h.mapModeBtn,p.x-L.MODE_W,-L.LOC_H,L.MODE_W,L.LOC_H)
end
local function combat(h,p)
  position(h.right,p.x,p.y,p.width,p.combat)
  local half=math.floor((p.width-18)/2)
  position(h.momentumBtn,6,6,half,38)
  position(h.specialMomentumBtn,half+12,6,p.width-18-half,38)
  position(h.castGauge,6,50,p.width-12,32)
  position(h.effectsRow,6,88,p.width-12,32)
  position(h.cooldownsRow,6,124,p.width-12,32)
  position(h.enemyLabel,6,162,p.width-12,p.target)
  C.attach(h)
end
function S.release()
  if not S.plan then return end
  local same=icesus and icesus.hud==S.hud
  if S.restoreFonts then S.restoreFonts(same);S.restoreFonts=nil end
  C.release()
  S.plan,S.key,S.title,S.info=nil,nil,nil,false
  S.atlas.hide()
  E.hide()
  S.showExits=false
  S.index,S.counts=nil,nil
  createMapper("main",0,0,0,0)
  for name in pairs(S.hiddenInfo or {}) do enableMapInfo(name) end
  S.hiddenInfo=nil
  for _,key in ipairs({"mapTitle","mapInfo","minus","plus","center","fit","exits","data"}) do
    if U.widgets[key] then U.widgets[key]:hide() end
  end
  if same then
    setBorderRight(S.right)
    for obj,rect in pairs(S.original) do place(obj,unpack(rect)) end
    if scion_keybar and scion_keybar.schedule then scion_keybar.schedule() end
    local p=partyinfo
    if p and p.hud and p.config.mode~="floating" then
      p.reposition()
      p.fitBanner(not p.state.inParty)
      p.fitRightColumn(not p.state.inParty)
    end
    if icesus.refreshGuild then
      icesus.state.guild.stripW=nil
      icesus.refreshGuild()
    end
  end
  S.hud,S.original=nil,nil
end
function S.arrange(h,L,w,height)
  if not (createMapper and h.banner and h.bottom and L.side=="right") then
    S.release()
    return
  end
  -- Let the core finish its guarded map restore on Char.Base before the
  -- first embedded view can open Mudlet's mapper.
  if not (icesus.mapper and icesus.mapper.booted and icesus.mapper.idMap) then
    S.waiting=true
    return
  end
  S.waiting=nil
  local panel=partyPanel()
  local p=S.geometry(w,height,panel~=nil)
  if not p then S.release();return end
  if S.hud~=h then
    S.release()
    S.hud,S.original,S.right=h,{},getBorderRight()
    if getMapWidgetGeometry and getMapWidgetGeometry() then closeMapWidget() end
    S.hiddenInfo={}
    local info=getMapInfo and getMapInfo() or {}
    for _,name in ipairs({"Short","Full"}) do
      if info[name] then disableMapInfo(name);S.hiddenInfo[name]=true end
    end
  end
  S.plan=p
  if getBorderRight()~=p.width then setBorderRight(p.width) end
  banner(h,p,L)
  bottom(h,p,L)
  formation(p,panel)
  combat(h,p)
  toolbar(p)
  if scion_keybar and scion_keybar.schedule then scion_keybar.schedule() end
  return p.width,p.bannerHeight
end
-- Detect the existing packages moving their own widgets after a party event.
-- Skip the expensive grid layout on ordinary vitals packets.
function S.check()
  if S.waiting and icesus and icesus.mapper and icesus.mapper.booted and icesus.mapper.idMap then
    U.apply()
    return
  end
  if not S.plan then return end
  local h,p=S.hud,S.plan
  local panel=partyPanel()
  if not icesus or icesus.hud~=h or (panel~=nil)~=(p.party>0)
    or (panel and (panel.get_y()~=p.map or panel.get_x()~=p.x))
    or h.right.get_y()~=p.y or h.banner.get_width()~=p.x or h.banner.get_height()~=p.bannerHeight then
    U.apply()
  elseif h.bottom.get_width()~=p.x-(icesus.state.guild.stripW or 0) then
    bottom(h,p,icesus.hudLayout())
  end
end
function S.refreshMap()
  if not S.plan or S.refresh then return end
  S.refresh=tempTimer(0.15,function()
    S.refresh=nil
    if not S.plan then return end
    S.header()
    mapView()
  end)
end
on("gmcp.Room.Info",function()
  S.disconnected=false
  S.atlas.pan,S.atlas.preview=nil,false
  P.arrive(gmcp and gmcp.Room and gmcp.Room.Info)
  R.arrived()
  U.trail.arrived()
  S.refreshMap()
end)
on("gmcp.Party.Info",function()
  if not S.plan or S.checkTimer then return end
  S.checkTimer=tempTimer(0.06,function() S.checkTimer=nil;S.check() end)
end)

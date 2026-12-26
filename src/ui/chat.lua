-- Modules are concatenated into one script by build.py. Only IcesusUI is global.
local old=IcesusUI
local U={handlers={},widgets={},tabs={"all","chat","tells","party","reports","local"},
  feeds={},unread={},active="all",limit=250,mode="full"}
if old then
  U.feeds,U.active,U.mode,U.unread=old.feeds,old.active,old.mode,old.unread
  U.base,U.started=old.base,old.started
  old.stop()
end
old=nil
IcesusUI=U
local function on(event,fn)
  U.handlers[#U.handlers+1]=registerAnonymousEventHandler(event,fn)
end
local function label(key)
  local w=Geyser.Label:new({name="icesusui."..key,x=0,y=0,width=1,height=1})
  w:setFontSize(11)
  U.widgets[key]=w
  return w
end
local function place(w,x,y,width,height)
  w:move(x,y)
  w:resize(width,height)
end
local function clean(s)
  return (tostring(s or ""):gsub("%%%^[%w_]+%%%^",""):gsub("[\r\n]+"," "))
end
local colours={chat={120,196,255},tells={225,156,255},party={112,223,185},
  reports={255,198,102},["local"]={163,198,223}}
for _,key in ipairs(U.tabs) do
  U.feeds[key]=U.feeds[key] or {}
  U.unread[key]=U.unread[key] or 0
end

-- The core already prints the original event to All. Render other feeds as
-- plain text so angle brackets and colour-like strings stay literal.
function U.message(kind,p)
  if type(p)~="table" or type(p.text)~="string" or p.text=="" then return end
  local key,tag
  if kind=="tell" then key,tag="tells","tell"
  elseif kind=="speech" then key,tag="local",clean(p.kind or "say")
  elseif kind=="channel" then
    tag=clean(p.channel or "chat")
    local channel=tag:lower():gsub("[%s%-]+","_")
    if channel=="party_report" or channel=="party_reports" then key="reports"
    elseif channel=="party" then key="party"
    else key="chat" end
  else return end
  local own=p.self==1 or p.self==true
  local who=own and "you" or clean(p.talker)
  if p.kind=="emote" then who="" end
  return {key=key,tag=tag,own=own,who=who,text=clean(p.text),time=os.date("%H:%M")}
end
local function paint(m)
  local name=U.widgets.feed.name
  local function chunk(rgb,s)
    setFgColor(name,rgb[1],rgb[2],rgb[3])
    echo(name,s)
  end
  if not icesus.config or icesus.config.channelTimes~=false then
    chunk({133,149,173},m.time.." ")
  end
  chunk(colours[m.key],"["..m.tag.."] ")
  if m.who~="" then chunk(m.own and {153,175,197} or {248,211,139},m.who..": ") end
  chunk({216,225,238},m.text.."\n")
  resetFormat(name)
end
local function drawTab(key)
  local w=U.widgets[key]
  if not w then return end
  local active=key==U.active
  local n=U.unread[key]
  local badge=n>0 and (' <span style="color:#ffcf75">'..(n>99 and "99+" or n)..'</span>') or ""
  w:setStyleSheet("background:"..(active and "#20334c" or "#141e30")..
    ";border:none;border-bottom:2px solid "..(active and "#efbc64" or "#283c56")..
    ";color:"..(active and "#f4f8ff" or "#abc2da")..";")
  w:echo("<center><b>"..key:upper().."</b>"..badge.."</center>")
end
local function repaint()
  local f=U.widgets.feed
  clearWindow(f.name)
  local list=U.feeds[U.active]
  if #list==0 then
    setFgColor(f.name,140,161,184)
    echo(f.name,"Waiting for new messages in "..U.active..".\n")
    resetFormat(f.name)
  else
    for _,m in ipairs(list) do paint(m) end
  end
end
function U.receive(kind,packet)
  if U.mode=="off" then return end
  local m=U.message(kind,packet)
  if not m then return end
  local key=m.key
  local list=U.feeds[key]
  list[#list+1]=m
  if #list>U.limit then table.remove(list,1) end
  if U.saved and U.active==key then
    if #list==1 then clearWindow(U.widgets.feed.name) end
    paint(m)
  elseif not m.own then
    U.unread[key]=U.unread[key]+1
    if U.saved then drawTab(key) end
  end
end
function U.select(key,force)
  if not U.feeds[key] then return end
  local changed=U.active~=key
  U.active=key
  U.unread[key]=0
  if not U.saved then return end
  for _,k in ipairs(U.tabs) do drawTab(k) end
  local all,feed=U.saved.chat,U.widgets.feed
  if key=="all" then
    feed:hide()
    all:show()
  else
    all:hide()
    feed:show()
    if changed or force then repaint() end
  end
end
local function createWidgets(font)
  for _,key in ipairs(U.tabs) do
    local tab=key
    label(tab):setClickCallback(function() U.select(tab) end)
  end
  local toggle=label("toggle")
  toggle:setStyleSheet("background:#111c2e;color:#98caed;border:none;border-bottom:2px solid #283c56;")
  toggle:setClickCallback(function() U.command(U.mode=="compact" and "full" or "compact") end)
  local stats=label("session")
  stats:setFontSize(13)
  stats:setStyleSheet("background:#151f31;color:#dfeaf6;border:none;border-top:1px solid #354e69;padding-left:12px;")
  local f=Geyser.MiniConsole:new({name="icesusui.feed",x=0,y=0,width=400,height=100,
    autoWrap=true,fontSize=font,color="#0b101c"})
  U.widgets.feed=f
  f:setBufferSize(2000,200)
  f:hide()
end

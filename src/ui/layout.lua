-- The chat strip uses the remaining width after the sidebar is measured.
function U.plan(L,width,height,font,mode,bannerHeight)
  -- Keep chat size and automatic compact mode independent of header savings.
  local y=bannerHeight or L.T
  local w,room=width-L.R,height-L.T-L.B
  if w<620 or room<410 then return end
  local compact=mode=="compact" or room<570
  local lines=compact and 2 or 5
  local body=math.min(lines*math.ceil(font*1.7)+4,math.floor(room*0.22))
  local bar=30
  local tab=math.min(151,math.floor((w-94)/#U.tabs))
  return {x=L.stripX,y=y,w=w,bar=bar,tab=tab,body=body,top=y+bar+body,
    compact=compact,forced=room<570}
end
local function cancelReset()
  if U.resetTimer then killTimer(U.resetTimer) end
  U.resetTimer,U.confirmUntil=nil,nil
  if U.widgets.resetXP then U.widgets.resetXP:echo("<center><b>RESET</b></center>") end
end
local function pressReset(event)
  if event and event.button and event.button~="LeftButton" then return end
  if U.confirmUntil and getEpoch()<U.confirmUntil then U.command("resetxp");return end
  cancelReset()
  U.confirmUntil=getEpoch()+5
  U.widgets.resetXP:echo("<center><b>CONFIRM</b></center>")
  U.resetTimer=tempTimer(5,function() U.resetTimer=nil;cancelReset() end)
end
local function resetButton()
  local b=label("resetXP")
  b:setFontSize(9)
  b:setStyleSheet("background:#203149;color:#efbc64;border:1px solid #354e69;")
  b:setToolTip("Reset session EXP and timers. Keeps recent fights. Click again within 5 seconds to confirm.")
  cancelReset()
  return b
end
local function session(h,refresh)
  local column,enemy=h.right,h.enemyLabel
  local panel=U.widgets.session
  local offset=enemy.get_y()-column.get_y()+enemy.get_height()+6
  -- Parent to the moving column, including between resize events.
  local button=U.widgets.resetXP
  local showReset=S.plan and column.get_width()>=420 or false
  if panel.container~=column or U.offset~=offset or U.showReset~=showReset then
    refresh=true
    panel.x,panel.y=6,offset
    panel.width,panel.height=showReset and "100%-88" or "100%-12","100%-"..(offset+6)
    column:add(panel)
    if showReset then
      button=button or resetButton()
      button.x,button.y,button.width,button.height="100%-76",offset,70,panel.height
      column:add(button)
    elseif button then cancelReset();button:hide() end
    U.offset,U.showReset=offset,showReset
  end
  local xp=icesus.state and icesus.state.exp
  local current=xp and tonumber(xp.exp)
  if not U.base and not S.disconnected and current and (current>0 or (tonumber(xp.tnl) or 0)>0 or (tonumber(xp.tna) or 0)>0) then
    U.started,U.base=os.time(),current
  end
  if column.get_height()-offset<(S.plan and 42 or 96) or column.get_width()<250 then
    if not panel.hidden then panel:hide() end
    if button and not button.hidden then cancelReset();button:hide() end
    return
  end
  if panel.hidden then panel:show() end
  if showReset and (refresh or button.hidden) then
    if button.hidden then button:show() end
    -- A rebuilt HUD can keep the Geyser label but lose its native mouse binding.
    -- Replace it after attachment, not on every XP refresh.
    button:setClickCallback(pressReset)
    button:setDoubleClickCallback(pressReset)
  end
  local mins=math.floor((os.time()-(U.started or os.time()))/60)
  local net=U.base and current and string.format("%+d",current-U.base) or "pending"
  local text=string.format([[<span style="color:#efbc64;font-size:11pt"><b>SESSION</b></span><br>
    <span style="color:#a0bad5">Elapsed</span> &nbsp; %dh %02dm<br>
    <span style="color:#a0bad5">Net EXP</span> &nbsp; %s]],math.floor(mins/60),mins%60,net)
  if S.plan then
    text=string.format([[<span style="color:#efbc64"><b>SESSION</b></span> &nbsp; %dh %02dm &nbsp; · &nbsp; Net EXP &nbsp; %s]],math.floor(mins/60),mins%60,net)
    text='<span style="font-size:13px">'..text..'<br><span style="color:#76d6cf">'..X.totals(column.get_width()<520)..'</span></span>'
  end
  if U.last~=text then panel:echo(text);U.last=text end
end
local function release()
  cancelReset()
  S.release()
  for _,w in pairs(U.widgets) do w:hide() end
  local s=U.saved
  U.saved=nil
  if not s then return end
  if icesus and icesus.hud and icesus.hud.channels==s.chat then
    local c=s.chat
    c.x,c.y,c.width,c.height=s.x,s.y,s.width,s.height
    s.parent:add(c)
    setBorderTop(s.top)
  elseif Geyser.windowList[s.chat.name]==s.chat then
    Geyser:remove(s.chat)
  end
end
local function resumeWide()
  local wide=U.wide
  if wide and wide==iceWideChat then
    wide.set=U.wideSet
    wide.base,wide.started=U.base,U.started
    wide.set(U.wideMode)
  end
  U.wide=nil
end
local function pauseWide()
  if not iceWideChat or U.wide==iceWideChat then return end
  local wide=iceWideChat
  U.wide,U.wideSet,U.wideMode=wide,wide.set,wide.mode
  if not U.base then U.base,U.started=wide.base,wide.started end
  wide.set("off")
  wide.set=function(mode)
    if mode=="off" then U.wideMode="off" end
    U.command(mode)
  end
end
local function layout()
  local h=icesus and icesus.hud
  if U.mode=="off" then release();resumeWide();return end
  if U.saved and (not h or U.saved.chat~=h.channels) then release() end
  if not (h and h.channels and h.right and h.enemyLabel and icesus.hudLayout) then return end
  pauseWide()
  local L=icesus.hudLayout()
  local w,height=getMainWindowSize()
  local sidebarWidth,bannerHeight=S.arrange(h,L,w,height)
  if sidebarWidth then L.R=sidebarWidth end
  local font=h.channels:getFontSize()
  local p=U.plan(L,w,height,font,U.mode,bannerHeight)
  if not p then release();return end
  local c=h.channels
  local fresh=not U.saved
  if fresh then
    if c.container~=h.right then return end
    U.saved={chat=c,parent=h.right,x=c.x,y=c.y,width=c.width,height=c.height,top=getBorderTop()}
  end
  if not U.widgets.feed then createWidgets(font) end
  local f=U.widgets.feed
  if getBorderTop()~=p.top then setBorderTop(p.top) end
  for i,key in ipairs(U.tabs) do
    local tab=U.widgets[key]
    tab:setFontSize(p.tab<104 and 9 or 11)
    place(tab,p.x+(i-1)*p.tab,p.y,p.tab,p.bar)
    tab:show()
  end
  local toggle=U.widgets.toggle
  local used=#U.tabs*p.tab
  place(toggle,p.x+used,p.y,p.w-used,p.bar)
  toggle:echo("<center>"..(p.forced and "AUTO" or p.compact and "+ FULL" or "− COMPACT").."</center>")
  toggle:show()
  if fresh then
    c.x,c.y,c.width,c.height=p.x,p.y+p.bar,p.w,p.body
    Geyser:add(c)
  else place(c,p.x,p.y+p.bar,p.w,p.body) end
  place(f,p.x,p.y+p.bar,p.w,p.body)
  if U.font~=font then f:setFontSize(font) end
  U.select(U.active,fresh or U.width~=p.w or U.font~=font)
  U.width,U.font=p.w,font
  session(h,true)
end
local function fail(err)
  U.mode="off"
  release()
  resumeWide()
  echo("\n[IcesusUI] Restored previous layout. "..tostring(err).."\n")
end
function U.apply()
  local ok,err=pcall(layout)
  if not ok then fail(err) end
end
function U.command(arg)
  if arg=="fight" then C.report()
  elseif arg=="fights" then X.list()
  elseif arg=="xp" then X.report()
  elseif arg=="effects" then FX.report()
  elseif arg=="pins" then P.report()
  elseif arg=="trail" or arg=="pause" or arg=="resume" or arg=="cleartrail" then
    if arg=="pause" or arg=="resume" then T.pause(arg=="pause") end
    if arg=="cleartrail" then T.clear();E.render() end
    T.report()
  elseif arg=="atlas" or arg=="auto" or arg=="native" or arg=="north" or arg=="south" or arg=="east" or arg=="west"
    or arg=="center" or arg=="fit" or arg=="data" or arg=="map" or arg=="exits" then
    S.action(arg)
  elseif arg=="off" or arg=="compact" or arg=="full" or arg=="on" then
    if arg=="off" then T.pending=nil end
    U.mode=arg=="on" and "full" or arg
    U.apply()
  elseif arg=="reset" or arg=="resetxp" then
    cancelReset()
    if arg=="reset" then X.reset() else X.resetXP() end
    if arg=="reset" then U.apply()
    else
      if U.saved and icesus and icesus.hud then session(icesus.hud) end
      echo("main","\n[IcesusUI] Session EXP and timers reset. Recent fights kept.\n")
    end
  elseif U.feeds[arg] then
    if U.mode=="off" then U.mode="full";U.apply() end
    U.select(arg)
  else
    echo("\n[IcesusUI] "..U.mode.." / "..U.active.."   iui all | chat | tells | party | reports | local | compact | full | off | on | reset\nMap: iui exits | center | fit | data | map\nAtlas: iui atlas | pins | native | auto | north | east | south | west\nCombat: iui fight | fights | xp | resetxp | effects\nPassages: iui trail | pause | resume | cleartrail\n")
  end
end
local function schedule()
  R.hook()
  if U.pending then killTimer(U.pending) end
  U.pending=tempTimer(0.12,function() U.pending=nil;U.apply() end)
end
function U.stop()
  if U.liveMap then U.liveMap.stop() end
  U.treasure.stop()
  if FX.trigger then killTrigger(FX.trigger) end
  if C.woundTrigger then killTrigger(C.woundTrigger) end
  if X.trigger then killTrigger(X.trigger) end
  killTimer(C.timer)
  R.unhook()
  if T.trigger then killTrigger(T.trigger) end
  for _,id in ipairs(U.handlers) do killAnonymousEventHandler(id) end
  if U.pending then killTimer(U.pending) end
  if U.tick then killTimer(U.tick) end
  if S.refresh then killTimer(S.refresh) end
  if S.checkTimer then killTimer(S.checkTimer) end
  release()
  resumeWide()
  for _,w in pairs(U.widgets) do w.container:remove(w) end
  IcesusUI=nil
end
for _,event in ipairs({"sysLoadEvent","sysWindowResizeEvent","icesus.hudReady","sysInstallPackage"}) do on(event,schedule) end
on("sysUninstallPackage",function(_,name)
  if name=="IcesusUI" then U.stop() else schedule() end
end)
on("sysConnectionEvent",function()
  cancelReset()
  X.reset()
  schedule()
end)
on("sysDisconnectionEvent",function()
  FX.clear()
  cancelReset()
  X.reset()
  C.reset()
  C.draw()
  R.cancel()
  T.clear()
  S.disconnected=true
  P.previous=nil
  S.atlas.last,S.atlas.pan,S.atlas.preview=nil,nil,false
  mapView()
  S.header()
  E.render()
  for _,key in ipairs(U.tabs) do U.feeds[key]={};U.unread[key]=0 end
  U.select("all")
  if U.widgets.feed then clearWindow(U.widgets.feed.name) end
end)
local function watch(event,kind,group,field)
  on("gmcp."..event,function()
    local root=gmcp and gmcp[group]
    if group=="Comm" then root=root and root.Channel end
    U.receive(kind,root and root[field])
  end)
end
watch("Comm.Channel.Text","channel","Comm","Text")
watch("Comm.Channel.Tell","tell","Comm","Tell")
watch("Room.Speech","speech","Room","Speech")
U.tick=tempTimer(3,function()
  if not U.saved then return end
  local h=icesus and icesus.hud
  if not h or h.channels~=U.saved.chat or U.wide~=iceWideChat then schedule();return end
  S.check()
  if not U.saved then return end
  local ok,err=pcall(session,h)
  if not ok then fail(err) end
end,true)
if gmcp and gmcp.Room then P.arrive(gmcp.Room.Info) end
schedule()

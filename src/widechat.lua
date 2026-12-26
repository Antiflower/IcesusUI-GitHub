-- Presentation only. Keep the original console, history and channel routing.
local previous = iceWideChat
if previous then previous.stop() end
local ui = {mode=previous and previous.mode or "full", handlers={},
  base=previous and previous.base, started=previous and previous.started}
previous = nil
iceWideChat = ui

local function restore()
  if ui.title then ui.title:hide() end
  if ui.stats then ui.stats:hide() end
  local s = ui.saved
  ui.saved = nil
  if not s then return end
  -- Core rebuilds create a new console with the same Mudlet name.
  if icesus and icesus.hud and icesus.hud.channels == s.chat then
    s.chat.x,s.chat.y,s.chat.width,s.chat.height=s.rect.x,s.rect.y,s.rect.width,s.rect.height
    s.parent:add(s.chat)
    setBorderTop(s.top)
  elseif Geyser.windowList[s.chat.name] == s.chat then
    Geyser:remove(s.chat)
  end
end

local function session()
  local exp = icesus.state and icesus.state.exp
  local value = exp and tonumber(exp.exp)
  if value and (value > 0 or (tonumber(exp.tnl) or 0)>0 or (tonumber(exp.tna) or 0)>0) and not ui.base then
    ui.base, ui.started = value, os.time()
  end
  local minutes = math.floor((os.time() - (ui.started or os.time())) / 60)
  local delta = value and ui.base and string.format("%+d",value-ui.base) or "pending"
  local html = string.format([[<span style="color:#e6b961;font-size:10pt"><b>SESSION</b></span><br>
    <span style="color:#94abc5">Elapsed</span> &nbsp; %dh %02dm<br>
    <span style="color:#94abc5">Net EXP</span> &nbsp; %s]],math.floor(minutes/60),minutes%60,delta)
  if html ~= ui.last then ui.stats:echo(html); ui.last = html end
end

local function panel(name,css)
  local label = Geyser.Label:new({name="iceWide."..name,x=0,y=0,width=1,height=1})
  label:setStyleSheet("background-color:#161d30; color:#dae9fa; font-family:Consolas; padding-left:8px; border:none;"..css)
  return label
end

-- Keep the session label inside the same container as the target. Party Info
-- moves the entire column on join/leave without firing a window resize.
local function fitSession(h)
  local column, enemy = h.right, h.enemyLabel
  local y = enemy.get_y() - column.get_y() + enemy.get_height() + 6
  local free = column.get_height() - y - 6
  local visible = free >= 90 and column.get_width() >= 250
  if ui.stats.container ~= column or ui.offset ~= y then
    ui.stats.x, ui.stats.y = 6, y
    ui.stats.width, ui.stats.height = "100%-12", "100%-"..(y+6)
    column:add(ui.stats)
    ui.offset = y
  end
  if visible then
    if ui.stats.hidden then ui.stats:show() end
    session()
  elseif not ui.stats.hidden then
    ui.stats:hide()
  end
end

local function layout()
  local h = icesus and icesus.hud
  if ui.saved and (not h or h.channels ~= ui.saved.chat) then restore() end
  if ui.mode=="off" or not (h and h.channels and h.enemyLabel and h.right and icesus.hudLayout) then
    restore()
    return
  end
  local L = icesus.hudLayout()
  local w,height = getMainWindowSize()
  local width = w-L.R
  local room = height-L.B-L.T
  if width < 620 or room < 410 then restore(); return end
  local compact = ui.mode=="compact" or room < 570
  local lines = compact and 2 or 5
  local chatH = lines * math.ceil((tonumber(icesus.fontSizes.channels) or 13)*1.7) + 4
  chatH = math.min(chatH,math.floor(room*0.22))
  local top = L.T+22+chatH
  local chat = h.channels
  if not ui.saved then
    if chat.container ~= h.right then return end
    ui.saved = {chat=chat, parent=h.right, top=L.T,
      rect={x=chat.x,y=chat.y,width=chat.width,height=chat.height}}
  end
  if not ui.title then
    ui.title = panel("title","font-size:10pt; border-bottom:1px solid #b59650;")
    ui.title:setClickCallback(function()
      ui.set(ui.mode=="full" and "compact" or "full")
    end)
    ui.stats = panel("stats","font-size:13pt; border-top:1px solid #38465c;")
  end
  if getBorderTop() ~= top then setBorderTop(top) end
  ui.title:move(L.stripX,L.T)
  ui.title:resize(width,22)
  ui.title:echo('<b>CHANNELS</b> &nbsp; <span style="color:#a0b7cf">'..
    (room < 570 and "compact" or compact and "+ expand" or "− compact")..'</span>')
  ui.title:show()
  chat.x,chat.y,chat.width,chat.height=L.stripX,L.T+22,width,chatH
  Geyser:add(chat)
  fitSession(h)
end

local function apply()
  local ok,err = pcall(layout)
  if not ok then
    ui.mode="off"
    restore()
    echo("\n[Wide Chat] Layout disabled: "..tostring(err).."\n")
  end
end
function ui.set(mode)
  if mode=="reset" then ui.base=nil; ui.started=nil
  else ui.mode=mode end
  apply()
end
local function schedule()
  if ui.pending then killTimer(ui.pending) end
  ui.pending=tempTimer(0.12,function() ui.pending=nil; apply() end)
end
function ui.stop()
  for _,id in ipairs(ui.handlers) do killAnonymousEventHandler(id) end
  if ui.pending then killTimer(ui.pending) end
  if ui.tick then killTimer(ui.tick) end
  restore()
  for _,label in ipairs({ui.title,ui.stats}) do label.container:remove(label) end
  iceWideChat=nil
end
for _,event in ipairs({"sysLoadEvent","sysWindowResizeEvent","icesus.hudReady","sysInstallPackage"}) do
  table.insert(ui.handlers,registerAnonymousEventHandler(event,schedule))
end
table.insert(ui.handlers,registerAnonymousEventHandler("sysUninstallPackage",function(_,name)
  if name=="IcesusUI" then ui.stop() else schedule() end
end))
ui.tick=tempTimer(3,function()
  if ui.saved then
    if not icesus or not icesus.hud or icesus.hud.channels~=ui.saved.chat then schedule()
    else fitSession(icesus.hud) end
  end
end,true)
schedule()

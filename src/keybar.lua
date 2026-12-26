scion_keybar = scion_keybar or {}
local K = scion_keybar
if K.cleanup then K.cleanup() end
K.entries = {
  {key="F1", label=[[Momentum]], detail=[[Use the current combat momentum]]},
  {key="F3", label=[[Soul Rend]], detail=[[Soul Rend: lowest-health enemy; discover and save NPC aliases when needed]]},
  {key="F4", label=[[Fleshcraft]], detail=[[invoke fleshcraft]]},
  {key="F5", label=[[Darkness]], detail=[[invoke mantle of darkness]]},
  {key="F6", label=[[Presence]], detail=[[invoke presence of the dark master]]},
  {key="F7", label=[[Frenzy]], detail=[[invoke blood frenzy]]},
  {key="F8", label=[[Cursed blood]], detail=[[invoke cursed blood]]},
  {key="F9", label=[[Sacrifice]], detail=[[invoke blood sacrifice]]},
  {key="F10", label=[[Putrefy]], detail=[[invoke putrefy at next wounded enemy (battle order)]]},
  {key="F11", label=[[Bat form]], detail=[[invoke bat form]]},
}
function K.cleanup()
  if K.partyOwner and K.partyOwner.fitBanner == K.partyWrapper then
    K.partyOwner.fitBanner = K.partyOriginal
  end
  K.partyOwner, K.partyWrapper, K.partyOriginal = nil, nil, nil
  if K.timer then killTimer(K.timer); K.timer=nil end
  for _,id in ipairs(K.handlers or {}) do killAnonymousEventHandler(id) end
  K.handlers={}
  for _,label in ipairs(K.labels or {}) do label:hide(); label:delete() end
  K.labels={}
end
local function escape(text)
  return text:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")
end
-- Fit short names in the same six-column grid without splitting UTF-8.
local function fit(text,limit)
  if limit<=0 then return "" end
  local chars={}
  for ch in text:gmatch(".[\128-\191]*") do
    if #chars==limit then
      chars[limit]="…"
      break
    end
    chars[#chars+1]=ch
  end
  return table.concat(chars)
end
function K.hookParty()
  if not partyinfo or type(partyinfo.fitBanner) ~= "function" or partyinfo.fitBanner == K.partyWrapper then return end
  K.partyOwner, K.partyOriginal = partyinfo, partyinfo.fitBanner
  local original = K.partyOriginal
  K.partyWrapper = function(...)
    original(...)
    K.schedule()
  end
  partyinfo.fitBanner = K.partyWrapper
end
K.compact = {"Mom", "Rend", "Flesh", "Dark", "Pres", "Frenzy", "Blood", "Sacr", "Putrefy", "Bat"}
function K.layout()
  K.hookParty()
  local hud=icesus and icesus.hud
  if not hud or not hud.expGauge or not hud.banner or not Geyser then
    for _,label in ipairs(K.labels or {}) do label:hide() end
    return
  end
  local w=getMainWindowSize()
  local x=hud.expGauge:get_x()+hud.expGauge:get_width()+12
  local y=hud.expGauge:get_y()-3
  local right=math.min(w,hud.banner:get_x()+hud.banner:get_width())
  if partyinfo and partyinfo.state and partyinfo.state.inParty
      and partyinfo.config.mode ~= "floating" and partyinfo.hud and partyinfo.hud.panel then
    right=math.min(right,partyinfo.hud.panel:get_x())
  end
  local width=right-x-10
  local height=hud.banner:get_height()-y-6
  local sidebar=IcesusUI and IcesusUI.sidebar
  local plan=sidebar and sidebar.hud==hud and sidebar.plan
  if plan and plan.keyY then y,height=plan.keyY,plan.keyHeight end
  if width<180 or height<36 then
    for _,label in ipairs(K.labels or {}) do label:hide() end
    return
  end
  local columns=6
  local rows=math.ceil(#K.entries/columns)
  local cellW=width/columns
  local cellH=height/rows
  local palette=icesus.palette
  K.labels=K.labels or {}
  for i,entry in ipairs(K.entries) do
    local label=K.labels[i]
    if not label then
      label=Geyser.Label:new({name="scion.keybar."..i,x=0,y=0,width=10,height=10})
      K.labels[i]=label
      local index=i
      label:setClickCallback(function()
        local current=K.entries[index]
        if current and icesus_fkeys then
          icesus_fkeys.command(current.key=="F1" and "" or current.key)
        end
      end)
    end
    label:move(x+((i-1)%columns)*cellW,y+math.floor((i-1)/columns)*cellH)
    label:resize(cellW-4,cellH-3)
    label:setStyleSheet(string.format("background-color:%s; border:1px solid %s; border-radius:3px; color:%s; font-family:'DejaVu Sans Mono'; font-size:10px; padding:0px;",palette.bgPanel,palette.border,palette.text))
    local text=cellW>=100 and entry.label or (cellW>=55 and K.compact[i] or "")
    text=fit(text,math.floor((cellW-10)/6.1)-#entry.key-1)
    label:echo(string.format('<center><span style="color:%s;font-weight:bold">%s</span> %s</center>',palette.ice,entry.key,escape(text)))
    label:setToolTip(escape(entry.key.." "..entry.label.." - "..entry.detail.." · Click to edit keys"))
    label:show()
  end
end
function K.schedule()
  if K.timer then killTimer(K.timer) end
  K.timer=tempTimer(0.1,function() K.timer=nil;K.layout() end)
end
K.handlers={
  registerAnonymousEventHandler("sysWindowResizeEvent",K.schedule),
  registerAnonymousEventHandler("icesus.hudReady",K.schedule),
  registerAnonymousEventHandler("sysLoadEvent",K.schedule),
  registerAnonymousEventHandler("gmcp.Party.Info",K.schedule),
  registerAnonymousEventHandler("sysInstallPackage",K.schedule),
  registerAnonymousEventHandler("sysUninstallPackage",function(_,package)
    if package=="IcesusUI" then K.cleanup() end
  end)
}
K.schedule()

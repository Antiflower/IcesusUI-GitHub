-- The display owns a snapshot, never the roster used by Scion targeting.
local C={rows={},parts={},page=1}
U.encounter=C
local function elapsed(n)
  n=math.max(0,math.floor(n))
  return string.format("%02d:%02d",math.floor(n/60),n%60)
end
-- One continuous personal GMCP combat state can cover several kills or part of one.
local function combatTime(f,now)
  local seconds=(f.finish or now)-f.start
  if f.finish and seconds<1 then return "<1s" end
  return elapsed(seconds)
end
local function killTime(d)
  return "Kill time "..(d.duration or "—")
end
local function clip(s,n)
  if utf8 and utf8.sub then
    local piece=utf8.sub(s,1,n)
    if piece==s then return s end
    return utf8.sub(s,1,n-1).."…"
  end
  if #s<=n then return s end
  return s:sub(1,n-1):gsub("[\128-\255]+$","").."…"
end
local function readable(s)
  return type(s)=="string" and s:gsub("%c"," ") or ""
end
-- Wounds are conditions in the GMCP name suffix, independent of HP shape.
local function hasWound(raw)
  if scion_invokes and type(scion_invokes.isWounded)=="function" then
    return scion_invokes.isWounded({name=raw})
  end
  for tag in raw:lower():gmatch("%(([^()]+)%)") do
    for token in (tag:gsub(" and ",",")):gmatch("[^,]+") do
      if token:match("^%s*wounded%s*$") then return true end
    end
  end
  return false
end
local function woundMatch(e,key)
  local name=e.name:lower():gsub("%s+"," ")
  if name==key or name:match("^[^,]+")==key then return true end
  local aliases=scion_invokes and scion_invokes.aliases
  local entry=aliases and aliases[name]
  if entry and entry.confirmed and not entry.needsRefresh then
    if entry.alias==key then return true end
    for _,v in ipairs(entry.aliases or {}) do if v==key then return true end end
  end
  local base=name:match("^[^,]+") or name
  return base:sub(-#key-1)==" "..key or base:sub(1,#key+1)==key.." "
end
function C.woundLine(line,now)
  if not C.fight or type(line)~="string" then return end
  local who=line:match("^(.-) gets WOUNDED from the massive damage%.")
    or line:match("^You rip a gushing wound on (.-), who immediately looks")
  if not who or who=="" or #who>100 or who:find("[:%[%]<>]") then return end
  local key=who:lower():gsub("%s+"," ")
  if key=="you" or key:find(" says ") or key:find(" tells ") then return end
  local found
  for _,e in ipairs(C.rows) do
    if woundMatch(e,key) then
      if found then
        -- A short name can identify several enemies. Don't assign a slot.
        C.ambiguous={name=who,untilTime=now+3}
        return true
      end
      found=e
    end
  end
  if found and not found.wounded then found.pending=now+3;return true end
end
C.woundPattern=[[^(?:.{1,100} gets WOUNDED from the massive damage\.|You rip a gushing wound on .{1,100}, who immediately looks)]]
C.woundTrigger=tempRegexTrigger(C.woundPattern,function()
  if C.woundLine(matches[1],getEpoch()) then C.draw() end
end)
local function enemy(e)
  local raw=readable(e.name)
  local name,tags=raw,{}
  while true do
    local base,tag=name:match("^(.-)%s*(%([^()]+%))%s*$")
    if not base or base=="" then break end
    table.insert(tags,1,tag)
    name=base
  end
  name=name:gsub("%s+$",""):gsub(":$","")
  local hp=tonumber(e.hp)
  if hp and (hp<0 or hp>100) then hp=nil end
  return {name=name~="" and name or "Unknown",hp=hp,shape=readable(e.shape),
    tags=table.concat(tags," "),raw=raw,wounded=hasWound(raw)}
end
local function updateLow(f,v)
  if not f or not v then return end
  local hp,max=tonumber(v.hp),tonumber(v.maxhp) or tonumber(((gmcp.Char or {}).Maxstats or {}).maxhp)
  if hp and max and max>0 and hp>=0 and hp<=max then
    f.low=math.min(f.low or 100,math.floor(100*hp/max))
  end
end
function C.status(s,v,now)
  if type(s)~="table" then return end
  -- A fresh roster replaces every provisional observation, even on denial.
  C.ambiguous=nil
  if s.state=="combat" and not C.fight then
    C.fight={start=now,peak=0,deaths=0,earned=0,reports={}}
    C.page=1
  elseif C.fight and type(s.state)=="string" and s.state~="" and s.state~="combat" then
    C.fight.finish=now
    C.last,C.fight=C.fight,nil
    U.rewards.remember(C.last)
    C.page=1
  end
  local rows={}
  if type(s.enemies)=="table" then
    for _,e in ipairs(s.enemies) do
      if type(e)=="table" then rows[#rows+1]=enemy(e) end
    end
  elseif readable(s.enemy)~="" then rows[1]=enemy({name=s.enemy,hp=s.enemypct}) end
  C.rows=rows
  local f=C.fight
  if f then
    updateLow(f,v)
    f.peak=math.max(f.peak,#rows)
    if rows[1] and not f.first then f.first=rows[1].name end
  end
end
function C.reset()
  C.ambiguous=nil
  C.rows,C.fight,C.last,C.page={},nil,nil,1
end
local function summary(f)
  return string.format("Peak enemies  %d     ·     Deaths reported  %d     ·     Lowest HP  %s",
    f.peak,f.deaths,f.low and f.low.."%" or "—")
end
local function part(key,x,y,w,h,text,color,size,bg,tip)
  local l=C.parts[key]
  if not l then
    l=label("fight"..key)
    C.parts[key]=l
    l:setClickCallback(function()
      if C.recap and #C.recap.reports>1 then
        C.recap.selected=C.recap.selected%#C.recap.reports+1
        C.draw()
      elseif (C.pages or 1)>1 then C.page=C.page%C.pages+1;C.draw() end
    end)
  end
  local rect=table.concat({x,y,w,h},",")
  if l.container~=C.parent then
    l.x,l.y,l.width,l.height=x+6,y+162,w,h
    C.parent:add(l)
  elseif rect~=l.fightRect then place(l,x+6,y+162,w,h) end
  l.fightRect=rect
  local style="background:"..bg..";border:none;color:"..color..";font-family:'Segoe UI';font-size:"..size.."px;"
  if l.fightStyle~=style then l:setStyleSheet(style);l.fightStyle=style end
  if text~=l.fightText then l:echo(text);l.fightText=text end
  if tip~=l.fightTip then l:setToolTip(escape(tip or ""));l.fightTip=tip end
  if not l.used then l:show() end
  l.used,l.current=true,true
end
function C.release()
  for _,l in pairs(C.parts) do l:hide();l.used=false end
  if C.original and not C.wasHidden then C.original:show() end
  C.original,C.parent=nil,nil
end
local function center(s) return "<center>"..s.."</center>" end
local function bold(s) return "<b>"..escape(s).."</b>" end
local function bar(i,x,y,w,h,pct,bg)
  local n=pct and math.floor(w*pct/100+0.5) or 0
  local color=(pct or 0)>60 and "#55c6a0" or (pct or 0)>25 and "#efb755" or "#f06b72"
  if n>0 then part("fill"..i,x,y,n,h,"",bg,1,color) end
  if n<w then part("rest"..i,x+n,y,w-n,h,"",bg,1,"#303b51") end
end
function C.draw(now)
  local p=S.plan
  if not p or not C.parent then return end
  now=now or getEpoch()
  local w,h=p.width-12,p.target
  local rows,f=C.rows,C.fight
  local n=#rows
  local recap=not f and n==0 and C.last and now-C.last.finish<60 and C.last
  local title=f and "MY COMBAT" or recap and "LAST FIGHT" or n>0 and "TARGETS" or "ENCOUNTER"
  local timer=f and combatTime(f,now) or recap and "My combat "..combatTime(recap) or ""
  local bg,bright,muted="#141d30","#e6eef9","#abbed6"
  local accent=f and "#ffc675" or "#76d6cf"
  local foot=f and h>=142 and 26 or 0
  local area=h-30-foot
  local capacity=math.max(1,math.floor(area/32))
  C.pages=math.max(1,math.ceil(n/capacity))
  C.page=math.min(C.page,C.pages)
  local count=n==1 and "1 enemy" or n.." enemies"
  if C.pages>1 then count=count.."    ·    "..C.page.."/"..C.pages.."  ›" end
  local X=U.rewards
  local hint=C.pages>1 and "Click for the next page" or "iui fight shows encounter details"
  if C.ambiguous and C.ambiguous.untilTime<=now then C.ambiguous=nil end
  if C.ambiguous then
    hint=C.ambiguous.name.." may be wounded. Waiting for GMCP to identify the enemy."
    count="WOUND?  ·  "..n.." enemies"
  end
  if recap and #recap.reports>1 then hint="Click to cycle death reports. Type iui fight for all." end
  part("base",0,0,w,h,"",bright,1,bg,hint)
  local earned=f and f.earned>0 and (" &nbsp; +"..X.num(f.earned).." EXP") or ""
  part("header",0,0,w-192,28,"&nbsp; "..bold(title).." &nbsp; "..escape(timer)..earned,accent,w<480 and 12 or 14,"#202e46",hint)
  part("count",w-192,0,192,28,center(bold((f or n>0) and count or recap and "+"..X.num(recap.earned).." EXP" or "Idle")),muted,13,"#202e46",hint)
  if foot>0 then part("foot",0,h-foot,w,foot,center(escape(summary(f))),muted,12,"#1c283e") end
  if recap then
    local d=recap.reports[recap.selected or 1]
    local titleText=d and d.name or recap.first or "Encounter"
    local page=d and string.format("Report %d/%d",recap.selected,#recap.reports) or "Encounter"
    local tip=d and X.details(d).."  ·  "..hint or hint
    local top=30+math.max(0,math.floor((area-122)/2))
    local line=area>=118 and 28 or math.floor(area/3)
    local detail=d and X.mix(d) or "No damage report received"
    local duration=d and ("   ·   "..killTime(d)) or ""
    local limit=math.max(10,math.min(26,math.floor(w/8.5)-#page-#duration-2))
    part("result",0,top,w,line,center(bold(clip(titleText,limit)).." &nbsp; "..escape(page..duration)),bright,14,bg,tip)
    part("mix",0,top+line,w,line,center(escape(clip(detail,math.floor(w/8.6)))),accent,13,bg,tip)
    part("stats",0,top+2*line,w,line,center(escape(d and X.splitText(d) or summary(recap))),muted,12,bg,tip)
    if area>=118 then
      local note=d and ("Report EXP  "..X.num(tonumber((d.reportXP:gsub(",","")))).."    ·    ") or ""
      note=note..(#recap.reports>1 and "Click for next report  ›" or "iui fight for details")
      part("rate",0,top+3*line,w,line,center(escape(note)),bright,13,"#1c283e",hint)
    end
  elseif n==0 then
    local text=f and "Waiting for target update" or "No active enemies"
    part("empty",0,30,w,area,center(bold(text)),muted,15,bg,text)
  else
    local first=(C.page-1)*capacity+1
    local shown=math.min(capacity,n-first+1)
    local rh=math.floor(area/shown)
    for i=1,shown do
      local e=rows[first+i-1]
      local y=30+(i-1)*rh
      local pct=e.hp and math.floor(e.hp).."%" or "—"
      local detail=e.shape..(e.tags~="" and "  "..e.tags or "")
      local tip=e.raw.."  "..pct.."  "..e.shape..(C.pages>1 and "\n"..hint or "")
      local fill=i%2==1 and bg or "#1a253a"
      local large=n==1 and rh>=90
      local lines=rh>=58
      local font=large and 18 or 14
      local lineH=large and 30 or 22
      local top=y+math.max(0,math.floor((rh-(large and 81 or lines and 54 or 30))/2))
      local limit=math.floor((w-86)/(font*0.77))
      if e.pending and e.pending<=now then e.pending=nil end
      local badge=e.wounded and "WOUNDED" or e.pending and "WOUNDED?"
      local reserve=badge and 100 or 0
      if badge then
        limit=math.floor((w-86-reserve)/(font*0.77))
        tip=tip..(e.wounded and "\nWound confirmed by GMCP" or "\nWound reported in text, waiting for GMCP")
      end
      part("row"..i,0,y,w,rh,"",bright,1,fill,tip)
      part("name"..i,10,top,w-84-reserve,lineH,bold(clip(e.name,limit)),bright,font,fill,tip)
      if badge then
        part("wound"..i,w-172,top,98,lineH,center(bold(badge)),e.wounded and "#ffd2d5" or "#ffe4ac",
          12,e.wounded and "#792d42" or "#654619",tip)
      end
      part("pct"..i,w-74,top,72,lineH,center(bold(pct)),bright,font,fill,tip)
      if lines then
        part("detail"..i,10,top+lineH,w-20,large and 26 or 18,
          escape(clip(detail,math.floor((w-24)/10))),muted,large and 14 or 12,fill,tip)
      end
      bar(i,10,top+(large and 62 or lines and 44 or 23),w-20,large and 13 or lines and 6 or 4,e.hp,fill)
    end
  end
  for _,l in pairs(C.parts) do
    if l.used and not l.current then l:hide();l.used=false end
    l.current=nil
  end
  C.recap=recap
end
function C.attach(h)
  if C.original~=h.enemyLabel then
    C.release()
    C.original,C.wasHidden=h.enemyLabel,h.enemyLabel.hidden
    C.parent=h.right
  end
  C.original:hide()
  C.draw()
end
function C.report()
  local f=C.fight or C.last
  if not f then echo("\n[Encounter] No fight recorded this session.\n");return end
  echo("\n["..(C.fight and "Combat" or "Last fight").."] Personal combat "..combatTime(f,getEpoch()).."  "..summary(f).."\n")
  echo("Fight EXP  +"..U.rewards.num(f.earned).."   ·   "..U.rewards.totals().."\n")
  for i,d in ipairs(f.reports) do
    echo(i..". "..U.rewards.details(d).."\n")
  end
  for _,e in ipairs(C.rows) do echo(e.raw.."   "..(e.hp and e.hp.."%" or "—").."   "..e.shape.."\n") end
end
on("gmcp.Char.Status",function()
  R.combatStatus(gmcp.Char.Status)
  C.status(gmcp.Char.Status,gmcp.Char.Vitals,getEpoch())
  C.draw()
  U.effects.status(gmcp.Char.Status)
end)
on("gmcp.Char.Vitals",function()
  if C.fight then updateLow(C.fight,gmcp.Char.Vitals) end
end)
on("gmcp.Char.EnemyDeath",function()
  local d=gmcp.Char.EnemyDeath
  if C.fight and d and readable(d.name)~="" then
    C.ambiguous=nil
    for _,e in ipairs(C.rows) do if woundMatch(e,d.name:lower()) then e.pending=nil end end
    C.fight.deaths=C.fight.deaths+1;C.draw()
  end
end)
C.timer=tempTimer(1,function() if C.fight or C.recap then C.draw() end end,true)

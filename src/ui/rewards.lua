-- Fresh GMCP awards are the sole source of earned EXP. Report EXP is context.
local X={earned=0,started=getEpoch(),awards=0,history={}}
U.rewards=X
function X.resetXP()
  X.earned,X.started,X.awards=0,getEpoch(),0
  -- Net EXP and earned EXP must start fresh together, including on reconnect.
  U.base,U.started=nil,nil
  if iceWideChat then iceWideChat.base,iceWideChat.started=nil,nil end
end
function X.reset()
  X.resetXP()
  X.pending,X.split,X.history=nil,nil,{}
end
function X.num(n)
  local digits=string.format("%.0f",n or 0)
  return (digits:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))
end
function X.rate(now)
  local seconds=now-X.started
  if seconds<60 then return "—" end
  return X.num(X.earned*3600/seconds)
end
function X.totals(compact)
  local now=getEpoch()
  local mins=math.max(0,math.floor((now-X.started)/60))
  local totals=string.format("Earned EXP  %s   ·   EXP/hour  %s",X.num(X.earned),X.rate(now))
  if compact then return totals end
  return totals..string.format("   ·   %dh %02dm tracked",math.floor(mins/60),mins%60)
end
function X.report()
  echo("\n[EXP] "..X.totals().."   |   "..X.awards.." awards in "..elapsed(getEpoch()-X.started).." (mm:ss)\n")
end
function X.remember(f)
  table.insert(X.history,1,f)
  if #X.history>10 then table.remove(X.history) end
end
function X.list()
  X.report()
  for i,f in ipairs(X.history) do
    echo(string.format("%d. %s   Personal combat %s   +%s EXP   %d deaths reported\n",i,
      f.first or "Encounter",combatTime(f),X.num(f.earned),f.deaths))
    for j,d in ipairs(f.reports) do
      echoLink("   "..j..". "..d.name.."  "..killTime(d).."\n",
        string.format("IcesusUI.rewards.selectKill(%.17g,%d)",f.start,j),"Show this kill's damage and EXP")
    end
  end
end
local function encounter(now)
  if C.fight then return C.fight end
  local f=C.last
  if f and now>=f.finish and now-f.finish<=2 and (f.deaths>0 or #f.reports>0) then return f end
end
function X.gain(amount,now)
  local n=tonumber(amount)
  if not n or n<=0 or n~=math.floor(n) then return end
  X.earned,X.awards=X.earned+n,X.awards+1
  local f=encounter(now)
  if f then f.earned=f.earned+n end
end
function X.selectKill(start,index)
  for _,f in ipairs(X.history) do
    if f.start==start and f.reports[index] then
      f.selected=index
      C.draw()
      echo("\nPersonal combat "..combatTime(f).."\n"..X.details(f.reports[index]).."\n")
      return
    end
  end
  echo("\n[IcesusUI] This kill is no longer in recent fights.\n")
end
function X.splitText(d)
  if not d.share then return end
  return "Share "..X.num(d.share)..(d.bonus and "  +  Bonus "..X.num(d.bonus).."  =  "..X.num(d.share+d.bonus) or "").." EXP"
end
function X.details(d)
  local rows={d.name.."   "..killTime(d).."   ·   Report EXP "..d.reportXP}
  if d.share then rows[#rows+1]="   "..X.splitText(d) end
  if #d.parts>0 then rows[#rows+1]="   "..table.concat(d.parts,"   ") end
  for _,a in ipairs(d.contributors or {}) do
    local role=a.self and " (you)" or a.owner and " (companion)" or ""
    rows[#rows+1]="   "..a.name..role.."   "..a.total.."% of damage   ·   "..table.concat(a.parts,"   ")
  end
  return table.concat(rows,"\n")
end
function X.mix(d)
  if not d.contributors or #d.contributors==0 then return table.concat(d.parts,"   ·   ") end
  local shares={}
  for _,a in ipairs(d.contributors) do
    if a.self then return "You "..a.total.."%   ·   "..table.concat(a.parts,"   ·   ") end
    shares[#shares+1]=a.name.." "..a.total.."%"
  end
  return table.concat(shares,"   ·   ")
end
-- Consume complete framed reports only. Some instant deaths omit duration.
function X.line(line,now)
  -- Text labels the awards. Only Char.ExpGain adds to the counters.
  local share=line:match("^You gain ([%d,]+) experience as your party share%.%s*$")
  if share then
    local f=encounter(now)
    X.split=f and {fight=f,time=now,share=tonumber((share:gsub(",","")))} or nil
    return
  end
  local bonus=line:match("^You gain ([%d,]+) bonus experience for being in a nice party%.%s*$")
  if bonus then
    if X.split then X.split.bonus=tonumber((bonus:gsub(",",""))) end
    return
  end
  local name,xp=line:match("^|%s*(.-)'s death report %(([%d,]+) exp%).-|%s*$")
  if name then
    local f=encounter(now)
    local s=X.split
    X.split=nil
    X.pending=f and {fight=f,name=name,reportXP=xp,parts={},contributors={},time=now} or nil
    if f and s and s.fight==f and now-s.time<=3 then X.pending.share,X.pending.bonus=s.share,s.bonus end
    return
  end
  local d=X.pending
  if not d then return end
  if now-d.time>3 or (d.fight~=C.fight and d.fight~=C.last) then X.pending=nil;return end
  if line:match("^|%-+|%s*$") then d.body=true;return end
  if not d.body then X.pending=nil;return end
  if line:match("^\96%-+'%s*$") then
    X.pending=nil
    if d.actor or (#d.parts==0 and #d.contributors==0) then return end
    local f=d.fight
    d.fight=nil
    if #f.reports>=100 then table.remove(f.reports,1) end
    f.reports[#f.reports+1]=d
    f.selected=#f.reports
    return true
  end
  if line:match("^|%s*|%s*$") then return end
  local duration=line:match("^|%s*Duration of the kill:%s*([%d%.hms: ]+)%s*|%s*$")
  if duration then d.duration=duration:gsub("%s+$",""):gsub("%.$","");return end
  local kind,pct=line:match("^|%s*([%a][%a '%-]-)%s*%((%d+)%%%)%s*%**%s*|%s*$")
  local a=d.actor
  local parts=a and a.parts or d.parts
  if kind and tonumber(pct)<=100 and a and kind=="Total" then
    a.total=tonumber(pct)
    d.contributors[#d.contributors+1]=a
    d.actor=nil
  elseif kind and tonumber(pct)<=100 and #parts<24 and (a or #d.contributors==0) then
    parts[#parts+1]=kind.." "..pct.."%"
  else
    local who=line:match("^|%s*([%a][%w '%-%.]-)%s*|%s*$")
    if not who or a or #d.parts>0 or #d.contributors>=64 then X.pending=nil;return end
    local me=gmcp and gmcp.Char and gmcp.Char.Base and gmcp.Char.Base.name
    d.actor={name=who,owner=who:match("^(.-)'s .+"),self=me and who:lower()==me:lower(),parts={}}
  end
end
X.pattern=[[^(?:\|[^\r\n]{1,255}\||\x60-{8,}'|You gain [\d,]+ (?:experience as your party share|bonus experience for being in a nice party)\.)\s*$]]
X.trigger=tempRegexTrigger(X.pattern,function()
  if X.line(matches[1],getEpoch()) then C.draw() end
end)
on("gmcp.Char.ExpGain",function()
  local e=gmcp.Char.ExpGain
  if type(e)=="table" then X.gain(e.amount,getEpoch());C.draw() end
end)

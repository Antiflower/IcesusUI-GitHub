-- GMCP carries a subset of the effects shown by the game's effects command.
local FX={history={},groups={},recent={}}
U.effects=FX
local function effectKey(name)
  return (name:lower():gsub("%s*%([^()]*%)$",""))
end
local function ended(name,source)
  local key,now=effectKey(name),getEpoch()
  if FX.list then FX.list[key]=nil end
  if FX.recent[key] and now-FX.recent[key]<5 then return end
  FX.recent[key]=now
  local time=os.date("%H:%M:%S")
  table.insert(FX.history,1,time.."  "..name.."  ("..source..")")
  if #FX.history>20 then table.remove(FX.history) end
  if U.mode=="off" then return end
  local msg=(source=="list comparison" and "No longer listed: " or "Effect ended: ")..name
  setFgColor("main",255,198,102)
  echo("main","\n["..time.."] "..msg.."\n")
  resetFormat("main")
  U.receive("channel",{channel="party_report",talker="Effects",text=msg})
end
function FX.clear()
  FX.groups,FX.recent,FX.list,FX.pending={},{},nil,nil
end
function FX.status(s)
  if type(s)~="table" then return end
  for _,field in ipairs({"effects","karmas","stealth"}) do
    local values=s[field]
    if type(values)=="table" then
      local current,old={},FX.groups[field]
      local valid=true
      for i,v in pairs(values) do
        if type(i)~="number" or type(v)~="string" or v=="" then valid=false;break end
        local name=(field=="karmas" and "Karma " or "")..v
        current[effectKey(name)]=name
      end
      if valid then
        FX.groups[field]=current
        for key,name in pairs(old or {}) do
          if not current[key] then ended(name,"GMCP") end
        end
        for key in pairs(current) do
          if old and not old[key] then FX.recent[key]=nil end
        end
      end
    end
  end
end
local endings={
  ["Your overpowering presence fades away."]="Presence of the dark master",
  ["You feel weaker as the power of Earth leaves you."]="Power of earth",
  ["You feel a loss as gift of elements ceases to affect you."]="Gift of elements"
}
function FX.line(line)
  line=line:gsub("%s+$","")
  if endings[line] then ended(endings[line],"message");return end
  if line=="Beneficial effects affecting you:" then
    FX.pending={time=getEpoch(),items={}}
    return
  end
  local p=FX.pending
  if not p then return end
  if getEpoch()-p.time>3 then FX.pending=nil;return end
  if line=="No visible harmful effects affect you." or line=="Harmful effects affecting you:" then
    FX.pending=nil
    if not next(p.items) then return end
    local old=FX.list
    FX.list=p.items
    for key,name in pairs(old or {}) do
      if not p.items[key] then ended(name,"list comparison") end
    end
    return
  end
  local name=line:match("^ ([%a].*)$")
  if name then
    name=name:gsub(" %(%d[%dhms ]*%)$","")
    p.items[effectKey(name)]=name
  end
end
function FX.report()
  local active={}
  for _,group in pairs(FX.groups) do
    for _,name in pairs(group) do active[#active+1]=name end
  end
  table.sort(active)
  echo("main","\n[Effects] GMCP currently shows "..(#active>0 and table.concat(active,", ") or "no effects")..".\n")
  echo("main","Recent endings and removals (newest first)\n")
  if #FX.history==0 then echo("main","None observed yet.\n") end
  for _,row in ipairs(FX.history) do echo("main",row.."\n") end
end
FX.trigger=tempRegexTrigger([[^(?:Your overpowering presence fades away\.|You feel weaker as the power of Earth leaves you\.|You feel a loss as gift of elements ceases to affect you\.|(?:Beneficial|Harmful) effects affecting you:|No visible harmful effects affect you\.| [A-Za-z][^|\r\n]{0,120})\s*$]],function()
  FX.line(matches[1])
end)
FX.status(gmcp and gmcp.Char and gmcp.Char.Status)
on("sysConnectionEvent",FX.clear)

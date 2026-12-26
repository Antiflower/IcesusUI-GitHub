-- Built-ins and user bindings share one physical key per occupied slot.
if icesus_fkeys then icesus_fkeys.cleanup() end
local F = {handlers={}, keys={}, entries={}, active={}}
icesus_fkeys = F
local names = {gaesati="Gaesati",scion="Scion",custom="Custom"}
local modes = {"gaesati","scion","custom"}
local defaults = {gaesati={},scion={},custom={}}
local momentum = {key="F1",label="Momentum",short="Mom",detail="Use the current combat momentum"}
local function preset(mode,n,label,short,cmd,detail,action)
  defaults[mode][n]={key="F"..n,label=label,short=short,cmd=cmd,detail=detail or cmd,action=action}
end
local function roar(n,label,short,text,hint)
  local cmd="roar "..text
  preset("gaesati",n,label,short,cmd,cmd.." - "..hint)
end
roar(3,"Carnage","Cry","cry for carnage","Trigger pack tactics")
roar(4,"Screech","Scr","ear-splitting screech","Damage foes")
roar(5,"Gorehowl","Gore","gorehowl","Strengthen and extend wounds")
roar(6,"Terror","Fear","howl of terror","Make foes cower")
roar(7,"Shelter","Heal","sheltering growl","Increase party heartbeat")
roar(8,"Stampede","Rush","stampeding roar","Drive the party to attack")
roar(9,"Bellow","Bell","unnerving bellow","Weaken natural defences")
preset("scion",3,"Soul Rend","Rend",nil,"Use Scion Soul Rend targeting",function() scion_invokes.soulRend() end)
preset("scion",4,"Fleshcraft","Flesh","invoke fleshcraft")
preset("scion",5,"Darkness","Dark","invoke mantle of darkness")
preset("scion",6,"Presence","Pres","invoke presence of the dark master")
preset("scion",7,"Frenzy","Frenzy","invoke blood frenzy")
preset("scion",8,"Cursed blood","Blood","invoke cursed blood")
preset("scion",9,"Sacrifice","Sacr","invoke blood sacrifice")
preset("scion",10,"Putrefy","Putrefy",nil,"Use Scion Putrefy targeting",function() scion_invokes.putrefy() end)
preset("scion",11,"Bat form","Bat","invoke bat form")

local function say(s) echo("\n[F-keys] "..s.."\n") end
local function slot(s)
  local n=tonumber(tostring(s):match("^[Ff]?(%d+)$"))
  if n and n>=2 and n<=12 then return n end
end
local function valid(text)
  return type(text)=="string" and text:find("%S") and not text:find("%c")
end
local function copy(t)
  local result={}
  for k,v in pairs(t or {}) do result[k]=v end
  return result
end

-- The first line also accepts the old, selection-only file. All remaining
-- fields are plain text. A row with just a layout and a key means unbound.
local path=getMudletHomeDir().."/icesus-fkeys.txt"
local bindings={gaesati={},scion={},custom={}}
local function decode(data)
  local first=true
  local mode,sets=nil,{gaesati={},scion={},custom={}}
  for line in data:gmatch("[^\r\n]+") do
    if first then
      assert(names[line])
      mode,first=line,false
    else
      local fields={}
      for field in (line.."\t"):gmatch("([^\t]*)\t") do
        assert(valid(field))
        fields[#fields+1]=field
      end
      local group=table.remove(fields,1)
      local n=slot(table.remove(fields,1))
      assert(sets[group] and n and sets[group][n]==nil)
      local label=table.remove(fields,1)
      assert(not label or #fields>0 or defaults[group][n])
      sets[group][n]=label and {label=label,commands=fields} or false
    end
  end
  assert(mode)
  return mode,sets
end
local function readFile(name)
  local f=io.open(name,"rb")
  if not f then return end
  local data=f:read("*a")
  f:close()
  return data
end
local damaged=false
F.mode="gaesati"
local data=readFile(path)
if data then
  local ok,mode,sets=pcall(decode,data)
  if ok then F.mode,bindings=mode,sets
  else
    damaged=true
    say("Cannot read icesus-fkeys.txt. Check the file and its .bak copy before editing.")
  end
end
local function save(mode,sets)
  if damaged then say("Restore icesus-fkeys.txt and reload before saving.") return false end
  local lines={mode}
  for _,group in ipairs(modes) do
    for n=2,12 do
      local value=sets[group][n]
      if value~=nil then
        local fields={group,tostring(n)}
        if value then
          fields[3]=value.label
          for _,cmd in ipairs(value.commands) do fields[#fields+1]=cmd end
        end
        lines[#lines+1]=table.concat(fields,"\t")
      end
    end
  end
  local tmp,backup=path..".tmp",path..".bak"
  local function write()
    local text=table.concat(lines,"\n").."\n"
    decode(text)
    local f=assert(io.open(tmp,"wb"))
    local ok,err=f:write(text)
    assert(f:close())
    assert(ok,err)
    assert(readFile(tmp)==text)
    local existing=io.exists(path)
    if existing then
      if io.exists(backup) then assert(os.remove(backup)) end
      assert(os.rename(path,backup))
    end
    if not os.rename(tmp,path) then
      if existing then assert(os.rename(backup,path)) end
      error("Could not replace icesus-fkeys.txt")
    end
  end
  local ok,err=pcall(write)
  if not ok then say("Changes were not saved. "..tostring(err)) end
  return ok
end

local function resolve(mode,n)
  local base,edit=defaults[mode][n],bindings[mode][n]
  if edit==nil then return base end
  if not edit then return end
  -- An empty command list keeps the original action, including Scion targeting.
  local entry=#edit.commands==0 and copy(base) or {
    key="F"..n,commands=edit.commands,detail=table.concat(edit.commands,"  →  ")}
  entry.label,entry.short=edit.label,edit.label
  return entry
end
function F.press(n)
  local entry=F.active[n]
  if not entry or icesus_fkeys~=F then return end
  if entry.commands then
    for _,cmd in ipairs(entry.commands) do
      if F.active[n]~=entry or icesus_fkeys~=F then break end
      expandAlias(cmd,false)
    end
  elseif entry.action then entry.action()
  else send(entry.cmd) end
end
local function refreshBar()
  local K=scion_keybar
  if not K or not K.entries or not K.schedule then return end
  if K.entries~=F.entries then F.original,F.short=K.entries,K.compact end
  K.entries,K.compact=F.entries,{}
  for i,entry in ipairs(F.entries) do K.compact[i]=entry.short end
  for i,label in ipairs(K.labels or {}) do if i>#K.entries then label:hide() end end
  K.schedule()
end
local function apply(mode)
  if F.mode=="scion" and mode~="scion" and scion_invokes and scion_invokes.resetEncounter then scion_invokes.resetEncounter() end
  F.mode=mode
  enableKey("F1 - use attack of opportunity")
  for i=#F.entries,1,-1 do F.entries[i]=nil end
  F.entries[1]=momentum
  for n=2,12 do
    local entry=resolve(mode,n)
    F.active[n]=entry
    if entry then
      F.entries[#F.entries+1]=entry
      if not F.keys[n] then
        local key=n
        F.keys[n]=tempKey(mudlet.key[entry.key],function() F.press(key) end)
      end
    elseif F.keys[n] then
      killKey(F.keys[n])
      F.keys[n]=nil
    end
  end
  refreshBar()
end
function F.cleanup()
  for _,id in ipairs(F.handlers) do killAnonymousEventHandler(id) end
  for _,id in pairs(F.keys) do killKey(id) end
  if scion_keybar and F.original then
    scion_keybar.entries,scion_keybar.compact=F.original,F.short
    for i,label in ipairs(scion_keybar.labels or {}) do if i>#F.original then label:hide() end end
    scion_keybar.schedule()
  end
  icesus_fkeys=nil
end
F.handlers={
  registerAnonymousEventHandler("sysLoadEvent",function() apply(F.mode) end),
  registerAnonymousEventHandler("sysInstallPackage",function(_,name)
    if name=="IcesusUI" then refreshBar() end
  end),
  registerAnonymousEventHandler("sysUninstallPackage",function(_,name)
    if name=="IcesusUI" then F.cleanup() end
  end)
}
apply(F.mode)

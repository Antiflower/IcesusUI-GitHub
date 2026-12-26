if icesus_fkeys then icesus_fkeys.cleanup() end
local F = {handlers={}, keys={}, entries={}}
icesus_fkeys = F
local path = getMudletHomeDir().."/icesus-fkeys.txt"
local file = io.open(path,"r")
F.mode = file and file:read("*l") == "scion" and "scion" or "gaesati"
if file then file:close() end
local rows = {
  {"Momentum","Mom",nil,"Use the current combat momentum"},
  {"Carnage","Cry","cry for carnage","Trigger pack tactics"},
  {"Screech","Scr","ear-splitting screech","Damage foes"},
  {"Gorehowl","Gore","gorehowl","Strengthen and extend wounds"},
  {"Terror","Fear","howl of terror","Make foes cower"},
  {"Shelter","Heal","sheltering growl","Increase party heartbeat"},
  {"Stampede","Rush","stampeding roar","Drive the party to attack"},
  {"Bellow","Bell","unnerving bellow","Weaken natural defences"}
}
local scionRows = {
  rows[1],
  {"Soul Rend","Rend","soulRend","Use Scion Soul Rend targeting"},
  {"Fleshcraft","Flesh","invoke fleshcraft"},
  {"Darkness","Dark","invoke mantle of darkness"},
  {"Presence","Pres","invoke presence of the dark master"},
  {"Frenzy","Frenzy","invoke blood frenzy"},
  {"Cursed blood","Blood","invoke cursed blood"},
  {"Sacrifice","Sacr","invoke blood sacrifice"},
  {"Putrefy","Putrefy","putrefy","Use Scion Putrefy targeting"},
  {"Bat form","Bat","invoke bat form"}
}
local layouts={}
for mode,list in pairs({gaesati=rows,scion=scionRows}) do
  local layout={entries={},compact={}}
  layouts[mode]=layout
  for i,row in ipairs(list) do
    local cmd=row[3]
    if cmd and mode=="gaesati" then cmd="roar "..cmd end
    local detail=row[4] or cmd
    if cmd and mode=="gaesati" then detail=cmd.." - "..detail end
    layout.entries[i]={key="F"..(i==1 and 1 or i+1),label=row[1],detail=detail,cmd=cmd}
    layout.compact[i]=row[2]
  end
end
function F.press(i, transmit, targeting)
  local entry=F.entries[i]
  if entry and (entry.cmd=="soulRend" or entry.cmd=="putrefy") then
    targeting[entry.cmd]()
  elseif entry and entry.cmd then transmit(entry.cmd) end
end
local function refreshBar()
  local K=scion_keybar
  if not K or not K.entries or not K.schedule then return end
  if K.entries~=layouts.gaesati.entries and K.entries~=layouts.scion.entries then
    F.original,F.short=K.entries,K.compact
  end
  K.entries,K.compact=F.entries,layouts[F.mode].compact
  for i,label in ipairs(K.labels or {}) do if i>#K.entries then label:hide() end end
  K.schedule()
end
local function apply(mode)
  local gaesati=mode=="gaesati"
  if gaesati and scion_invokes and scion_invokes.resetEncounter then scion_invokes.resetEncounter() end
  F.mode=mode
  F.entries=layouts[mode].entries
  for _,id in ipairs(F.keys) do killKey(id) end
  F.keys={}
  enableKey("F1 - use attack of opportunity")
  for i,entry in ipairs(F.entries) do
    if entry.cmd then
      local n=i
      F.keys[#F.keys+1]=tempKey(mudlet.key[entry.key],function() F.press(n,send,scion_invokes) end)
    end
  end
  refreshBar()
end
function F.command(arg)
  arg=(arg or ""):lower()
  if arg=="scion" or arg=="gaesati" then
    apply(arg)
    local out=io.open(path,"w")
    if out then out:write(arg);out:close() else echo("\n[F-keys] Could not save selection.\n") end
  end
  echo("\n[F-keys] Active loadout: "..F.mode..". Switch with fkeys gaesati or fkeys scion.\n")
end
function F.cleanup()
  for _,id in ipairs(F.handlers) do killAnonymousEventHandler(id) end
  for _,id in ipairs(F.keys) do killKey(id) end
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

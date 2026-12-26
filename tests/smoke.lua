-- Stand-ins for Mudlet functions. No profile, network or game is needed.
local openFile=io.open
function getMudletHomeDir() return "mock" end
io.open=function() return nil end
io.exists=function() return false end
function echo() end
cecho=echo
function getWindowWrap() return width end
function getMainWindowSize() return 1200,800 end
function getBorderRight() return 0 end
getBorderLeft=getBorderRight
function getFontSize() return 12 end
function calcFontSize() return 10,16 end
local links,input,appends
function cechoLink(label,action,hint,formatted)
  local key=assert(label:match("^<[^>]+>(.-)<reset>$"))
  assert(type(action)=="function" and #hint>0 and formatted)
  assert(not links[key],"duplicate link "..key)
  links[key]=action
end
function clearCmdLine() input="" end
function appendCmdLine(s) input=input..s;appends=appends+1 end
function send() error("unexpected game command") end
startRuns()
-- A single keypad press uses the same local command after a planner reload.
for i=1,2 do
  local calls=0
  icesusRuns.command=function(cmd) assert(cmd=="next");calls=calls+1 end
  input="draft"
  keypadNext()
  assert(calls==1 and input=="draft")
  startRuns()
end
for _,size in ipairs({60,100}) do
  width=size
  links,input,appends={},"draft",0
  matches={"iui help","help"}
  showHelp()
  local topic=assert(links.Runs)
  assert(links["[Open run planner]"])
  links={}
  topic()
  local count=0
  for label,click in pairs(links) do
    if label:match("^irun") then
      click()
      count=count+1
      assert(input==label:gsub("[A-Z].*$","") and appends==count,label)
    end
  end
  assert(count==18)
  local open=links["[Open run planner]"]
  links,input={},"draft"
  open()
  assert(input=="draft" and links["[+ New run]"] and not links["[Travel next]"])
end

local writes=0
table.save=function() writes=writes+1 end
startMastery()
masteryChanges.history.guild={test={percent=20,nextValue=99}}
masteryChanges.read("Your 'test' mastery has increased!")
assert(masteryChanges.history.guild.test.nextValue==0 and writes==1)

-- Exercise real writes and replacements in a fresh temporary directory.
function getMudletHomeDir() return keyHome end
io.open=openFile
io.exists=function(path)
  local f=io.open(path,"rb")
  if not f then return false end
  f:close()
  return true
end
local file=keyHome.."/icesus-fkeys.txt"
local old=assert(io.open(file,"w"))
old:write("gaesati")
old:close()
local active,handlers,sent={},{},{}
mudlet={key={}}
for i=1,12 do mudlet.key["F"..i]=i end
function tempKey(code,fn)
  assert(code and code>1 and not active[code],"duplicate or reserved key")
  active[code]=fn
  return code
end
function killKey(code) assert(active[code]);active[code]=nil end
function enableKey(name) assert(name:match("^F1 ")) end
function registerAnonymousEventHandler(event,fn) handlers[event]=fn;return event end
function killAnonymousEventHandler(event) handlers[event]=nil end
function getCommandSeparator() return ";;" end
function expandAlias(cmd,show) assert(show==false);sent[#sent+1]=cmd end
function send(cmd) sent[#sent+1]="game:"..cmd end
scion_invokes={
  soulRend=function() sent[#sent+1]="target:rend" end,
  putrefy=function() sent[#sent+1]="target:putrefy" end
}
local function keys(s) links={};icesus_fkeys.command(s) end
local function click(s)
  local action=assert(links["["..s.."]"],s)
  links={}
  action()
end
local function typeField(name,expected,value)
  click(name)
  assert(input=="fkeys "..expected,input)
  keys(input:sub(7)..value)
end
startKeys()
for _,mode in ipairs({"gaesati","scion","gaesati"}) do
  keys(mode)
  assert(not active[1] and not active[2])
  local last=mode=="gaesati" and 9 or 11
  for i=3,12 do
    if i<=last then
      assert(active[i] and icesus_fkeys.entries[i-1].key=="F"..i)
    else
      assert(not active[i])
    end
  end
end
for _,query in ipairs({"help","help keys","help find fkeys"}) do
  matches={"iui "..query,query}
  links,input={},"unfinished"
  showHelp()
  click("Open key editor")
  assert(input=="unfinished")
  for n=2,12 do assert(links["[F"..n.."]"]) end
end
click("F2")
typeField("Label","label ","Check <HP> & SP")
assert(not links["[Save]"])
typeField("Add command","action 1 ","Test Alias")
typeField("Add command","action 2 ","look")
local expired=assert(links["[Save]"])
click("Save")
assert(#sent==0 and active[2])
local before=active[2]
expired()
assert(active[2]==before and #sent==0)
active[2]()
assert(table.concat(sent,",")=="Test Alias,look")
sent={}
startKeys()
assert(active[2] and icesus_fkeys.active[2].label=="Check <HP> & SP")
keys("f2")
typeField("Edit 1","action 1 Test Alias"," Changed")
click("Remove 2")
click("Cancel")
active[2]()
assert(table.concat(sent,",")=="Test Alias,look")
sent={}
keys("F2")
click("Remove 2")
click("Save")
active[2]()
assert(table.concat(sent,",")=="Test Alias")
sent={}
keys("scion")
assert(not active[2])
active[3]();active[10]()
assert(table.concat(sent,",")=="target:rend,target:putrefy")
keys("F3")
typeField("Label","label Soul Rend","!")
click("Save")
active[3]()
assert(sent[3]=="target:rend")
sent={}
keys("F3")
typeField("Replace action","action 1 ","putrefy")
click("Save")
active[3]()
assert(#sent==1 and sent[1]=="putrefy")
keys("F3")
click("Clear key")
local stale=links["[Confirm clear]"]
click("Cancel")
stale()
assert(active[3])
keys("F3")
click("Clear key")
click("Confirm clear")
assert(not active[3])
startKeys()
assert(not active[3] and icesus_fkeys.mode=="scion")
keys("F3")
click("Restore default")
click("Confirm restore")
active[3]()
assert(#sent==2 and sent[2]=="target:rend")
sent={}
click("Custom")
assert(not next(active))

-- Follow the README walkthrough, then load the settings from disk again.
click("F11")
typeField("Label","label ","Modules")
typeField("Add command","action 1 ","iui modules")
click("Save")
click("F12")
typeField("Label","label ","Status")
typeField("Add command","action 1 ","iui xp")
typeField("Add command","action 2 ","iui effects")
click("Save")
click("Gaesati")
assert(not active[11] and not active[12])
click("Scion")
assert(active[11] and not active[12])
click("Custom")
handlers.sysUninstallPackage(nil,"IcesusUI")
assert(not next(active) and not next(handlers))
startKeys()
handlers.sysLoadEvent()
assert(icesus_fkeys.mode=="custom" and #icesus_fkeys.entries==3)
assert(icesus_fkeys.active[11].label=="Modules" and icesus_fkeys.active[12].label=="Status")
assert(#sent==0,"Editing, switching or loading a layout fired a command")
active[11]()
assert(#sent==1 and sent[1]=="iui modules")
for i=1,2 do
  active[12]()
  assert(#sent==1+2*i and sent[2*i]=="iui xp" and sent[2*i+1]=="iui effects",
         "F12 should run each report once in order")
end
sent={}
keys("")
for _,key in ipairs({"F11","F12"}) do
  click(key)
  click("Clear key")
  click("Confirm clear")
end
assert(not next(active))

for n=2,12 do
  click("F"..n)
  typeField("Label","label ","Action "..n)
  typeField("Add command","action 1 ","cmd "..n)
  click("Save")
end
handlers.sysLoadEvent()
startKeys()
assert(#sent==0 and #icesus_fkeys.entries==12)
for n=2,12 do active[n]();assert(sent[n-1]=="cmd "..n) end
assert(#sent==11)
keys("F12")
keys("label should not persist")
local rename=os.rename
os.rename=function(from,to)
  if from==file..".tmp" then return nil end
  return rename(from,to)
end
click("Save")
os.rename=rename
startKeys()
assert(icesus_fkeys.active[12].label=="Action 12")
keys("F12")
click("Clear key")
click("Confirm clear")
assert(active[11] and not active[12])
click("Gaesati")
assert(active[2] and active[3] and not active[10])
active[3]()
assert(sent[#sent]=="game:roar cry for carnage")
handlers.sysUninstallPackage(nil,"IcesusUI")
assert(not next(active) and not next(handlers))

-- The label callbacks follow the current slots when the bar changes shape.
function tempTimer() return 1 end
function killTimer() end
local w=1200
local noop=function() end
icesus={palette={bgPanel="#000",border="#555",text="#fff",ice="#abc"},
  hud={expGauge={get_x=function() return 0 end,get_width=function() return 400 end,get_y=function() return 50 end},
    banner={get_x=function() return 0 end,get_width=function() return w end,get_height=function() return 100 end}}}
Geyser={Label={new=function()
  return {move=function(self,x,y) self.y=y end,resize=function(self,w,h) self.h=h end,
    setStyleSheet=noop,delete=noop,
    setClickCallback=function(self,cb) self.click=cb end,
    echo=function(self,s) self.html=s end,
    show=function(self) self.visible=true end,hide=function(self) self.visible=false end,
    setToolTip=function(self,s) self.tip=s end}
end}}
startBar()
startKeys()
local bar=scion_keybar
bar.layout()
assert(bar.labels[2].tip:find("&lt;HP&gt;") and not bar.labels[2].html:find("<HP>"))
keys("scion");bar.layout()
assert(bar.labels[2].tip:find("F3 Soul Rend"))
links={};sent={}
bar.labels[2].click()
assert(links["[Replace action]"] and #sent==0)
keys("custom");bar.layout()
assert(bar.labels[2].tip:find("F2 Action 2"))
-- The slim XP row must still fit both rows of shortcuts.
IcesusUI={sidebar={hud=icesus.hud,plan={keyY=24,keyHeight=42}}}
icesus.hud.banner.get_height=function() return 68 end
icesus.hud.expGauge.get_y=function() return 32 end
bar.layout()
assert(bar.labels[1].y==24 and bar.labels[1].h==18)
local lastKey=bar.labels[#bar.entries]
assert(lastKey.visible and lastKey.y==45 and lastKey.y+lastKey.h<68)
w=800
keys("gaesati");bar.layout()
assert(not bar.labels[10].visible)
assert(#sent==0)
icesus_fkeys.cleanup()
bar.cleanup()
assert(not next(active))

-- Run the real shortcut alias and real combat handlers in a throwaway profile.
startSkills()
startLooper()
local function loops(s)
  links={}
  matches={"loops "..s,s}
  runShortcut()
end
local function hasShortcut(name)
  return links["[Start "..name.."]"]~=nil
end
local openCount,runLoopCommand=0,icesusLoops.command
icesusLoops.command=function(raw)
  assert(raw=="")
  openCount=openCount+1
  return runLoopCommand(raw)
end
for i,query in ipairs({"help","help skills","help loop","help loops","help looper","help find loops","help full","help"}) do
  links,input={}, "draft"
  matches={"iui "..query,query}
  showHelp()
  assert(openCount==i-1 and input=="draft" and #sent==0)
  if query=="help loops" then
    local n=0
    for label,fn in pairs(links) do
      if label:match("^loops") then
        fn()
        n=n+1
        assert(input==label:gsub("[A-Z].*$","") and #sent==0)
      end
    end
    assert(n==10)
    input="draft"
  end
  click("Open looper")
  assert(openCount==i and input=="draft" and links["[+ Add command]"] and #sent==0)
end
icesusLoops.command=runLoopCommand
click("+ Add command")
assert(input=="loops add ")
loops("add Rush use shield rush")
assert(hasShortcut("rush") and not skill_loop.active and #sent==0)
local stale=links["[Start rush]"]
click("Edit rush")
assert(input=="loops edit rush use shield rush")
loops("edit rush use shield rush at orc")
stale()
assert(not skill_loop.active and #sent==0)
loops("add rush kick")
for _,bad in ipairs({"kick;;use strike","kick;cast fire","kick|cast ice","kick\ncast fire","kick && cast ice"}) do
  loops("add chain "..bad)
end
loops("add second use shield punch")
startLooper()
loops("")
assert(not hasShortcut("chain") and hasShortcut("second") and hasShortcut("rush") and #sent==0)
gmcp={Char={Status={state="combat"}}}
local start=links["[Start rush]"]
click("Start rush")
start()
assert(skill_loop.active and #sent==1 and sent[1]=="game:use shield rush at orc")
loops("second")
assert(links["[Stop]"])
loops("rush")
assert(#sent==1 and skill_loop.cmd=="use shield rush at orc")
maneuver()
maneuver()
assert(#sent==3 and sent[1]==sent[2] and sent[2]==sent[3])
loops("")
click("Save last")
assert(input=="loops save ")
loops("save myrush")
assert(hasShortcut("myrush") and #sent==3)
click("Stop")
assert(not skill_loop.active)
maneuver()
assert(#sent==3)
loops("second")
assert(#sent==4 and sent[4]=="game:use shield punch")
flee()
autoStart()
assert(not skill_loop.active and #sent==4)
loops("")
click("Delete myrush")
local expired=links["[Confirm delete]"]
click("Cancel")
expired()
loops("")
assert(hasShortcut("myrush"))
loops("delete myrush")
loops("confirm second")
loops("")
assert(hasShortcut("second") and hasShortcut("myrush"))
click("Delete myrush")
click("Confirm delete")
assert(not hasShortcut("myrush"))
loops("delete second")
loops("confirm second")
startLooper()
loops("")
assert(hasShortcut("rush") and not hasShortcut("second") and #sent==4)
-- No HP bypass on a saved command or an automatic restart.
function tempTimer() return 77 end
function killTimer(id) assert(id==77) end
icesus={state={vitals={hp=10,hpmax=100}}}
loops("add offer use blow of justice at orc to sacrifice 10% of health")
loops("offer")
assert(skill_loop.paused and #sent==4)
stopLoop()
autoStart()
assert(skill_loop.paused and #sent==4)
stopLoop()
-- Invalid on-disk commands must never run or be overwritten.
local fileName=keyHome.."/icesus-loops.txt"
local broken=assert(io.open(fileName,"wb"))
broken:write("bad\tkick;;use strike\n")
broken:close()
startLooper()
loops("bad")
loops("add replace kick")
local check=assert(io.open(fileName,"rb"))
assert(check:read("*a")=="bad\tkick;;use strike\n")
check:close()
assert(#sent==4 and not skill_loop.active)

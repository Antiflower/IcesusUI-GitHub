-- Stand-ins for Mudlet functions. No profile, network or game is needed.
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

local active,handlers={},{}
mudlet={key={}}
for i=1,12 do mudlet.key["F"..i]=i end
function tempKey(code,fn)
  assert(code and not active[code])
  active[code]=fn
  return code
end
function killKey(code) active[code]=nil end
function enableKey(name) assert(name:match("^F1 ")) end
function registerAnonymousEventHandler(event,fn) handlers[event]=fn;return event end
function killAnonymousEventHandler(event) handlers[event]=nil end
startKeys()
for _,mode in ipairs({"gaesati","scion","gaesati"}) do
  icesus_fkeys.command(mode)
  assert(not active[1] and not active[2])
  local last=mode=="gaesati" and 9 or 11
  for i=3,11 do
    if i<=last then
      assert(active[i] and icesus_fkeys.entries[i-1].key=="F"..i)
    else
      assert(not active[i])
    end
  end
end
handlers.sysUninstallPackage(nil,"IcesusUI")
assert(not next(active) and not next(handlers))

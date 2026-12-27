-- Isolate the shipped updater and help alias from Mudlet and the network.
local events,timers,links,requests,downloads={},{},{},{},{}
local clock,lastID,opened,offers,output=200000,0,0,0,""
local function noop() end
local function deny() error("unexpected installation or game command") end
local function append(s) output=output..s end
local function timer(delay)
  for id,t in pairs(timers) do
    if t.delay==delay then timers[id]=nil;t.fn();return end
  end
  error("Missing timer "..delay)
end
local function answer(body,url)
  events.sysGetHttpDone("sysGetHttpDone",url or requests[#requests],body)
end
local function config(v) return 'mpackage = "IcesusUI"\nversion = "'..v..'"\n' end
local env=setmetatable({
  getMudletHomeDir=function() return keyHome end,
  getEpoch=function() return clock end,
  os={time=function() return clock end,remove=noop},
  lfs={attributes=function() return "directory" end,symlinkattributes=function() return "directory" end,
       mkdir=function() return true end,rmdir=noop},
  registerAnonymousEventHandler=function(event,fn)
    assert(not events[event],event);events[event]=fn;return event
  end,
  killAnonymousEventHandler=function(k) events[k]=nil end,
  tempTimer=function(delay,fn)
    lastID=lastID+1;timers[lastID]={delay=delay,fn=fn};return lastID
  end,
  killTimer=function(id) timers[id]=nil end,
  getHTTP=function(url)
    assert(url:find("https://raw.githubusercontent.com/Antiflower/IcesusUI-GitHub/main/config.lua?",1,true)==1)
    requests[#requests+1]=url;return true
  end,
  downloadFile=function(file,url)
    assert(url:find("https://raw.githubusercontent.com/Antiflower/IcesusUI-GitHub/main/IcesusUI.mpackage?",1,true)==1)
    downloads[#downloads+1]=file;return true
  end,
  openUrl=function(url)
    assert(url=="https://github.com/Antiflower/IcesusUI-GitHub/blob/main/CHANGELOG.md")
    opened=opened+1
  end,
  echo=append,cecho=append,
  cechoLink=function(s,action)
    local label=s:gsub("<[^>]+>","")
    links[label]=action
    if label=="iui update" then offers=offers+1 end
  end,
  send=deny,installPackage=deny,uninstallPackage=deny,
  getWindowWrap=function() return 120 end,getMainWindowSize=function() return 1400,800 end,
  getBorderLeft=function() return 0 end,getBorderRight=function() return 0 end,
  calcFontSize=function() return 10 end,getFontSize=function() return 14 end
},{__index=_G})
setfenv(startUpdater,env)
setfenv(showHelp,env)
local function command(s) env.matches={"iui "..s,s};showHelp() end
startUpdater()
local version=env.IcesusUIUpdates.version
local major,minor,patch=version:match("^(%d+)%.(%d+)%.(%d+)$")
local future=major.."."..minor.."."..(tonumber(patch)+10)
local newer=major.."."..minor.."."..(tonumber(patch)+11)
timer(5)
answer(config(future),"some-other-request")
assert(offers==0)
answer(config(future))
assert(offers==1 and #downloads==0 and output:find("you have "..version,1,true))
local oldInstall=links["iui update"]
links["What's new"]()
assert(opened==1 and #downloads==0)
-- Reload from the daily cache. Old links expire, handlers do not multiply.
startUpdater()
timer(5)
oldInstall()
assert(#requests==1 and offers==2)
links["iui update"]()
links["iui update"]()
assert(#requests==2)
answer(config(newer))
assert(offers==3 and #downloads==0) -- a different version needs a fresh click
links["iui update"]()
answer(config(newer))
command("update")
assert(#downloads==1 and #requests==3)
events.sysDownloadError("sysDownloadError","unrelated","other.part")
events.sysDownloadError("sysDownloadError","offline",downloads[1]:gsub("/","\\"))
assert(output:find("Download failed",1,true))
command("help updates")
links["[What's new]"]()
links["[Check for updates]"]()
answer(config(version))
assert(opened==2 and output:find("No newer version",1,true))
local count=#downloads
for _,s in ipairs({"0.0.1","9.9.9-rc1","bad","4..6"}) do
  command("update")
  answer(config(s))
end
command("update")
answer('mpackage = "Other"\nversion = "999.0.0"\n')
env.skill_loop={active=true}
command("update")
answer(config(newer))
assert(#downloads==count and output:find("Finish combat",1,true))
command("update off")
startUpdater()
assert(not next(timers))
command("update check")
timer(30)
answer(config(newer))
assert(output:find("timed out",1,true) and #downloads==count)
command("changelog")
assert(opened==3)
clock=clock+86401
command("update on")
timer(1)
local n=#requests
command("update check")
assert(#requests==n)
events.sysGetHttpError("sysGetHttpError","offline",requests[n])
events.sysUninstallPackage("sysUninstallPackage","IcesusUI")
assert(not next(events) and not next(timers) and env.IcesusUIUpdates==nil)
setfenv(showHelp,_G)

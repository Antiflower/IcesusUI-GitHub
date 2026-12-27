-- Public builds only. The build inserts config.lua's version into this script.
if IcesusUIUpdates then IcesusUIUpdates.stop() end
local Update={version="@IUI_VERSION@"}
IcesusUIUpdates=Update
local name,asset="IcesusUI","IcesusUI.mpackage"
local raw="https://raw.githubusercontent.com/Antiflower/IcesusUI-GitHub/main/"
local notes="https://github.com/Antiflower/IcesusUI-GitHub/blob/main/CHANGELOG.md"
local home=getMudletHomeDir():gsub("\\","/").."/"
local root=home.."IcesusUI-updates/"
local settings=home.."IcesusUI-updates.txt"
local handlers,request,scheduled,serial={},nil,nil,0
local enabled,checked,latest,told=true,0,nil,nil
local day=24*60*60

local function on(event,fn)
  handlers[#handlers+1]=registerAnonymousEventHandler(event,fn)
end
local function say(text)
  cecho("\n<orange>[iui]<reset> "..text.."\n")
end
local function parse(s)
  if type(s)~="string" or #s>24 then return end
  local a,b,c=s:match("^(%d+)%.(%d+)%.(%d+)$")
  if a then return {tonumber(a),tonumber(b),tonumber(c)} end
end
local function newer(v)
  local a,b=parse(v),parse(Update.version)
  if not a or not b then return false end
  for i=1,3 do if a[i]~=b[i] then return a[i]>b[i] end end
  return false
end
local function read(path,limit)
  local f=io.open(path,"rb")
  if not f then return end
  local s=f:read(limit+1)
  f:close()
  if s and #s<=limit then return s end
end
-- Keep preferences outside the install folder, across replacements.
do
  local mode,last,version=(read(settings,128) or ""):match("^(%a+) (%d+) ([%d.]*)%s*$")
  enabled=mode~="off"
  checked=tonumber(last) or 0
  if parse(version) then latest=version end
end
local function saveSettings()
  local f=io.open(settings,"wb")
  if not f then return false end
  local ok=f:write(enabled and "on " or "off ",tostring(checked)," ",latest or "","\n")
  return f:close() and ok
end
local function configVersion(text)
  -- Downloaded metadata is data, never Lua to run.
  if type(text)~="string" or #text>4096 then return end
  local pkg,v
  for line in text:gmatch("[^\r\n]+") do
    local key,value=line:match('^%s*(%a+)%s*=%s*"([^"]+)"%s*$')
    if key=="mpackage" then if pkg then return end;pkg=value end
    if key=="version" then if v then return end;v=value end
  end
  if pkg==name and parse(v) then return v end
end
local function announce(manual)
  if not newer(latest) or (not manual and (not enabled or told==latest)) then return end
  local offer=latest
  told=offer
  cecho("\n<dim_grey>[<orange>iui<dim_grey>]<reset> IcesusUI "..offer.." is out (you have "..Update.version.."): ")
  cechoLink("<yellow>iui update<reset>",function()
    if Update==IcesusUIUpdates then Update.check(true,true,offer) end
  end,"Download and install IcesusUI "..offer,true)
  cecho(" installs it. ")
  cechoLink("<sky_blue>What's new<reset>",function() openUrl(notes) end,"Open the IcesusUI changelog on GitHub",true)
  echo("\n")
end
local function busy()
  local ui=IcesusUI
  local status=gmcp and gmcp.Char and gmcp.Char.Status
  return (status and status.state=="combat") or (ui and ui.encounter and ui.encounter.fight)
    or (skill_loop and skill_loop.active) or (igoto and igoto.walk and igoto.walk.active)
    or (ui and ui.routes and ui.routes.job) or (icesusRuns and icesusRuns.isTravelling())
end
local function directory(path)
  if not lfs.attributes(path) then assert(lfs.mkdir(path),"Cannot create the update folder.") end
  assert(lfs.symlinkattributes(path,"mode")=="directory","Invalid update folder.")
end
local limits={["config.lua"]=4096,["IcesusUI.xml"]=4*1024*1024,["terrain.txt"]=1921200}
local function validate(files,version)
  assert(configVersion(files["config.lua"])==version,"Wrong package name or version.")
  local xml=files["IcesusUI.xml"] or ""
  assert(xml:find("<MudletPackage ") and xml:match("</MudletPackage>%s*$")
    and xml:find("<name>IcesusUI.Script</name>",1,true)
    and xml:find("<name>IcesusUI.Alias</name>",1,true)
    and xml:find("<name>IcesusUI updater</name>",1,true)
    and xml:find('local Update={version="'..version..'"}',1,true),"Unexpected IcesusUI scripts.")
  assert(#(files["terrain.txt"] or "")==limits["terrain.txt"],"Incomplete terrain data.")
end
local function unpackChecked(zip,path,version)
  assert((lfs.attributes(path,"size") or math.huge)<5*1024*1024,"Invalid installer size.")
  local archive=assert(zip.open(path,zip.CHECKCONS),"Cannot read this installer.")
  local files,member={}
  local ok,err=pcall(function()
    assert(archive:get_num_files()==3,"Unexpected archive contents.")
    for i=1,3 do
      local stat=assert(archive:stat(i))
      local key=stat.name
      assert(limits[key] and not files[key] and stat.size>0 and stat.size<=limits[key],"Invalid archive entry.")
      member=assert(archive:open(i))
      local data=member:read(stat.size)
      assert(data and #data==stat.size and member:read(1)=="","Incomplete archive entry.")
      member:close()
      member=nil
      files[key]=data
    end
    validate(files,version)
  end)
  if member then pcall(member.close,member) end
  archive:close()
  assert(ok,err)
  return files
end
local function backup(zip)
  local installed=home..name.."/"
  local files={}
  for key in lfs.dir(installed) do
    if key~="." and key~=".." then
      assert(limits[key] and lfs.symlinkattributes(installed..key,"mode")=="file",
        "Your package folder contains extra files. Back them up and update manually.")
      files[key]=read(installed..key,limits[key])
    end
  end
  validate(files,Update.version)
  local folder=root.."backup-"..Update.version.."/"
  directory(folder)
  local path=folder..asset
  if lfs.attributes(path) then
    local previous=unpackChecked(zip,path,Update.version)
    for key,data in pairs(files) do assert(previous[key]==data,"Recovery copy differs from the installed files.") end
    return path
  end
  local archive=assert(zip.open(path,zip.CREATE+zip.EXCL),"Cannot create the recovery copy.")
  local ok,err=pcall(function()
    for key,data in pairs(files) do assert(archive:add(key,"string",data)) end
  end)
  local closed,why=archive:close()
  if not ok or closed==false or why then os.remove(path);error(err or why or "Cannot save recovery copy.") end
  unpackChecked(zip,path,Update.version)
  return path
end
local function packagePresent()
  for _,pkg in ipairs(getPackages()) do if pkg==name then return true end end
  return false
end
local function install(path,version)
  local ok,result,warning=pcall(installPackage,path)
  return ok and result and (not warning or warning=="") and packagePresent()
    and IcesusUIUpdates and IcesusUIUpdates~=Update and IcesusUIUpdates.version==version
    and IcesusUI and type(IcesusUI.apply)=="function"
end
local function prepare(r)
  local zip=require("brimworks.zip")
  local packageFiles=unpackChecked(zip,r.file,r.version)
  assert(packageFiles["config.lua"]==r.config,"The published files changed. Try again later.")
  assert(packagePresent() and IcesusUIUpdates==Update,"The installed UI changed during the download.")
  local old=assert(IcesusUI,"The current UI is unavailable.")
  if old.liveMap then
    assert(not old.liveMap.processing,"Wait for the map to finish updating.")
    old.liveMap.flush()
    assert(not old.liveMap.error,"Check map storage before updating.")
  end
  r.recovery=backup(zip)
  local candidate=r.folder..asset
  assert(os.rename(r.file,candidate),"Cannot stage the installer.")
  r.file=candidate
  local saved,path=saveProfile()
  assert(saved and path,"Could not save the profile before updating.")
  r.snapshot=path
end
-- saveProfile writes asynchronously. Don't remove the package while Mudlet is saving.
local function written(path)
  local f=io.open(path,"rb")
  if not f then return false end
  local size=f:seek("end")
  if size then f:seek("set",math.max(0,size-128)) end
  local tail=f:read(128)
  f:close()
  return tail and tail:match("</MudletPackage>%s*$")
end
local function replace(r)
  local recovery,candidate=r.recovery,r.file
  local old=assert(IcesusUI)
  if busy() then error("Finish combat, loops and travel before updating.") end
  -- Keep uninstall and install in one timer, outside the download event.
  -- sysUninstallPackage stops the previous scripts, including this updater.
  request=nil
  assert(uninstallPackage(name),"Mudlet could not remove the old package.")
  local success=install(candidate,r.version)
  if not success then
    if packagePresent() then pcall(uninstallPackage,name) end
    if packagePresent() or not install(recovery,Update.version) then
      echo("\n[iui] Could not finish updating. Reinstall the recovery copy in Package Manager:\n"..recovery.."\n")
      return
    end
  end
  local ui=IcesusUI
  ui.mode,ui.active,ui.feeds,ui.unread=old.mode,old.active,old.feeds,old.unread
  ui.started,ui.base=old.started,old.base
  for _,key in ipairs({"earned","started","awards","history"}) do ui.rewards[key]=old.rewards[key] end
  ui.encounter.last=old.encounter.last
  ui.apply()
  if success then say("Updated to IcesusUI "..r.version..".")
  else say("Update failed. Restored IcesusUI "..Update.version..".") end
  tempTimer(1,function()
    if not saveProfile() then say("Save the profile in Mudlet before closing it.") end
  end)
end

local function clearTimer(r)
  if r.timer then killTimer(r.timer);r.timer=nil end
end
local function cleanup(r)
  if r.file then os.remove(r.file) end
  if r.folder then lfs.rmdir(r.folder) end
end
local function finish(r,message)
  if request~=r then return end
  request=nil
  clearTimer(r)
  cleanup(r)
  if r.manual and message then say(message) end
end
local function start(r,seconds,fn,...)
  r.timer=tempTimer(seconds,function()
    if request~=r then return end
    r.timer=nil
    finish(r,"GitHub timed out. Try iui update check again later.")
  end)
  local ok,result,err=pcall(fn,...)
  if not ok or result==false or (result==nil and err) then
    finish(r,"Could not contact GitHub. Try again later.")
  end
end
local function download(r)
  if busy() then return finish(r,"Finish combat, loops and travel before updating.") end
  local ok=pcall(function()
    directory(root)
    local folder=root.."download-"..r.id.."/"
    assert(lfs.mkdir(folder))
    r.folder=folder
    r.file=r.folder.."package.part"
  end)
  if not ok then return finish(r,"Cannot create the download folder.") end
  say("Downloading IcesusUI "..r.version.."...")
  start(r,120,downloadFile,r.file,raw..asset.."?iui="..r.id)
end
local function received(_,url,body)
  local r=request
  if not r or url~=r.url or r.file then return end
  clearTimer(r)
  local version=configVersion(body)
  if not version then return finish(r,"Could not read the public IcesusUI version.") end
  checked,latest=os.time(),version
  saveSettings()
  if not newer(version) then
    return finish(r,"You have IcesusUI "..Update.version..". No newer version is available.")
  end
  if r.install and (not r.offer or version==r.offer) then
    r.version,r.config=version,body
    return download(r)
  end
  finish(r)
  announce(r.manual)
end
function Update.check(manual,installNow,offer)
  if IcesusUIUpdates~=Update then return end
  if request then
    if manual and not request.file and not request.install then
      -- A player may click the link while the daily check is still in flight.
      request.manual,request.install,request.offer=true,installNow,offer
      say("Checking for updates to IcesusUI "..Update.version.."...")
    elseif manual then say("An update check or download is already in progress.") end
    return
  end
  serial=serial+1
  local id=string.format("%.0f-%d",getEpoch()*1000,serial)
  local url=raw.."config.lua?iui="..id
  local r={url=url,id=id,manual=manual,install=installNow,offer=offer}
  request=r
  if manual then say("Checking for updates to IcesusUI "..Update.version.."...") end
  start(r,30,getHTTP,url,{["User-Agent"]="IcesusUI/"..Update.version})
end
local function downloading(file)
  local r=request
  if r and r.file and not r.staging and type(file)=="string" and file:gsub("\\","/")==r.file then return r end
end
on("sysGetHttpDone",received)
on("sysGetHttpError",function(_,_,url)
  if request and not request.file and request.url==url then finish(request,"Could not check GitHub. Try again later.") end
end)
on("sysDownloadError",function(_,_,file)
  local r=downloading(file)
  if r then finish(r,"Download failed. Your installation is unchanged.") end
end)
on("sysDownloadDone",function(_,file)
  local r=downloading(file)
  if not r then return end
  clearTimer(r)
  r.staging=true
  local function proceed()
    if request~=r then return end
    r.timer=nil
    local ok,err=pcall(function()
      if not r.snapshot then
        prepare(r)
        r.deadline=getEpoch()+30
      elseif written(r.snapshot) then
        return replace(r)
      end
      assert(getEpoch()<r.deadline,"Timed out waiting for the profile to save.")
      r.timer=tempTimer(0.25,proceed)
    end)
    if ok and r.timer then return end
    cleanup(r)
    if request==r then request=nil end
    if not ok then
      local reason=tostring(err):gsub("^.-:%d+: ","")
      echo("\n[iui] Update stopped. "..reason.."\n")
    end
  end
  r.timer=tempTimer(0,proceed)
end)

local function schedule(delay)
  if scheduled then killTimer(scheduled);scheduled=nil end
  if not enabled then return end
  scheduled=tempTimer(delay,function()
    scheduled=nil
    if not enabled or IcesusUIUpdates~=Update then return end
    local age=os.time()-checked
    if age<0 or age>=day then
      Update.check(false)
      schedule(day)
    else
      announce(false)
      schedule(day-age)
    end
  end)
end
function Update.command(arg)
  if arg=="changelog" then return openUrl(notes) end
  local option=arg:match("^update%s*(.-)%s*$")
  if option=="" then return Update.check(true,true) end
  if option=="check" then return Update.check(true) end
  if option=="on" or option=="off" then
    enabled=option=="on"
    if not enabled and request and not request.manual then finish(request) end
    schedule(1)
    say(enabled and "Daily update checks are on." or "Daily checks are off. You can still use iui update check.")
    if not saveSettings() then say("Could not save this preference for next time.") end
    return
  end
  say("Use iui update, iui update check, iui update on, iui update off or iui changelog.")
end
function Update.stop()
  if scheduled then killTimer(scheduled);scheduled=nil end
  if request then finish(request) end
  for _,id in ipairs(handlers) do killAnonymousEventHandler(id) end
  handlers={}
  if IcesusUIUpdates==Update then IcesusUIUpdates=nil end
end
on("sysUninstallPackage",function(_,pkg) if pkg==name then Update.stop() end end)
schedule(5)

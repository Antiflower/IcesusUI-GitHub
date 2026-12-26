-- Each shortcut stores one literal game command. Combat timing stays with skill-loop.
local L = {}
icesusLoops = L
local path = getMudletHomeDir() .. "/icesus-loops.txt"
local commands, revision, pending = {}, 0, nil
local reserved = {add=true, edit=true, save=true, delete=true, confirm=true,
                  cancel=true, stop=true, help=true}
local function say(s) echo("\n[Loops] " .. s .. "\n") end
local function validName(s)
  return s and s:match("^[a-z][a-z0-9_-]*$") and not reserved[s]
end
local function validCommand(s)
  if not s or not s:find("%S") or s:find("[%c;|]") or s:find("&&",1,true) then return false end
  local sep = getCommandSeparator and getCommandSeparator()
  return not sep or sep == "" or not s:find(sep,1,true)
end
local function names(t)
  local list = {}
  for name in pairs(t) do list[#list+1] = name end
  table.sort(list)
  return list
end

-- Plain text only. Never execute the file or expand stored text as Mudlet aliases.
local function read(file)
  local f = assert(io.open(file,"rb"))
  local data = f:read("*a")
  f:close()
  return assert(data)
end
local function load()
  local data = read(path)
  local result = {}
  for line in data:gmatch("[^\n]+") do
    local name, cmd = line:match("^([^\t]+)\t([^\r\n]+)\r?$")
    assert(validName(name) and validCommand(cmd) and not result[name])
    result[name] = cmd
  end
  return result
end
if io.exists(path) then
  local ok, saved = pcall(load)
  if not ok then
    L.command = function() say("Cannot read icesus-loops.txt. Check the file and its .bak copy, then reload.") end
    return
  end
  commands = saved
end
local function save(name,cmd)
  local updated, lines = {}, {}
  for k,v in pairs(commands) do updated[k] = v end
  updated[name] = cmd
  for _,k in ipairs(names(updated)) do lines[#lines+1] = k.."\t"..updated[k].."\n" end
  local data, tmp, bak = table.concat(lines), path..".tmp", path..".bak"
  local ok = pcall(function()
    local f = assert(io.open(tmp,"wb"))
    local wrote = f:write(data)
    assert(f:close())
    assert(wrote and read(tmp)==data)
    local previous = io.exists(path)
    if previous then
      if io.exists(bak) then assert(os.remove(bak)) end
      assert(os.rename(path,bak))
    end
    if not os.rename(tmp,path) then
      if previous then assert(os.rename(bak,path)) end
      error("replace failed")
    end
  end)
  if not ok then say("Couldn't save icesus-loops.txt. Your shortcuts haven't changed.") return false end
  commands = updated
  return true
end

local function link(label,tip,fn,colour)
  local shown = revision
  cechoLink("<"..(colour or "sky_blue")..">["..label.."]<reset>",function()
    if icesusLoops~=L or shown~=revision then
      return say("That menu has expired. Type loops to open the latest one.")
    end
    fn()
  end,tip,true)
end
local function prepare(label,text,hint)
  link(label,hint,function()
    clearCmdLine()
    appendCmdLine("loops "..text)
    say(hint)
  end,"yellow")
end
local function button(label,cmd,hint,colour)
  link(label,hint,function() L.command(cmd) end,colour)
end
local function menu()
  cecho("\n<orange>IcesusUI<reset>  <light_steel_blue>Loop shortcuts<reset>\n\n  ")
  prepare("+ Add command","add ","Type a name and one game command, e.g. rush use shield rush. Press Enter to save.")
  echo("  ")
  if skill_loop.last_cmd and skill_loop.last_cmd~="" then
    prepare("Save last","save ","Type a name and press Enter to save the last loop command.")
    echo("  ")
  end
  button("Help","help","Show the typed commands")
  if skill_loop.active then
    echo("  ")
    button("Stop","stop","Stop the current loop","salmon")
  end
  echo("\n")
  if skill_loop.active then echo("  Active: "..skill_loop.cmd.."\n")
  elseif skill_loop.last_cmd then echo("  Last: "..skill_loop.last_cmd.."\n") end
  cecho("  <light_steel_blue>Start sends one command now and repeats it at skill openings.<reset>\n")
  if not next(commands) then
    echo("  Try  loops add rush use shield rush\n")
  end
  for _,name in ipairs(names(commands)) do
    echo("\n  ")
    button("Start "..name,name,"Start this command immediately","pale_green")
    echo("  ")
    prepare("Edit "..name,"edit "..name.." "..commands[name],"Edit the command and press Enter to save it.")
    echo("  ")
    button("Delete "..name,"delete "..name,"Review before deleting this shortcut","salmon")
    echo("\n    "..commands[name].."\n")
  end
end
local function help()
  echo([[
  loops                       Open the shortcut menu
  loops add NAME COMMAND      Save one literal game command
  loops save NAME             Save the last loop command
  loops edit NAME COMMAND     Replace one saved command
  loops NAME                  Start that command immediately
  loopstop                    Stop the active loop
  loops delete NAME           Review before deleting
  loops confirm NAME          Finish deletion, or type loops cancel
  Example: loops add rush use shield rush
  Start with loops rush. Use one skill at a time. No command chains.
]])
  echo("  ")
  button("Open looper","","Return to the shortcut menu")
  echo("\n")
end
function L.command(raw)
  local op, rest = (raw or ""):match("^%s*(%S*)%s*(.-)%s*$")
  op = op:lower()
  local prior = pending
  revision, pending = revision+1, nil
  if op=="" or op=="cancel" then return menu() end
  if op=="help" then return help() end
  if op=="stop" and rest=="" then
    skill_loop.active,skill_loop.paused = false,false
    skill_loop_cancel_watch()
    say("Loop stopped.")
    return menu()
  end
  if op=="add" or op=="edit" or op=="save" then
    local name, cmd = rest:match("^(%S*)%s*(.*)$")
    name = name:lower()
    if not validName(name) then return say("Choose a one-word name starting with a letter. Try loops help.") end
    if op=="edit" and not commands[name] then return say("Unknown shortcut. Type loops to see your list.") end
    if op~="edit" and commands[name] then return say("Name already saved. Use loops edit "..name.." COMMAND.") end
    if op=="save" then
      if cmd~="" then return say("Use loops save NAME.") end
      cmd = skill_loop.last_cmd
      if not cmd or cmd=="" then return say("There is no last skill to save.") end
    end
    if not validCommand(cmd) then return say("Enter one game command without separators. Try loops add rush use shield rush.") end
    if save(name,cmd) then
      say("Saved "..name..". Use loops "..name.." to start.")
      menu()
    end
    return
  end
  if op=="delete" or op=="confirm" then
    local name = rest:lower()
    if not commands[name] then return say("Unknown shortcut. Type loops to see your list.") end
    if op=="delete" then
      pending = name
      say("Delete "..name.." ("..commands[name]..")? This only removes the shortcut.")
      echo("  ")
      button("Cancel","cancel","Keep this shortcut")
      echo("  ")
      button("Confirm delete","confirm "..name,"Delete this shortcut","salmon")
      echo("  Or type loops confirm "..name.."\n")
    elseif prior~=name then
      say("Review it first with loops delete "..name..".")
    elseif save(name,nil) then
      say("Deleted "..name..".")
      menu()
    end
    return
  end
  local cmd = commands[op]
  if not cmd or rest~="" then return say("Type loops to list shortcuts or loops help for commands.") end
  if skill_loop.active then
    say("A loop is already active. Use loopstop before starting another.")
    return menu()
  end
  if not validCommand(cmd) then return say("Check the command separator and edit this shortcut.") end
  skill_loop_start(cmd,false)
  echo("  ")
  button("Stop","stop","Stop the active loop","salmon")
  echo("  ")
  button("Open looper","","Show the shortcut list")
  echo("\n")
end

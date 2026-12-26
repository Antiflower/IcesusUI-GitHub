-- Menus are invalidated on navigation so older links cannot edit another key.
local revision,draft=0,nil
local menu,edit
local function title(text)
  revision=revision+1
  cecho("\n<orange>IcesusUI<reset>  <light_steel_blue>"..text.."  ·  "..names[F.mode].."<reset>\n\n")
end
local function link(label,tip,action,colour)
  local shown=revision
  cechoLink("<"..(colour or "sky_blue")..">["..label.."]<reset>",function()
    if icesus_fkeys~=F or revision~=shown then
      return say("That menu has expired. Use the newest menu or type fkeys.")
    end
    action()
  end,tip,true)
end
local function note(text) cecho("  <light_steel_blue>"..text.."<reset>\n") end
local function prepare(label,prefix,value)
  link(label,"Edit in the input line, then press Enter.",function()
    clearCmdLine()
    appendCmdLine("fkeys "..prefix.." "..(value or ""))
  end,"yellow")
end
local function switch(mode)
  if mode~=F.mode then
    if not save(mode,bindings) then return end
    apply(mode)
  end
  menu()
end
local function commit(n,value)
  local sets=copy(bindings)
  sets[F.mode]=copy(sets[F.mode])
  sets[F.mode][n]=value
  if not save(F.mode,sets) then return end
  bindings=sets
  apply(F.mode)
  menu()
end
local function confirm(n,restore)
  title((restore and "Restore F" or "Clear F")..n.."?")
  local base=defaults[F.mode][n]
  local target=restore and base and (base.label.."  ·  "..base.detail) or "Unassigned"
  echo("  F"..n.." will become  "..target.."\n\n  ")
  link("Cancel","Return to the editor",edit)
  echo("  ")
  if restore then
    link("Confirm restore","Remove this override",function() commit(n,nil) end,"salmon")
  else
    link("Confirm clear","Remove this binding",function()
      if base then commit(n,false) else commit(n,nil) end
    end,"salmon")
  end
  echo("\n")
end
local function begin(n)
  local current=F.active[n]
  draft={n=n,label=current and current.label,commands=copy(current and current.commands)}
  if current and not current.commands then draft.builtin=current end
  edit()
end
function edit()
  local n=draft.n
  title("Edit F"..n)
  echo("  ")
  prepare("Label","label",draft.label)
  echo("  "..(draft.label or "Choose a short name for the bar").."\n")
  if draft.builtin then
    echo("  ")
    prepare("Replace action","action 1",draft.builtin.cmd)
    echo("  "..draft.builtin.detail.."\n")
  else
    for i,command in ipairs(draft.commands) do
      local row=i
      echo("  ")
      prepare("Edit "..row,"action "..row,command)
      echo("  ")
      link("Remove "..row,"Remove this step from the draft",function()
        table.remove(draft.commands,row)
        edit()
      end,"salmon")
      echo("  "..command.."\n")
    end
    echo("  ")
    prepare("Add command","action "..(#draft.commands+1))
    echo("\n")
  end
  note("Yellow links fill the input. Enter updates the preview only.")
  note("One game command or Mudlet alias per step. Keys run steps in order.")
  echo("\n  Preview   F"..n.."  "..(draft.label or "…").."\n\n  ")
  if draft.label and (#draft.commands>0 or draft.builtin) then
    link("Save","Save this key and update the bar",function()
      commit(n,{label=draft.label,commands=draft.commands})
    end,"pale_green")
    echo("  ")
  end
  link("Cancel","Discard the draft",menu)
  if F.active[n] then
    echo("  ")
    link("Clear key","Review before unbinding this key",function() confirm(n,false) end,"salmon")
  end
  if bindings[F.mode][n]~=nil and defaults[F.mode][n] then
    echo("  ")
    link("Restore default","Review the original action",function() confirm(n,true) end)
  end
  echo("\n")
end
function menu()
  draft=nil
  title("Function keys")
  echo("  ")
  for _,name in ipairs(modes) do
    local mode=name
    if mode==F.mode then cecho("<pale_green>["..names[mode].."]<reset>")
    else link(names[mode],"Activate this layout",function() switch(mode) end) end
    echo("  ")
  end
  echo("\n\n")
  note("Select a key to edit. Each layout keeps its own changes.")
  note("F1 is reserved for Momentum. Custom starts empty.")
  echo("\n")
  for n=2,12 do
    local num,entry=n,F.active[n]
    echo(n<10 and "   " or "  ")
    link("F"..n,"Edit F"..n,function() begin(num) end)
    if entry then
      echo("  "..entry.label.."  ·  "..entry.detail.."\n")
    else cecho("  <slate_grey>Unassigned<reset>\n") end
  end
  echo("\n")
  note("Click a label on the bar to edit. Press the key to use it.")
end
function F.command(arg)
  arg=(arg or ""):match("^%s*(.-)%s*$")
  local lower=arg:lower()
  if lower=="" or lower=="menu" or lower=="help" then return menu() end
  if names[lower] then return switch(lower) end
  local n=slot(lower)
  if n then return begin(n) end
  if not draft then return say("Type fkeys and choose F2 to F12 to begin.") end
  local label=arg:match("^label +(.+)$")
  local step,cmd=arg:match("^action +(%d+) +(.+)$")
  local i=tonumber(step)
  local value=label or cmd
  local sep=getCommandSeparator and getCommandSeparator()
  if not valid(value) or (sep and sep~="" and value:find(sep,1,true)) then
    return say("Use a label or one command per line. Choose a yellow link to try again.")
  end
  if label then draft.label=label
  elseif i and i>=1 and i<=#draft.commands+1 then
    draft.builtin=nil
    draft.commands[i]=cmd
  else return say("Choose an action in the latest menu.") end
  edit()
end

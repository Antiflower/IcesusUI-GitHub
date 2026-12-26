local R = {}
icesusRuns = R
local path = getMudletHomeDir() .. "/IcesusRuns.lua"
local runs, selected, index, journey = {}, nil, 1, nil
local revision, prompt = 0, nil
local menu, openLink
local function say(msg) echo("[Runs] " .. msg .. "\n") end
local travelWarning = "Warning! Mixing irun and gt ow can send two moves.\nWait for gt ow to finish or use gt stop before irun next."
function R.isTravelling()
  return journey and igoto and igoto.walk == journey and journey.active
end
local function readRuns()
  local data = {}
  table.load(path, data)
  assert(type(data.runs) == "table")
  for name, stops in pairs(data.runs) do
    assert(type(name) == "string" and type(stops) == "table")
    for _, stop in ipairs(stops) do
      assert(type(stop.hex) == "string" and type(stop.label) == "string")
    end
  end
  return data.runs
end
if io.exists(path) then
  local ok, data = pcall(readRuns)
  if not ok then
    R.command = function() say("Cannot read IcesusRuns.lua. Check the file before saving more runs.") end
    return R.command()
  end
  runs = data
end

-- Commit edits only after checking the saved copy. Keep the previous version.
local function save(name, stops, oldName)
  local updated = {}
  for key, value in pairs(runs) do updated[key] = value end
  if oldName then updated[oldName] = nil end
  updated[name] = stops -- nil removes the confirmed run from this copy only.
  local function write()
    local tmp, backup = path .. ".tmp", path .. ".bak"
    if io.exists(tmp) then assert(os.remove(tmp)) end
    local _, err = table.save(tmp, {runs=updated})
    assert(not err, err)
    local check = {}
    table.load(tmp, check)
    -- Verify the whole library, including an empty one after the last deletion.
    assert(type(check.runs) == "table")
    for key in pairs(check.runs) do assert(updated[key]) end
    for key, list in pairs(updated) do
      local saved = check.runs[key]
      assert(type(saved) == "table" and #saved == #list)
      for i, stop in ipairs(list) do
        assert(saved[i].hex == stop.hex and saved[i].label == stop.label)
      end
    end
    local previous = io.exists(path)
    if previous then
      if io.exists(backup) then assert(os.remove(backup)) end
      assert(os.rename(path, backup))
    end
    if not os.rename(tmp, path) then
      if previous then assert(os.rename(backup, path)) end
      error("rename failed")
    end
  end
  local ok, err = pcall(write)
  if not ok then say("Edit not saved. " .. tostring(err)) return false end
  runs = updated
  return true
end

local function info()
  local stops = runs[selected]
  return selected .. " " .. index .. "/" .. #stops .. " - " .. stops[index].label
end
local function reached()
  say("At " .. info() .. ".")
  index = index % #runs[selected] + 1
  say("Paused. Use irun next for " .. info() .. ".")
  openLink()
end

-- Observe only the trip we started. A timer never starts another trip.
local function checkTrip()
  if not journey or icesusRuns ~= R then return end
  if R.isTravelling() then return end
  local old = journey
  journey = nil
  revision = revision + 1
  if igoto and igoto.walk == old then
    local here, hex = igoto.currentRoom()
    if here == old.target and hex == runs[selected][index].hex then return reached() end
  end
  say("Travel interrupted. Use irun next to retry " .. info() .. ".")
  openLink()
end
local function watch(owner)
  if journey ~= owner or icesusRuns ~= R then return end
  checkTrip()
  if journey then tempTimer(0.25, function() watch(owner) end) end
end

local function go()
  if igoto.walk and igoto.walk.active then return say("Already travelling.") end
  local here, hex = igoto.currentRoom()
  if not here then return say("Wait for the mapper to locate you.") end
  local stop = runs[selected][index]
  if hex == stop.hex then return reached() end
  local map = icesus and icesus.mapper and icesus.mapper.idMap
  local id = map and map.idToRoom and map.idToRoom[stop.hex]
  if not id or not roomExists(id) or id == here then
    return say("Cannot locate " .. info() .. " on this map. Remap it or use irun skip.")
  end
  local outdoor = IcesusUI and IcesusUI.routes and IcesusUI.routes.job
  if outdoor and not outdoor.preview then say(travelWarning) end
  igoto.start(id, info())
  if igoto.walk and igoto.walk.active then
    journey = igoto.walk
    watch(journey)
  end
end

-- Links in the scrollback can outlive a trip, an edit, or even a script reload.
-- Only the current revision may act on stop numbers or start/cancel travel.
local function link(label, hint, action, color)
  local shown = revision
  cechoLink("<" .. (color or "sky_blue") .. ">[" .. label .. "]<reset>", function()
    if icesusRuns ~= R then return icesusRuns.command("") end
    checkTrip()
    if shown ~= revision then
      say("That menu is out of date. Choose again below.")
      return menu()
    end
    action()
  end, hint, true)
end
openLink = function()
  if not cechoLink then return end
  echo("  ")
  link("Open runs", "Show the current run or browse saved runs", function() menu() end)
  echo("\n")
end
local function prepare(label, prefix, hint)
  link(label, hint .. " Enter the text and press Enter.", function()
    prompt = {prefix=prefix, revision=revision}
    clearCmdLine()
    appendCmdLine("irun " .. prefix)
  end, "yellow")
end
local function button(label, command, hint, color)
  link(label, hint, function() R.command(command, true) end, color)
end
local function note(text)
  cecho("  <light_steel_blue>" .. text .. "<reset>\n")
end
local function heading(title)
  -- Leaving a confirmation page must also retire its removal button.
  revision = revision + 1
  cecho("\n<orange>IcesusUI<reset>  <light_steel_blue>" .. title .. "<reset>\n\n  ")
end
local function deleteLink(name, back)
  link("Delete run", "Review before deleting this entire run", function()
    local count = #runs[name]
    heading("Delete saved run?")
    echo('Delete "' .. name .. '" (' .. count .. (count == 1 and " stop" or " stops") .. ")?\n")
    note("This removes the entire run and all its stops.")
    echo("\n  ")
    link("Cancel", "Keep this run", back)
    echo("  ")
    link("Confirm delete", "Delete this run and its stops", function()
      if save(name, nil) then
        if selected == name then selected, index = nil, 1 end
        say('Deleted run "' .. name .. '".')
      end
      back()
    end, "salmon")
    echo("\n")
  end, "salmon")
end
local pageSize = 8
local function pageStart(n)
  return math.floor((n-1)/pageSize)*pageSize + 1
end
local function pages(first, total, show)
  if total <= pageSize then return end
  echo("\n  ")
  if first > 1 then
    link("Previous", "Show the previous page", function() show(first-pageSize) end)
    echo("  ")
  end
  echo(first .. "-" .. math.min(total, first+pageSize-1) .. " of " .. total)
  if first+pageSize <= total then
    echo("  ")
    link("More", "Show the next page", function() show(first+pageSize) end)
  end
  echo("\n")
end
local function library(first)
  local names = {}
  for name in pairs(runs) do names[#names+1] = name end
  table.sort(names)
  first = math.min(first, pageStart(math.max(1, #names)))
  heading("Saved runs")
  if selected then
    link("Current run", "Return without changing the next stop", function() menu() end)
    echo("  ")
  end
  if not journey then
    prepare("+ New run", "new ", "Name a new run.")
    echo("  ")
  end
  button("Help", "help", "Show run commands")
  echo("\n\n")
  if #names == 0 then
    note("Click + New run, type a name and press Enter.")
    note("Then use Mark here to save your first mapped room.")
  else
    for i=first,math.min(first+pageSize-1,#names) do
      local name = names[i]
      local count = #runs[name]
      echo("  ")
      if name == selected then
        link("Current", "Resume this run without moving", function() menu() end)
      elseif not journey then
        button("Open", "load " .. name, "Select this run at its first stop without moving")
      else
        echo("       ")
      end
      -- User text is plain console output, never markup or executable link code.
      echo("  " .. name .. "  (" .. count .. (count==1 and " stop)" or " stops)"))
      if not journey then
        echo("  ")
        deleteLink(name, function() library(first) end)
      end
      echo("\n")
    end
    pages(first, #names, library)
  end
  if journey then note("Finish or stop travel before switching runs.") end
end
local function editRow(n, count, confirm)
  echo("      ")
  if confirm then
    button("Confirm removal", "remove " .. n, "Remove this stop and rewind the run", "salmon")
    echo("  ")
    link("Cancel", "Keep the stop", function() menu(n) end)
  else
    prepare("Rename", "label " .. n .. " ", "Change this stop's label.")
    if n > 1 then
      echo("  ")
      button("Up", "move " .. n .. " " .. (n-1), "Move this stop up one place")
    end
    if n < count then
      echo("  ")
      button("Down", "move " .. n .. " " .. (n+1), "Move this stop down one place")
    end
    echo("  ")
    link("Remove", "Review before removing this stop", function() menu(n, true, true) end, "salmon")
    echo("  ")
    link("Done", "Close the stop editor", function() menu(n) end)
  end
  echo("\n")
end
menu = function(focus, editing, confirm)
  local stops = runs[selected]
  if not stops then return library(1) end
  focus = focus or index
  local first = pageStart(focus)
  heading("Run planner")
  link("Saved runs", "Browse all your runs", function() library(1) end)
  if not journey then
    echo("  ")
    prepare("+ New run", "new ", "Name a new run.")
    echo("  ")
    prepare("Rename run", "rename ", "Give the current run a new name.")
    echo("  ")
    deleteLink(selected, function() menu(focus) end)
  end
  echo("  ")
  button("Help", "help", "Show run commands")
  echo("\n\n")
  if #stops == 0 then
    echo("  " .. selected .. "  (no stops yet)\n")
    note("Mark a mapped room here, then walk to your next stop.")
  else
    cecho(journey and "  <orange>Travelling<reset>  " or "  <orange>Next<reset>  ")
    echo(info() .. "\n  ")
    if journey then
      button("Stop", "stop", "Cancel this run's travel and keep the same stop", "salmon")
    else
      button("Travel next", "next", "Travel to the highlighted stop and pause", "pale_green")
      echo("  ")
      button("Skip", "skip", "Advance one stop without moving")
      echo("  ")
      button("Reset", "reset", "Choose the first stop without moving")
    end
    echo("\n")
    note("Travel pauses at each stop. Avoid mixing irun and gt ow.")
  end
  if not journey then
    echo("  ")
    button("Mark here", "mark", "Save this room using its map name")
    echo("  ")
    prepare("Mark with label", "mark ", "Name and save this room.")
    echo("\n")
  end
  if #stops == 0 then return end
  echo("\n")
  if confirm then note("Removing this stop also resets the run to stop 1.")
  elseif not journey then note("Set next changes the destination without moving.") end
  for i=first,math.min(first+pageSize-1,#stops) do
    local n = i
    cecho(n==index and "  <orange>-><reset> " or "     ")
    if not journey then
      if n==index then cecho("<orange>  Next    <reset>")
      else button("Set next", "select " .. n, "Choose this stop without moving") end
      echo("  ")
      link("Edit", "Rename, reorder or remove this stop", function() menu(n, true) end)
      echo("  ")
    end
    echo(n .. ". " .. stops[n].label .. "\n")
    if editing and n==focus then editRow(n, #stops, confirm) end
  end
  pages(first, #stops, menu)
  if pageStart(index) ~= first then
    echo("  ")
    link("Show next", "Return to the highlighted stop", function() menu() end)
    echo("\n")
  end
end

local function execute(cmd, arg)
  if cmd == "" or cmd == "menu" then return menu() end
  if cmd == "help" then
    say([[irun   - open the clickable run planner
irun new NAME | irun rename NAME   - create or rename a run
Saved runs > Delete run   - review the name and confirm deletion
irun mark [LABEL]   - append this mapped room and save
irun list | irun load NAME | irun show
irun label NUMBER TEXT   - rename a stop
irun move FROM TO   - reorder stops by number
irun select NUMBER   - choose the next stop without moving
irun next   - Numpad / walks to one stop and pauses
              After the last stop, the next press starts at stop 1.
irun stop   - cancel this run's travel
irun skip | irun reset   - advance or rewind without moving
irun remove NUMBER   - remove a stop and rewind
]] .. travelWarning)
    return openLink()
  end
  if cmd == "list" then
    local names = {}
    for name, stops in pairs(runs) do names[#names+1] = name .. " (" .. #stops .. ")" end
    table.sort(names)
    return say(#names == 0 and "No runs yet. Use irun new NAME." or table.concat(names, ", "))
  end
  if cmd == "show" and selected then
    say(selected .. " (" .. #runs[selected] .. " stops)")
    for i, stop in ipairs(runs[selected]) do
      say((i == index and "-> " or "   ") .. i .. ". " .. stop.label)
    end
    return
  end
  if cmd == "stop" then
    if not journey then return say("No run travel active.") end
    journey = nil
    revision = revision + 1
    igoto.stop()
    return say("Cancelled. Use irun next to retry.")
  end
  if journey then return say("Already travelling. Use irun stop first.") end
  revision = revision + 1
  if cmd == "new" or cmd == "load" then
    local name = arg:lower()
    if name == "" then return say("Give the run a name.") end
    if cmd == "new" then
      if runs[name] then return say("Already saved. Use irun load " .. name) end
      if not save(name, {}) then return end
    elseif not runs[name] then return say("Unknown run. Use irun list.") end
    selected, index = name, 1
    return say("Selected " .. name .. ". " .. (#runs[name] == 0 and "Use irun mark." or "Next is " .. info()))
  end
  local stops = runs[selected]
  if not stops then return say("Use irun new NAME or irun load NAME first.") end
  if cmd == "rename" then
    local name = arg:lower()
    if name == "" then return say("Give the run a name.") end
    if runs[name] then return say("A run with this name already exists.") end
    if save(name, stops, selected) then
      selected = name
      say("Renamed run to " .. name .. ".")
    end
    return
  end
  if (cmd == "mark" or cmd == "next") and not (igoto and igoto.currentRoom and igoto.start) then
    return say("Enable Mapper Addon first.")
  end
  if cmd == "mark" then
    local id, hex = igoto.currentRoom()
    if not id or not hex then return say("This room isn't mapped yet.") end
    local updated = {unpack(stops)}
    if arg == "" then arg = (getRoomName(id) or "Room") .. " (#" .. id .. ")" end
    updated[#updated+1] = {hex=hex, label=arg}
    if save(selected, updated) then
      say("Saved " .. selected .. " #" .. #updated .. " - " .. arg)
      return #updated
    end
    return
  end
  if #stops == 0 then return say("No stops yet. Use irun mark.") end
  if cmd == "label" or cmd == "move" then
    local num, value = arg:match("^(%d+)%s+(.+)$")
    local n = tonumber(num)
    if not stops[n] then return say("Use irun label NUMBER TEXT or irun move FROM TO.") end
    local updated = {unpack(stops)}
    if cmd == "label" then
      updated[n] = {hex=stops[n].hex, label=value}
    else
      local dest = tonumber(value)
      if not stops[dest] then return say("Choose a valid destination number.") end
      table.insert(updated, dest, table.remove(updated, n))
      n = dest
    end
    if save(selected, updated) then
      -- Keep pointing at the same room occurrence, even with repeated stops.
      if cmd == "move" then
        for i, stop in ipairs(updated) do if stop == stops[index] then index = i break end end
      end
      say("Updated stop " .. n .. ". Next is " .. info())
      return n, true
    end
    return
  end
  if cmd == "select" then
    local n = tonumber(arg)
    if not stops[n] then return say("Use a stop number from irun show.") end
    index = n
    return say("Next is " .. info())
  end
  if cmd == "remove" then
    local n = tonumber(arg)
    if not stops[n] then return say("Use a stop number from irun show.") end
    local updated = {unpack(stops)}
    table.remove(updated, n)
    if save(selected, updated) then index = 1 say("Removed stop " .. n .. " and reset to the start.") end
    return
  end
  if arg ~= "" then return say("Unexpected argument. Type irun help for commands.") end
  if cmd == "next" then return go()
  elseif cmd == "skip" then index = index % #stops + 1
  elseif cmd == "reset" then index = 1
  else return say("Type irun help for commands.") end
  say("Next is " .. info())
end

function R.command(raw, clicked)
  checkTrip()
  local cmd, arg = raw:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  local prepared = prompt and raw:sub(1, #prompt.prefix) == prompt.prefix
  if prepared then
    local stale = prompt.revision ~= revision
    prompt = nil
    if stale then
      say("The run changed. Choose the edit again.")
      return menu()
    end
  end
  local focus, editing = execute(cmd, arg)
  if (clicked or prepared) and cmd ~= "help" then menu(focus, editing) end
end

local arg = matches[2] or ""
if arg=="update" or arg:match("^update +") or arg=="changelog" then
  return IcesusUIUpdates.command(arg)
end
if arg=="keys" or arg=="fkeys" then return icesus_fkeys.command("") end
if arg=="performance" or arg:match("^performance +") then
  return IcesusUI.performance.show(arg:sub(12))
end
if arg ~= "" and arg ~= "modules" and arg ~= "help" and not arg:match("^help +") then
  return IcesusUI.command(arg)
end

local topics = {
  {"Performance","Inspect live mapper timings, storage and memory.",
    {"iui performance","Open the performance dashboard."},
    {"iui performance map","Show room and ASCII drawing times."},
    {"iui performance db","Inspect storage, writes and retries."},
    {"iui performance routes","Show travel costs and route timings."},
    {"iui performance memory","Inspect Lua memory and map sizes."},
    {"iui performance reset","Clear only the performance statistics."}},
  {"Layout", "Resize the chat strip or restore the standard HUD.",
    {"iui full","Show the full chat strip."},{"iui compact","Reduce chat height."},
    {"iui off","Return to the core layout."},{"iui on","Restore the full interface."}},
  {"Chat", "Choose which messages appear above the game.",
    {"iui all","Show all feeds."},{"iui chat","Show channel chatter."},
    {"iui tells","Read private tells."},{"iui party","Read party messages."},
    {"iui reports","Read party reports."},{"iui local","Read nearby speech."}},
  {"Map", "Switch map views, inspect exits and adjust the viewport.",
    {"iui map","Show the map."},{"iui exits","Inspect exits."},{"iui atlas","Use atlas view."},
    {"iui native","Use the Mudlet map."},{"iui auto","Choose the map automatically."},
    {"iui center","Recenter the map."},{"iui fit","Fit the map to the panel."},
    {"iui pins","Review map pins."},{"iui data","Check live storage and outdoor visits."},
    {"Grey terrain","Unvisited. Enter a square to reveal its terrain colour.",false}},
  {"Travel", "Find rooms, save destinations and review your trail.",
    {"gt help","Browse travel commands."},{"rn NAME","Name the current room.","rn "},
    {"iui trail","Review your trail."},{"iui pause","Pause trail recording."},
    {"iui resume","Resume recording."},{"iui cleartrail","Clear the trail."}},
  {"Party", "Adjust the formation panel and member displays.",
    {"phelp","Open detailed party help."},{"party floating","Detach the party panel."},
    {"party integrated","Dock the panel."},{"party font 8","Set member text size."},
    {"party width 540","Set panel width."},{"party height 300","Set panel height."}},
  {"Combat", "Review fights, effects and repeated skills.",
    {"iui fight","Inspect the current encounter."},{"iui fights","List recent encounters."},
    {"iui effects","Review tracked effects."},{"loop","Repeat the last skill."},
    {"loop TARGET","Repeat against another target.","loop "},{"loopstop","Stop repeating the skill."}},
  {"Looper","Save shortcuts for one combat command at a time.",
    {"loops","Open the clickable shortcut menu."},
    {"loops add NAME COMMAND","Save one game command without sending it.","loops add "},
    {"loops save NAME","Name the last loop command.","loops save "},
    {"loops edit NAME COMMAND","Replace a saved command.","loops edit "},
    {"loops NAME","Start one saved command immediately.","loops "},
    {"loops stop","Stop the active loop, like loopstop."},
    {"loops delete NAME","Review the shortcut before deleting.","loops delete "},
    {"loops confirm NAME","Confirm the reviewed deletion.","loops confirm "},
    {"loops cancel","Cancel deletion and return to your list."},
    {"loops help","Read examples and usage."}},
  {"Session", "Review experience gains and reset tracking.",
    {"iui xp","Show session experience."},{"iui resetxp","Restart XP tracking and keep fight history."},
    {"iui reset","Reset the session and fight history."}},
  {"Runs", "Plan, edit and walk saved runs.",
    {"irun","Open the run planner or browse saved runs."},
    {"irun menu","Open the same planner."},
    {"irun help","Review run commands and travel warnings."},
    {"irun list","List saved runs and their stop counts."},
    {"irun new NAME","Create and select a run.","irun new "},
    {"irun load NAME","Select a run at its first stop.","irun load "},
    {"irun rename NAME","Rename the selected run.","irun rename "},
    {"irun show","Show numbered stops and the next destination."},
    {"irun mark","Save this mapped room with its map name."},
    {"irun mark LABEL","Save this room with a custom label.","irun mark "},
    {"irun label NUMBER TEXT","Rename a stop.","irun label "},
    {"irun move FROM TO","Reorder a stop by number. Keep the same destination.","irun move "},
    {"irun remove NUMBER","Remove one stop and reset to stop 1.","irun remove "},
    {"irun select NUMBER","Choose the next stop without moving.","irun select "},
    {"irun skip","Advance one stop without moving."},
    {"irun reset","Choose stop 1 without moving."},
    {"irun next","Numpad / walks one stop and pauses. Wraps to stop 1."},
    {"irun stop","Cancel travel and keep the destination."},
    {"Delete run","In Saved runs, click Delete run, check the name and confirm.",false}},
  {"Keys and targets", "Build your F2–F12 bar and name Scion targets.",
    {"fkeys","Open the clickable key editor."},{"iui keys","Open the key editor."},
    {"fkeys F2","Edit a key from F2 to F12."},{"fkeys custom","Switch to your own layout."},
    {"fkeys gaesati","Use Gaesati keys."},{"fkeys scion","Use Scion keys."},
    {"Label and Add command","Fill in a label and one command or alias per step, then click Save.",false},
    {"Clear key","Unbind a key or restore its default after confirmation.",false},
    {"srname ALIAS","Name the pending target.","srname "},
    {"srname ALIAS = DESCRIPTION","Save a target in this room.","srname "}},
  {"Skills","Repeat a skill with an optional target.",
    {"bj","Blow of justice."},{"bjj","Blow of justice with judgment."},
    {"bjs","Blow of justice with sacrifice."},{"bjs TARGET 10","Sacrifice 10% health.","bjs "},
    {"bjstop","Stop the skill loop."},{"kick","Kick."},{"sr","Shield rush."},
    {"sp","Shield punch."},{"ge","Gangrenous eviscerate."},{"da","Dark assault."},
    {"str","Strike."},{"masteryreset","Reset tracked mastery changes."}},
  {"Destinations","Walk to rooms and plan outdoor routes.",
    {"gt DEST","Walk to a room name, number or nickname.","gt "},
    {"gt stop","Cancel travel."},{"gt list","List outdoor destinations. Add text to filter."},
    {"gt plan #1","Preview a numbered destination, name or x,y."},
    {"gt ow #1","Travel to an outdoor destination."},
    {"gt plan roads #1","Preview a road route."},{"gt ow roads #1","Travel by road."}},
  {"Treasure","Solve a paper map and navigate to the marked spot.",
    {"la paper","Examine a treasure map."},{"gt treasure show","Show the saved location."},
    {"gt treasure map","Display the target."},{"gt treasure retry","Retry the puzzle."},
    {"gt treasure clear","Forget the target."},{"gt plan treasure","Preview the route."},
    {"gt treasure","Travel to the target."}},
  {"Room links","Manage nicknames and hidden exits.",
    {"rn list","List nicknames."},{"rn del NAME","Forget a nickname.","rn del "},
    {"rn go NAME","Walk to a nickname.","rn go "},
    {"hl PHRASE","Send an exit phrase and record the link.","hl "},
    {"hl DIR PHRASE","Record the direction and phrase.","hl "},
    {"hl list","List hidden exits."},{"hl check","Check hidden links."},
    {"hl del PHRASE","Remove a link.","hl del "}},
  {"Mapper settings","Maintain routes and mark dangerous rooms.",
    {"gt reweigh","Recalculate terrain weights."},{"gt relayout","Reposition this floor."},
    {"gt trace","Toggle step logging."},{"gt debug","Inspect the current room."},
    {"gt danger","Mark this room."},{"gt safe","Remove the danger flag."},
    {"gt danger list","List flagged rooms."},{"rd","Mark danger."},
    {"rd del","Clear danger."},{"rd list","Show danger flags."}},
  {"Movement","Use directions and recorded exit phrases."},
  {"Shortcuts","Read key bindings and automatic features.",
    {"Numpad 8 9 6 3 2 1 4 7","N, NE, E, SE, S, SW, W, NW. Ctrl adds walk.",false},
    {"Numpad 5, -, +","Look, up and down.",false},
    {"Numpad /","Walk one saved stop and pause (irun next).",false},
    {"F1","Use combat momentum.",false},
    {"Gaesati F3–F6","Carnage, Screech, Gorehowl, Terror.",false},
    {"Gaesati F7–F9","Shelter, Stampede, Bellow.",false},
    {"Scion F3–F6","Soul Rend, Fleshcraft, Darkness, Presence.",false},
    {"Scion F7–F11","Frenzy, Cursed Blood, Sacrifice, Putrefy, Bat Form.",false},
    {"Damage feedback","Pain messages add damage estimates automatically.",false},
    {"Smooth cooldowns","Cooldown bars update automatically.",false}},
  {"Updates","Check the public version and read the release notes.",
    {"iui update check","Look for a newer IcesusUI version now."},
    {"iui update","Download and install a newer public version."},
    {"iui changelog","Open the changelog on GitHub."},
    {"iui update off","Stop automatic version checks."},
    {"iui update on","Resume daily version checks."}},
  {"Help","Browse this command reference.",
    {"iui","Open all topics."},{"iui help","Open the index."},
    {"iui help full","List every command."},{"iui help find TEXT","Search the guide.","iui help find "},
    {"iui help help","Learn how links work."},{"iui modules","List installed components."}},
}

local byName={}
for _,topic in ipairs(topics) do byName[topic[1]]=topic end
local function add(topic,cmd,description,fill)
  table.insert(byName[topic],{cmd,description,fill})
end
add("Party","party clear","Clear the party display.")
for _,mode in ipairs({"full","compact","off","reset"}) do
  add("Chat","widechat "..mode,"Underlying wide chat control.")
end
for _,dir in ipairs({"north","south","east","west"}) do
  add("Map","iui "..dir,"Pan "..dir..".")
end
for _,option in ipairs({"on","off"}) do
  add("Map","ascii map "..option,"Toggle terrain symbols.")
  for key,label in pairs({planelock="Keep rooms on their floor.",adjacent="Alias for planelock.",
    annotate="Label hidden exits.",reroute="Use hidden phrases for directions."}) do
    add("Mapper settings","gt "..key.." "..option,label)
  end
end
for _,pair in ipairs({"n north","ne northeast","e east","se southeast","s south","sw southwest",
  "w west","nw northwest","u up","d down","in","out"}) do
  for dir in pair:gmatch("%S+") do add("Movement",dir,"Move "..pair:match("%S+$")..".") end
end
for _,key in ipairs({"reweight","tidy","mark danger","unmark","undanger","danger ls"}) do
  add("Mapper settings","gt "..key,"Alternative mapper spelling.")
end
for _,cmd in ipairs({"rn","hl","hl test","rn rm","rn delete","rn goto","hl rm","hl delete"}) do
  add("Room links",cmd,(cmd:find("rm") or cmd:find("delete")) and "Remove a saved entry." or "Nickname or hidden link shortcut.")
end
for _,cmd in ipairs({"mark","rm","unmark","clear","safe","ls"}) do
  add("Mapper settings","rd "..cmd,"Danger flag shortcut.")
end
add("Destinations","gt","Show destination help.")
local aliases={gt="goto",rn="rnick",hl="hlink"}
for _,topic in ipairs(topics) do
  for i=3,#topic do
    local row=topic[i]
    local short=row[1]:match("^%S+")
    if aliases[short] then
      local function expand(s) return (s:gsub("^%S+",aliases[short])) end
      table.insert(topic,{expand(row[1]),row[2],row[3] and expand(row[3])})
    end
  end
end

local width = math.min(getWindowWrap("main") or 90, math.floor((getMainWindowSize()-getBorderRight()-getBorderLeft())/math.max(1,(calcFontSize(getFontSize())))))
local compact = width < 80
local show
local function link(label, query, hint)
  cechoLink("<sky_blue>"..label.."<reset>",function() show(query) end,hint or label,true)
end
local function plannerLink()
  cecho("  ")
  cechoLink("<sky_blue>[Open run planner]<reset>",function()
    if icesusRuns and icesusRuns.command then return icesusRuns.command("") end
    echo("\n  Enable Icesus Runs to open the planner.\n")
  end,"Open saved runs without starting travel",true)
end
local function looperLink()
  cecho("  ")
  cechoLink("<sky_blue>[Open looper]<reset>",function()
    if icesusLoops then return icesusLoops.command("") end
    echo("\n  Enable skill-loop to manage shortcuts.\n")
  end,"Manage one-command shortcuts without starting combat",true)
end
local function keyLink()
  cecho("  ")
  cechoLink("<sky_blue>[Open key editor]<reset>",function()
    if icesus_fkeys then return icesus_fkeys.command("") end
    echo("\n  Enable Icesus FKeys to edit shortcuts.\n")
  end,"Edit F2 to F12 without activating a key",true)
end
local function heading(title, note)
  cecho("\n<orange>"..title.."<reset>"..(#title+#note+3>width and "\n  " or "  ").."<light_steel_blue>"..note.."<reset>\n\n")
end
local function example(row)
  if row[3]==false then
    cecho("  <white>"..row[1].."<reset>  "..row[2].."\n")
    return
  end
  local value = row[3] or row[1]
  cecho("  ")
  cechoLink("<yellow>"..row[1].."<reset>",function()
    clearCmdLine()
    appendCmdLine(value)
  end,"Edit in your input line",true)
  cecho((compact and "\n    " or string.rep(" ",math.max(2,22-#row[1]))).."<gainsboro>"..row[2].."<reset>\n")
end
function show(query)
  query = query:lower():gsub(" +"," "):gsub("^ ",""):gsub(" $","")
  local search = query:match("^find (.+)")
  if query == "" then
    heading("IcesusUI","Click a topic or type iui help TOPIC.")
    plannerLink()
    if compact then echo("\n") end
    keyLink()
    if compact then echo("\n") end
    looperLink()
    cecho("\n  <light_steel_blue>Try iui help map, iui help loop or iui help find party.<reset>\n\n")
    for i,t in ipairs(topics) do
      cecho("  ")
      link(t[1],t[1],t[2])
      if compact then
        cecho(i%2==0 and "\n" or string.rep(" ",20-#t[1]))
      else
        cecho(string.rep(" ",20-#t[1]).."<gainsboro>"..t[2].."<reset>\n")
      end
    end
  elseif query=="help" then
    heading("Using IcesusUI help","Blue links open pages. Yellow links prepare commands.")
    example({"iui help map","Open a topic."})
    example({"iui help find skill","Search commands and descriptions."})
    cecho("  Edit the input line, then press Enter to run it.\n")
  elseif query=="modules" then
    heading("IcesusUI modules","Included packages")
    echo("  Movement Keybinds | Momentum Keybutton | Icesus Damage Feedback | Party Info | skill-loop | Icesus Smooth Cooldowns | Mastery Changes | Icesus ASCII Mapper | Icesus Runs | Icesus Wide Chat | IcesusUI | Icesus Scion Invokes | Icesus FKeys | Mapper Addon\n")
  else
    local found=false
    if search then heading("Search results",search) end
    if query=="full" then heading("IcesusUI commands","Click a command to edit it.") end
    for _,t in ipairs(topics) do
      local selected = (t==byName["Keys and targets"] and query=="keys") or query==t[1]:lower() or (t==byName.Runs and query:match("^irun "))
        or (t==byName.Looper and (query=="loop" or query:match("^loops ")))
      for i=3,#t do
        local cmd=t[i][1]:lower()
        if query==cmd or (query~="iui" and query==cmd:match("^%S+")) or cmd=="iui "..query then selected=true end
      end
      local first=true
      for i=3,#t do
        local row=t[i]
        if selected or query=="full" or (search and (row[1].." "..row[2]):lower():find(search,1,true)) then
          if first then
            if selected then heading(t[1],"Click a command to edit it before sending.")
            else cecho("\n  "); link(t[1],t[1],t[2]); cecho("\n") end
            if t==byName["Keys and targets"] then keyLink(); echo("\n") end
            if t==byName.Updates and IcesusUIUpdates then
              cecho("  ")
              cechoLink("<sky_blue>[Check for updates]<reset>",function() IcesusUIUpdates.command("update check") end,"Check without installing",true)
              cecho("  ")
              cechoLink("<sky_blue>[What's new]<reset>",function() IcesusUIUpdates.command("changelog") end,"Open the changelog on GitHub",true)
              echo("\n\n")
            end
            if t==byName.Looper or (t==byName.Skills and query=="skills") then
              looperLink()
              cecho("\n  <light_steel_blue>Use one command at a time. Stop with loopstop before switching.<reset>\n\n")
            end
            if t==byName.Runs then
              plannerLink()
              cecho((compact and "\n  " or "   ").."<light_steel_blue>Finish irun or gt ow travel before switching.<reset>\n\n")
            end
            first=false
          end
          example(row)
          found=true
        end
      end
    end
    if not found then echo("\n  No matching commands. Try iui help find map.\n") end
  end
  cecho("\n  ")
  if query~="" then link("[All topics]",""); cecho("   ") end
  link("[Command list]","full")
  cecho("   ")
  link("[How to use help]","help")
  cecho("   ")
  link("[Modules]","modules")
  cecho("\n")
end
show(arg:gsub("^help *",""))

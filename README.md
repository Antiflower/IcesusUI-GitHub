# IcesusUI

**[Download IcesusUI.mpackage](IcesusUI.mpackage?raw=true)** · [Install](#install) · [Player guide](docs/guide.md) · [Release notes](CHANGELOG.md) · [Credits](NOTICE.md)

IcesusUI is a community interface for [Icesus](https://icesus.org/) in [Mudlet](https://www.mudlet.org/). Follow your party's health, read tells and check your next exit while the game scrolls. The map switches between an ASCII view of the Outworld and an indoor room map. Save a favourite route as a series of stops and walk it one stop at a time.

One installer brings together 14 components. The **official Icesus package** supplies the core interface, map and game updates. Install it first and keep it enabled.

[![IcesusUI in Mudlet with a slim character header, EXP bar and shortcuts above party chat, the clickable help menu in the main console, and the map, party and combat panels on the right](docs/screenshots/icesusui-overview.png)](docs/screenshots/icesusui-overview.png)

*Select the screenshot to see it at full size. The Party tab shows sample messages. Type `iui help` to open the menu shown here or [set up your own shortcuts](#custom-function-keys) starting with the empty F2 slot.*

| What would you like to do? | Start here |
| --- | --- |
| Check for updates or see what's new | [Updates](#updates) · [Changelog](CHANGELOG.md) |
| Find a command or make more room for game text | [Clickable help](#clickable-help) · [Layout and chat](#layout-and-chat) |
| Read the map or check your progress | [Map and exploration](#map-and-exploration) · [Grey and coloured terrain](#grey-and-coloured-terrain) |
| Preview a route or solve a paper map | [Travel and treasure](#travel-and-treasure) |
| Create, edit, walk or delete a saved run | [Run planner walkthrough](#run-planner) |
| Watch the front row or review a kill | [Party formation](#party-formation) · [Combat and effects](#combat-and-effects) |
| Save, edit or stop a repeating combat command | [Looper walkthrough](#loop-shortcuts) |
| Compare earned EXP with your current balance | [Experience and mastery](#experience-and-mastery) |
| Build a custom F2–F12 bar or check movement keys | [Key editor walkthrough](#custom-function-keys) · [Skills and key bindings](#skills-and-key-bindings) |
| Check map writes, speed or memory | [Performance](#performance) · [Backups and troubleshooting](#backups-and-troubleshooting) |

## Install

1. **Back up your profile.** Close the profile and copy its entire folder, including the map. A separate Icesus profile is a good place to try the UI.
2. Install the [official Icesus package](https://github.com/Icesus-mud/mudlet-package/releases/latest) in Mudlet. If you already use it, keep it installed.
3. **Upgrading from individual add-ons?** Stop any active travel and skill loops. Remove the [standalone components bundled here](docs/guide.md#upgrading-from-standalone-packages) and disable any updater that would reinstall them. Two active copies can send the same command twice.
4. Download **[IcesusUI.mpackage](IcesusUI.mpackage?raw=true)**. If GitHub shows the file page, choose **Download raw file**. Keep the filename so the atlas can find its terrain data.
5. In Mudlet, choose **Toolbox → Package Manager → Install** and select the downloaded file. Reopen the profile, connect and log in.
6. Type `iui help` in the game command line. You should see one clickable index. Type `iui modules` to see the 14 bundled components.

**Players don't need Python or Git.** The `IcesusUI.mpackage` file is ready to install in Mudlet. You can skip the [build and test instructions](#build-and-test-developers-only).

This build was developed with **Mudlet 5.1.2 on Windows**. The live mapper uses the `lsqlite3` and `yajl` libraries included in that installation. Offline tests covered the Icesus 1.0.23 mapper. A full live session with this public build on a fresh profile still needs verification.

## Updates

**Coming from 0.21.1 or earlier?** You need one manual upgrade to get the updater. Back up your profile, stop any travel or skill loop and remove the old **IcesusUI** in Mudlet's Package Manager. Leave the official **Icesus** package installed. [Download the current installer](IcesusUI.mpackage?raw=true), install it through Package Manager and reopen the profile. Type `iui update check` to verify the installed version.

Starting with 0.22.0, IcesusUI checks this GitHub repository once a day while the profile is open. If you're behind, you'll see a line like this in Mudlet. These version numbers are examples.

> [iui] IcesusUI 0.23.0 is out (you have 0.22.0): **iui update** installs it. **What's new**

- Click **What's new** to read the [changelog](CHANGELOG.md) in your browser. This leaves your installation alone.
- Click **iui update** in the notice to download and install the newer version. Finish combat, travel and any skill loop first. If another release appeared since the notice, check the new version number and click again.

Open `iui help updates` for **Check for updates** and **What's new**. The yellow examples in help fill your command line. The yellow **iui update** link in the notice starts the update directly.

| Command | What it does |
| --- | --- |
| `iui update check` | Check GitHub now without installing anything. |
| `iui update` | Check for a newer public version and install it if available. |
| `iui changelog` | Open the release notes on GitHub. |
| `iui update off` | Turn off daily checks for this profile. Manual checks still work. |
| `iui update on` | Resume daily checks. |

Before replacing IcesusUI, the updater checks the download, saves your profile and makes a [recovery copy](docs/guide.md#local-data-and-recovery). It tries to restore that copy if installation fails. Saved runs, key settings, looper shortcuts and map data live outside the package folder. An update replaces the packaged scripts, so keep a separate backup of any edits you made directly to them.

## Clickable help

Type `iui` or `iui help`. Try opening **Runs** and clicking the yellow `irun new NAME` example. Mudlet fills in `irun new` followed by a space. Type `Forest` and press **Enter** to create the run, or clear the line to cancel.

- **Blue links** open a topic or another page. **Open run planner** goes straight to your saved runs. **Open key editor** shows your F2–F12 shortcuts. **[Open looper](#loop-shortcuts)** lists saved combat commands.
- **Yellow examples** replace whatever is in your command line. Edit the text before pressing **Enter**. Words like `NAME` and `TARGET` stand for your own text.
- **White notes** explain features that work automatically or through buttons.

Try `iui help map` for one topic, `iui help find party` to search commands and descriptions, or `iui help full` for the entire reference. `iui help help` explains the colours.

## Layout and chat

The smaller character text and 25% thinner EXP bar move chat up by 24 pixels in the layout shown above. That gives the game console room for one more line at this font size while keeping both rows of shortcuts and all five chat lines visible.

Use `iui compact` for a shorter chat strip or `iui full` for more lines. The right side brings together the map, exits, party, combat and session information. The layout also adapts to smaller windows.

| Tab | Command | What appears there |
| --- | --- | --- |
| All | `iui all` | The combined chat feed |
| Chat | `iui chat` | Channel conversations |
| Tells | `iui tells` | Private messages |
| Party | `iui party` | Party conversation |
| Reports | `iui reports` | Party reports and local effect alerts |
| Local | `iui local` | Nearby speech |

Each filtered tab keeps up to 250 messages received while the UI is active this session. While you read **All**, incoming messages can still add unread counts to individual tabs. Your own messages leave those counts unchanged. Select a tab to clear its count.

Use `iui off` to return to the core layout and `iui on` to bring the panels back. Hiding the panels leaves travel and skill loops running.

## Map and exploration

Start with `iui auto`. Outside, the atlas draws terrain with text characters. Inside, Mudlet shows mapped rooms and their connections. Click the map title to switch views, or choose `iui atlas` or `iui native` directly.

| Indoor room map | Map data |
| --- | --- |
| [![Connected rooms beyond the Village of Highhill with a red player marker](docs/screenshots/indoor-room-map.png)](docs/screenshots/indoor-room-map.png) | [![Map data showing live storage, the current room, indexed rooms, areas and outdoor exploration count](docs/screenshots/map-data.png)](docs/screenshots/map-data.png) |
| Follow the lines between rooms. **CENTER** returns to your room and **FIT** shows the current floor. | Click **DATA** to see the current room and how many outdoor squares you've explored. Click **MAP** to return. |

### Grey and coloured terrain

Each square on the Outworld map represents one room.

- **Grey means unexplored.** Your profile has no recorded visit to that room. You can still read the ASCII terrain symbols to see what lies ahead.
- **Coloured means explored.** Walk onto a grey square and the mapper records your visit. The symbol stays the same and gains its terrain colour, which you can see after you move on.

Panning and previewing routes leave your exploration count unchanged.

| Near Highhill | Near the city |
| --- | --- |
| [![Outworld near Highhill with a narrow trail of green terrain and gold roads across mostly grey squares](docs/screenshots/outworld-highhill.png)](docs/screenshots/outworld-highhill.png) | [![Outworld near the city with grey terrain on the left, coloured terrain on the right and blue water below the player](docs/screenshots/outworld-city.png)](docs/screenshots/outworld-city.png) |
| Look along the gold road east of `@`. The grey forest on either side shows where you can still explore. | Compare the grey `p` squares on the left with the green `p` squares on the right. Both show the same terrain, but you've only visited the green ones. |

On explored ground, roads and bridges appear gold, forests green and waterways blue. Pins and route highlights use their own colours even over unexplored terrain. A visible path can still be blocked in the game.

### Atlas symbols and controls

| Atlas symbol | Meaning |
| --- | --- |
| `@` | Your current position outdoors |
| `*` | Last known outdoor position |
| `+` | Centre of a preview |
| `?` | Entrance |
| `L` | Landmark |
| `X` | Treasure target |

Use **+** and **−** to change the scale. `iui north`, `iui south`, `iui east` and `iui west` scroll the view without moving your character. `iui center` returns to your position. `iui fit` fits the current floor in the room map or restores the usual atlas text size. Click the atlas footer or type `iui pins` to review markers. Use `iui data` to check exploration and storage information.

### Exits and movement history

Switch between `iui map` and `iui exits`. **Direction** and **Special** show exits reported by the game. **Personal** shows saved exit commands. Check a **Conflict** before relying on a saved link. A starred **Landmark** identifies a place in the area and may be several rooms away.

`iui trail` shows your recent movements and their outcomes. The trail keeps up to 200 entries. `iui pause` and `iui resume` control trail recording. `iui cleartrail` clears that history. Pausing the trail leaves your character moving if a trip is underway.

## Travel and treasure

> **Use one travel command at a time.** Running `gt ow` and `irun next` together can send two moves. Finish the trip or use `gt stop` for mapper travel or `irun stop` for a saved run before switching.

### Find an outdoor destination

1. Use `gt list` to see known entrances and outdoor nicknames. Add part of a name to narrow the search, as in `gt list forest`.
2. Read the results. If the first one is right, type `gt plan #1` to **preview** the route. The atlas highlights the path. The number always refers to your latest search.
3. When you are ready, `gt ow #1` **starts walking**. Use `gt stop` to cancel.

You can substitute a name or `x,y` coordinates for `#1`. For a road-only route, preview with `gt plan roads #1` and travel with `gt ow roads #1`. The destination must be on a road.

The planner favours known exits and estimates missing connections from terrain. It can try up to four detours around obstacles. Combat or exhaustion can interrupt the trip. Watch the game output as you travel.

### Remember rooms and hidden exits

- **Name a room.** Stand in a mapped room and type `rn home`. Check `rn list`. Later, `rn go home` or `gt home` starts walking back. `gt DEST` also accepts a mapped room name or number. `rn del home` removes the nickname.
- **Learn an exit.** `hl PHRASE` or `hl DIR PHRASE` sends the actual exit command and records the link when you cross. Use it only when ready to move. Check saved links with `hl list` and `hl check`. Remove one with `hl del PHRASE`.
- **Flag danger.** `rd` marks the current room, `rd list` shows flagged rooms and `rd del` clears the current flag. The longer forms are `gt danger`, `gt danger list` and `gt safe`.

<details>
<summary>Advanced mapper controls</summary>

Use `gt help` for the travel reference. Each of these settings accepts `on` or `off`.

| Setting | What it controls |
| --- | --- |
| `gt annotate on` | Labels for hidden exits |
| `gt reroute on` | Substitution of saved exit phrases for directions |
| `gt planelock on` | Keeping mapped rooms on their floor |
| `ascii map on` | Terrain symbols on the room map |

Use `gt debug` to inspect a room and `gt trace` to toggle step logging. `gt reweigh` recalculates terrain costs and `gt relayout` repositions the current floor. Back up the map before making broad changes.

</details>

### Solve a treasure map

Examine a tattered paper with `la paper`. A unique match places a gold `X` on the atlas. You stay where you are until you choose to travel.

- `gt treasure show` prints the location. `gt treasure map` displays it on the atlas.
- `gt treasure retry` tries the match again. `gt treasure clear` forgets the target.
- `gt plan treasure` previews the route. **`gt treasure` starts walking.** Digging is up to you.

## Run planner

A run is an ordered list of mapped rooms. The planner saves your stops automatically and finds a path to each one when you ask. This works well for a hunting circuit where you want to pause between encounters.

### Try a two-stop run

The screenshots use a demo run called `forest` with simulated travel. To follow along in Icesus, pick two nearby mapped rooms you can safely walk between in both directions. Use the newest menu after each change because older links can expire.

#### Create a run

Type `irun` or click **Open run planner** in `iui help`. Click **+ New run**. Mudlet fills in `irun new` and a space. Type just `forest` and press **Enter**. If you already created it in the help example, open that run instead.

[![Empty Saved runs menu with the yellow + New run link and instructions for saving the first room](docs/screenshots/runs-new.png)](docs/screenshots/runs-new.png)

#### Mark two stops

1. In your first room, click **Mark here** once. The planner saves the room's map name and number, shown here as `Village gate (#101)`.
2. Walk to the second room yourself. Click **Mark with label**, type `Forest path` after the prepared text and press **Enter**. The planner saves this label for stop 2.

[![New forest run with no stops yet and the Mark here and Mark with label links](docs/screenshots/runs-mark.png)](docs/screenshots/runs-mark.png)

#### Edit a stop

Click **Edit** beside **2. Forest path**, then **Rename**. Type just `North trail` so the full line reads `irun label 2 North trail`. Press **Enter**, check that stop 2 now reads **North trail** and click **Done**.

[![Stop 2 expanded under Forest path with Rename, Up, Remove and Done links](docs/screenshots/runs-edit.png)](docs/screenshots/runs-edit.png)

**Up** and **Down** change the order while keeping the same destination selected. **Remove** asks you to confirm removal of just that stop and resets the selection to stop 1. **Rename run** changes the name of the whole route.

#### Walk a saved run

With a run selected, **press `/` on the number pad** to walk to the next stop and pause. Press it again when you're ready to continue. Each press does the same thing as typing `irun next` or clicking **Travel next**. The regular `/` key still types a slash.

To return to a run later, click **Saved runs** and choose **Open** beside its name. **Current** returns to the active run. For this example, stay in the second room and click **Reset**. The orange **Next** arrow should point to stop 1, **Village gate**. **Reset**, **Skip** and **Set next** only change the selection.

[![The renamed North trail at stop 2, the orange Next arrow at Village gate and the green Travel next link](docs/screenshots/runs-walk.png)](docs/screenshots/runs-walk.png)

> **Numpad / and Travel next start walking immediately.** Finish any `gt ow` trip or cancel it with `gt stop` first. Mixing the two can send duplicate moves.

Press **Numpad /** once or click **Travel next**. To cancel the walk and keep the destination selected, type `irun stop` or click **Stop** in the planner. On arrival, look for **Paused**. Here the planner reached **Village gate** and is waiting for you to continue to **North trail**.

[![Travel to Village gate with a red Stop link, followed by the Paused message for North trail and the Open runs link](docs/screenshots/runs-pause.png)](docs/screenshots/runs-pause.png)

When you're ready for stop 2, press **Numpad /** again. You can also click **Open runs**, check **Next**, then click **Travel next**. After the last stop, the planner selects stop 1 again and waits. If you're already at the selected stop, the same command advances the selection without walking.

#### Delete a saved run

Once travel has stopped, open **Saved runs** and click **Delete run** beside the run you want to remove. Check both the name and the stop count. The example below shows `forest` with **2 stops**.

[![Saved runs lists forest with two stops and Delete run, followed by the confirmation with Cancel and Confirm delete](docs/screenshots/runs-delete.png)](docs/screenshots/runs-delete.png)

Choose **Cancel** to keep the run or **Confirm delete** to remove the entire run and all its stops.

### Run commands

<details>
<summary>All 18 run commands, also available in iui help runs</summary>

| Command | Action |
| --- | --- |
| `irun` | Open the clickable planner |
| `irun menu` | Reopen the same menu |
| `irun help` | Read the run commands and travel warnings |
| `irun list` | List saved runs and stop counts |
| `irun new NAME` | Create and select a run |
| `irun load NAME` | Select a saved run at stop 1 |
| `irun rename NAME` | Rename the selected run |
| `irun show` | Inspect numbered stops and the next destination |
| `irun mark` | Append the current room using its map name |
| `irun mark LABEL` | Append the current room with a custom label |
| `irun label NUMBER TEXT` | Rename a stop |
| `irun move FROM TO` | Reorder a stop while keeping the same destination selected |
| `irun remove NUMBER` | Immediately remove one stop and reset to stop 1 |
| `irun select NUMBER` | Pick the next stop without walking |
| `irun skip` | Advance the selection without walking |
| `irun reset` | Select stop 1 without walking |
| `irun next` | Walk to one stop and pause. Shortcut **Numpad /** |
| `irun stop` | Cancel this trip and keep the destination |

</details>

## Party formation

The party panel shows a **3 × 3 formation** with the front row at the top. A star marks the leader and your name appears in gold. Each member's health (HP), spell points (SP) and endurance (EP) change colour as reserves fall, from green through yellow and orange to red below 30%.

The panel appears when party data arrives. Type the game command `ps` to refresh positions, roles and vitals. `iui party` opens party **chat**. Use `phelp` for formation controls.

| Command | Result |
| --- | --- |
| `party floating` or `party integrated` | Detach the panel or dock it again |
| `party font 12` | Set the text size from 8 to 24 |
| `party width 540` and `party height 300` | Request dimensions in pixels. The panel can grow to fit the text |
| `party clear` | Clear the displayed members while staying in the party |

Party display settings last through a script reload and reset when you restart the profile.

## Combat and effects

During a fight, the encounter panel shows your time in combat, enemies, health bars and wound information. Hover over an enemy for details. **WOUNDED?** means a message suggests a wound and the UI is waiting for confirmation. Click the panel to cycle through pages when there are more enemies than fit.

- `iui fight` shows the current or most recent encounter. One uninterrupted stretch of personal combat can include several kills.
- `iui fights` lists the last ten completed encounters. Click a kill to see the damage breakdown, contributors, party share and bonus when the game provides them.
- Damage feedback adds estimates to recognised pain messages. The kill report supplies the recorded breakdown. Cooldown bars update smoothly between game updates.

`iui effects` lists reported effects, karmas and stealth, plus the last 20 endings or removals the UI observed. Run the game's `effects` command periodically to compare beneficial effects with the previous list. Alerts appear locally in the console and **Reports** tab. Some changes are only visible when a fresh update arrives.

## Experience and mastery

Type `iui xp` to check awards, elapsed time and earned experience. EXP per hour appears after the first minute.

**Earned EXP** counts fresh positive awards from the game. A kill report can describe the same reward without adding it twice. **Net EXP** tracks the change in your balance since the session began. If you earn 10,000 EXP and spend 3,000, the panel can show 10,000 earned and +7,000 net.

- `iui resetxp` starts a fresh measurement and keeps recent fights. The panel's **Reset** button does the same after a second click within five seconds.
- `iui reset` clears session tracking and fight history.
- Mastery Changes compares complete mastery and tactic tables with your previous readings. `masteryreset` clears those local comparisons. Display each table again to establish a new starting point.

## Skills and key bindings

### Loop shortcuts

The looper repeats **one game command** each time you have an opening in combat. You can save several shortcuts, but only one runs at a time. The looper cannot rotate between skills or spells.

The screenshots show a simulated loop called `rush`. You can follow along through the edit step without sending anything to Icesus.

#### Open the looper

Type `iui help` and click **Open looper** beside **Open key editor**. You can also type `loops` directly. Keep the **s** on the end. Typing `loop` can start your last skill again.

[![The top of iui help with Open looper to the right of Open key editor](docs/screenshots/loops-index.png)](docs/screenshots/loops-index.png)

#### Add a shortcut

Choose an unused one-word name starting with a letter. If you already have a shortcut called `rush`, use a different name throughout the example.

[![Empty Loop shortcuts menu with the yellow + Add command link and a shield rush example](docs/screenshots/loops-add.png)](docs/screenshots/loops-add.png)

1. Click the yellow **+ Add command** link. Mudlet fills in `loops add` and a space.
2. Type just `rush use shield rush`. The first word, `rush`, names the shortcut. The rest, `use shield rush`, is the command you would send to Icesus.
3. Check that the full line reads `loops add rush use shield rush`, then press **Enter**. Look for **Saved rush** and the command under **Start rush**.

Use a full game command, since the looper doesn't expand Mudlet aliases. Avoid command separators when typing. Mudlet can send text after a separator before you save.

#### Edit the target

Click **Edit rush**. Mudlet puts `loops edit rush use shield rush` on the command line.

[![Saved rush shortcut showing use shield rush and the prompt to edit the command and press Enter](docs/screenshots/loops-edit.png)](docs/screenshots/loops-edit.png)

Add a space and `at orc` at the end so the line reads `loops edit rush use shield rush at orc`. Press **Enter** and check that the saved command now ends in `at orc`.

Use the newest menu after each change. If an older link has expired, type `loops` to reopen your list.

#### Start and stop a loop

> **Start sends the command immediately.** Check the skill and target first. If you're just setting up shortcuts, skip this step. Stop any active loop before choosing another.

When you're ready, click **Start rush** once or type `loops rush`. The **Looping** message shows the exact command. You can click **Stop** right there.

[![Updated rush shortcut targeting an orc, followed by the Looping message and the Stop and Open looper links](docs/screenshots/loops-start.png)](docs/screenshots/loops-start.png)

To check what's running, click **Open looper** or type `loops`. Look for **Active** and the red **Stop** link beside **Help**. Click **Stop** or type `loopstop` to end the current loop.

[![Running loop with Active showing use shield rush at orc and a red Stop link beside Help](docs/screenshots/loops-active.png)](docs/screenshots/loops-active.png)

#### Save the last command

After you click **Stop**, look for **Loop stopped**. The menu now shows **Last** in place of **Active**. If you used `loopstop`, type `loops` to see the menu again.

[![Stopped loop showing Last, the yellow Save last link and the prompt to type a shortcut name](docs/screenshots/loops-stopped.png)](docs/screenshots/loops-stopped.png)

**Save last** appears once you have a previous loop command. To save it under a new name, click **Save last**, type just `opener` and press **Enter**. The full line is `loops save opener`. This keeps `rush` and adds `opener` without starting either one.

#### Delete a shortcut

Click **Delete rush**. Check the name and command in the prompt. Choose **Cancel** to keep it or **Confirm delete** to remove just `rush`. In this example, `opener` stays in the list.

[![Saved opener and rush shortcuts with a prompt to delete rush, plus Cancel and Confirm delete links](docs/screenshots/loops-delete.png)](docs/screenshots/loops-delete.png)

Editing or deleting a shortcut leaves the active and last commands alone. A new attack can restart the last command even after you stop. See [Repeating skills](#repeating-skills) to turn off automatic restarts.

#### Looper commands

Your saved shortcuts stay in your Mudlet profile across restarts. Click **Help** in the menu for a quick reference.

| Click | Type | Result |
| --- | --- | --- |
| **Open looper** | `loops` | Show shortcuts and the active or last command |
| **+ Add command** | `loops add rush use shield rush` | Save a new shortcut |
| **Save last** | `loops save opener` | Save the last loop command under a new name |
| **Edit rush** | `loops edit rush use shield rush at orc` | Change the saved command without starting it |
| **Start rush** | `loops rush` | Start repeating the saved command |
| **Stop** | `loops stop` or `loopstop` | Stop the active loop. `loops stop` also reopens the menu |
| **Delete rush** | `loops delete rush` | Review the shortcut before removing it |
| **Confirm delete** or **Cancel** | `loops confirm rush` or `loops cancel` | Remove the reviewed shortcut or keep it |
| **Help** | `loops help` or `iui help loops` | Read the command reference |

### Repeating skills

Open `iui help skills` to see the shortcuts. Using an enabled skill shortcut starts a loop. `loop` repeats the last skill and `loop TARGET` changes its target. Use **`loopstop`** or **`bjstop`** to stop the active loop.

> A later attack can restart the last skill automatically. To turn off that behaviour, open Mudlet's trigger editor and disable **skill-loop auto-start on new attack**.

| Shortcut | Skill | Default |
| --- | --- | --- |
| `sr` / `sp` | Shield Rush / Shield Punch | Enabled |
| `ge` / `da` | Gangrenous Eviscerate / Dark Assault | Enabled |
| `str` | Strike | Enabled |
| `kick` | Kick | Disabled |
| `bj` / `bjj` / `bjs` | Blow of Justice, its judgment variant and its sacrifice variant | Disabled |

To enable a disabled shortcut, open **Aliases** in Mudlet's script editor, expand **skill-loop** and enable the entry you want. Check for an existing shortcut with the same name first. The sacrifice variant spends health. For example, `bjs TARGET 10` requests a 10% sacrifice.

### Movement and function keys

Use the number pad for movement. Hold **Ctrl** with a direction to request road walking. **5** looks, **−** goes up and **+** goes down. **Numpad /** [walks a saved run](#walk-a-saved-run) one stop at a time.

```text
7 NW     8 N     9 NE
4 W      5 Look  6 E
1 SW     2 S     3 SE
```

### Custom function keys

This walkthrough builds two shortcuts beside your EXP gauge. **F11 Modules** lists the components in IcesusUI. **F12 Status** shows your session EXP followed by your effects. Both shortcuts use local reports, so you can try them without sending anything to the game.

<a href="docs/screenshots/keys-custom-bar.png"><img src="docs/screenshots/keys-custom-bar.png" width="483" alt="The finished Mudlet key bar showing F1 Momentum, F11 Modules and F12 Status"></a>

**In Mudlet, click a label on the bar to edit it. Press the physical key to run it.** F1 stays reserved for Momentum. You can assign F2 through F12.

#### Choose your layout

1. Type `iui help` and click **Open key editor**. You can also open it directly with `fkeys` or `iui keys`.
2. Click **Custom** at the top. The active layout appears in green. Custom starts empty and keeps its own shortcuts, so your **Gaesati** and **Scion** settings stay intact.
3. Check that F11 and F12 say **Unassigned**. If you already use either key here or elsewhere in Mudlet, pick another free key for that example.

[![Clickable function key menu with Custom selected in green and F2 through F12 unassigned](docs/screenshots/keys-custom-menu.png)](docs/screenshots/keys-custom-menu.png)

#### Give F11 a single command

1. Click **F11** in the menu, then **Label**. Mudlet fills in `fkeys label` and a space. Type just `Modules` and press **Enter**.
2. Click **Add command**. Type `iui modules` after the prepared text and press **Enter**. The complete line reads `fkeys action 1 iui modules`.
3. Check that the preview says **F11 Modules** and the first command is `iui modules`. Click **Save**. Press **F11** once to see one list of included components.

[![F11 editor with the Modules label, one iui modules command and the green Save link](docs/screenshots/keys-f11-modules.png)](docs/screenshots/keys-f11-modules.png)

#### Give F12 two commands

Click **F12** in the menu. Follow these rows in order, pressing **Enter** after each one. The yellow links supply the first part of the line. Type only the middle column.

| Click | Type | Complete input before pressing Enter |
| --- | --- | --- |
| **Label** | `Status` | `fkeys label Status` |
| **Add command** | `iui xp` | `fkeys action 1 iui xp` |
| **Add command** again | `iui effects` | `fkeys action 2 iui effects` |

Before saving, check that **Edit 1** shows `iui xp` and **Edit 2** shows `iui effects`.

[![F12 Status preview with iui xp on the first row and iui effects on the second, each with Edit and Remove links](docs/screenshots/keys-f12-status.png)](docs/screenshots/keys-f12-status.png)

Click **Save**. The menu now lists both shortcuts. The arrow between the F12 commands shows their running order.

[![Saved F11 Modules and F12 Status shortcuts with an arrow from iui xp to iui effects](docs/screenshots/keys-saved-commands.png)](docs/screenshots/keys-saved-commands.png)

Press **F12** once. You should see one **[EXP]** report followed by one **[Effects]** report. Hover over **F12 Status** on the bar to review the sequence, even when a narrow window shortens the label.

Use a separate **Add command** step for each game command or Mudlet alias. Steps run in order without waiting for replies. Putting a command separator in the input line can cause Mudlet to send the next command while you're still editing.

#### Switch layouts and reload

Select **Gaesati** or **Scion** in `fkeys` to switch immediately. The bar shows that layout's bindings. Select **Custom** again to bring back **F11 Modules** and **F12 Status**. The same switches work from the command line with `fkeys gaesati`, `fkeys scion` and `fkeys custom`.

Leave **Custom** selected and reload the same Mudlet profile when you're ready. Both labels should return automatically. The reports stay quiet until you press a key. If a report appears twice, check the editor for a repeated step and Mudlet's key bindings for a second assignment to that key.

#### Change or remove a shortcut

- Click **F12 Status** on the bar or type `fkeys F12`. Choose **Edit 2** to change the second command or **Remove 2** to keep only the EXP report. Click **Save** to apply the change or **Cancel** to discard it.
- To free a key, choose **Clear key** and then **Confirm clear**. This affects only the selected layout.
- To recover a built-in action you changed or cleared, select its original layout and key, then choose **Restore default** and **Confirm restore**.

Use the newest menu after each change. See the [key editor guide](docs/guide.md#editing-function-keys) for the complete controls and [local data and recovery](docs/guide.md#local-data-and-recovery) for the settings files to back up.

<details>
<summary>Compare the original Gaesati and Scion bindings</summary>

| Key | Gaesati | Scion |
| --- | --- | --- |
| F2 | — | — |
| F3 | Carnage | Soul Rend |
| F4 | Screech | Fleshcraft |
| F5 | Gorehowl | Mantle of Darkness |
| F6 | Terror | Presence of the Dark Master |
| F7 | Shelter | Blood Frenzy |
| F8 | Stampede | Cursed Blood |
| F9 | Bellow | Blood Sacrifice |
| F10 | — | Putrefy |
| F11 | — | Bat Form |
| F12 | — | — |

Soul Rend and Putrefy select from active combat targets. If the UI needs a shorter name, use `srname ALIAS` for the pending target or `srname ALIAS = DESCRIPTION` with the full creature description while in its room. Use a name without a number so the UI can reuse it.

</details>

## Performance

Type `iui performance` to open the clickable dashboard. Select a page or type its command directly.

| Page | Command | What to look for |
| --- | --- | --- |
| Map | `iui performance map` | Room processing, indoor preparation, ASCII drawing times and refresh counts |
| Database | `iui performance db` | Storage status, file size, pending records and failed writes |
| Routes | `iui performance routes` | Path search timings and terrain cost updates |
| Memory | `iui performance memory` | Lua memory across the entire profile, room counts and loaded terrain rows |
| Reset stats | `iui performance reset` | Clear performance counters only. Your map, runs and session totals stay intact |

To compare two sessions, use the same profile, map view and route. Reset the counters before each walk and check the same pages afterwards. **Profile Lua memory** includes other installed scripts. Mudlet's native map consumes additional memory outside this figure.

## Backups and troubleshooting

The mapper records visits, indoor rooms and exit changes as you explore. There is no routine map save command to run. The public terrain file is a snapshot. Your exploration, nicknames and saved runs live in your own profile.

For a backup, check `iui performance db` for pending writes, then close the profile and copy the whole profile folder. When restoring, take `Icesus.map.dat`, `Icesus.idmap.lua`, `IcesusUI-map.sqlite3` and any database companion files from the **same backup**. Saved runs use `IcesusRuns.lua` and `IcesusRuns.lua.bak`. See [local data and recovery](docs/guide.md#local-data-and-recovery) for other profile files and rollback steps.

| Symptom | First check |
| --- | --- |
| A command or key fires twice | Check Package Manager for older [standalone copies](docs/guide.md#upgrading-from-standalone-packages). For extra movement, stop both travel modes before starting another trip. |
| The map or session panel is waiting for data | Confirm that the official package is active and log in. IcesusUI uses the game's live status feed, called GMCP, for information such as your room and vitals. |
| The atlas stays on screen indoors | Use `iui auto` to restore automatic switching. Check `iui data` for the current atlas state. |
| A panel is missing | Enlarge the Mudlet window and try `iui on`. For a party panel, use `ps` while grouped. |
| A planner link has expired | Type `irun` for a fresh menu and check the selected stop. |
| Map writes stay pending | Keep the profile open. Check `iui performance db` for storage errors and make sure Mudlet can write to the profile folder. |

## Build and test (developers only)

**Installing IcesusUI to play?** Follow the [installation steps](#install) and skip the commands below.

To change IcesusUI, edit the bindings in [src/package.xml](src/package.xml) and the Lua files in [src](src/). The `src` attributes specify which files to combine and in what order. From the repository root, use Python 3.10 or later.

```sh
python build.py
python build.py --check
python tests/check.py
```

The first command builds `IcesusUI.mpackage` using Python's standard library. The second checks that the installer matches the source without rewriting it. The third runs the offline tests. They look for Mudlet's Windows DLL or a system Lua 5.1 shared library. To choose a library explicitly, set `LUA51_LIBRARY` to its full path.

The installer contains only `config.lua`, `IcesusUI.xml` and `terrain.txt`. The [GitHub check](.github/workflows/check.yml) verifies the committed installer and runs the offline tests without installing anything in a game profile.

To publish an update, increase the three-part version in `config.lua`, add release notes to `CHANGELOG.md` and run the commands above. Push those files, the source changes and the rebuilt `IcesusUI.mpackage` to `main` together. The updater reads the published version from `config.lua`. A documentation-only push with the same version won't trigger an update notice.

[Back to top](#icesusui) · [Player guide](docs/guide.md) · [Release notes](CHANGELOG.md) · [Credits and sources](NOTICE.md)

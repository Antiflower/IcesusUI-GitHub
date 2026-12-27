# IcesusUI player guide

## Upgrading from standalone packages

Back up the entire profile before changing packages. Stop ongoing travel and skill loops. Keep the official **Icesus** core. Remove older standalone copies of the components below from the profile you are upgrading, then install just one copy of IcesusUI. Leaving two copies active can duplicate key presses, commands or messages.

| Area | Included components |
| --- | --- |
| Layout and party | IcesusUI, Icesus Wide Chat, Party Info |
| Mapping and travel | Mapper Addon, Icesus ASCII Mapper, Icesus Runs, Movement Keybinds |
| Combat and progress | Momentum Keybutton, Icesus Damage Feedback, skill-loop, Icesus Smooth Cooldowns, Mastery Changes |
| Targeting and keys | Icesus Scion Invokes, Icesus FKeys |

If another updater manages old standalone copies, turn off those updates before switching. Reopen the profile after replacing packages. Use `iui modules` to check the included components.

## Save a short run

[Follow the illustrated run planner walkthrough](../README.md#run-planner) to create, edit, walk and delete a two-stop run.

1. At a mapped room, open `iui help` and click **Open run planner**. Click **+ New run**, type a name and press Enter.
2. Click **Mark here** to save the room's map name. To use a different name, choose **Mark with label** instead. Walk to the next room and repeat.
3. **Edit** beside a stop lets you rename, reorder or remove it. Reordering preserves the destination. Removing a stop resets the run to stop 1.
4. **Set next**, **Skip** and **Reset** change the selected stop without moving. Press **Numpad /**, type `irun next` or click **Travel next** to walk to one stop and pause. If you are already there, the planner advances without walking. After the last stop, the first becomes next again.
5. **Stop** cancels the trip and keeps the destination selected. **Delete run** shows the run name and stop count. Choose **Cancel** or **Confirm delete**.

Use the newest menu after editing or travelling. Old links can expire when the run changes. See `iui help runs` for the keyboard commands.

## Map and navigation

Outdoors, `@` marks your location. Grey tiles show the shape of unvisited terrain. Visiting reveals its colours. The terrain grid alone cannot tell you whether a passage is open. The mapper uses actual exits when available. `iui auto` switches back to the room map indoors.

- `rn NAME` saves a nickname for the current room. Use `rn list` to browse nicknames.
- `gt plan #1` previews the first result of the latest destination search. `gt ow #1` starts outdoor travel. Use `gt stop` to stop it. Keep this travel separate from `irun next`.
- `iui data` shows atlas data. `iui performance db` shows outstanding map writes and failures. If writes remain pending, keep the profile open and check for storage errors.
- `iui performance memory` reports Lua memory across the profile. Mudlet's native map uses additional memory.

## Skills and key bindings

The number pad handles movement. Ctrl plus a direction requests road walking. F1 uses available combat momentum. F2 and F12 are initially free. The default layout is Gaesati.

| Key | `fkeys gaesati` | `fkeys scion` |
| --- | --- | --- |
| F3 | Carnage | Soul Rend |
| F4 | Screech | Fleshcraft |
| F5 | Gorehowl | Mantle of Darkness |
| F6 | Terror | Presence of the Dark Master |
| F7 | Shelter | Blood Frenzy |
| F8 | Stampede | Cursed Blood |
| F9 | Bellow | Blood Sacrifice |
| F10 | — | Putrefy |
| F11 | — | Bat Form |

Type `loops` or click **Open looper** in `iui help`. [Follow the illustrated looper walkthrough](../README.md#loop-shortcuts) to save, edit, start, stop and delete a shortcut. **Start** sends the command immediately and repeats only that command. Use `loopstop` before switching.

Use `iui help skills` for skill aliases. The skill loop can reuse the last skill when an attack begins. To disable this behaviour, open Mudlet's trigger editor and disable **skill-loop auto-start on new attack**. Mastery comparisons stay local. `masteryreset` clears the saved baselines.

### Editing function keys

Click **Open key editor** in `iui help` or type `fkeys`. Select a layout, then a key. You can also go directly to a key with `fkeys F2` through `fkeys F12`. Clicking a label on the bar opens that key's editor. Clicking F1 opens the layout list.

| Control | How to use it |
| --- | --- |
| **Gaesati**, **Scion**, **Custom** | Switch immediately. The equivalent commands are `fkeys gaesati`, `fkeys scion` and `fkeys custom`. Edits stay with their layout. |
| **Label** | Edit the text after `fkeys label` and press Enter. A label change alone keeps the original action, including Scion targeting. |
| **Replace action** | Replace a built-in action with your own command or alias. Keep the `fkeys action 1` prefix. |
| **Add command** | Append one step. Enter the command after the step number and press Enter. Use a separate step for each command. |
| **Edit 1**, **Remove 1** | Change or remove the numbered step in the draft. |
| **Save**, **Cancel** | Save updates the bar and binding together. Cancel discards the draft. Use the newest menu after each change. |
| **Clear key**, **Restore default** | Review the change and confirm it. Restore is available for built-in keys you changed or cleared. |

For example, set the label to `Status`, then add `iui xp` and `iui effects` as separate steps. After saving, one keypress displays both local reports. Steps run immediately in order. Avoid putting multiple commands on one input line because Mudlet can send text after a command separator before you save.

## Local data and recovery

The installer contains the public terrain grid. Your visits, destinations and saved runs live in your own Mudlet profile. Important files include the following.

| Files | Purpose |
| --- | --- |
| `Icesus.map.dat`, `Icesus.idmap.lua` | Core map and room identities |
| `IcesusUI-map.sqlite3` and any companion files | Room changes, exits, symbols and visits |
| `IcesusRuns.lua`, `IcesusRuns.lua.bak` | Saved runs and the previous saved version |
| `icesus-loops.txt`, `icesus-loops.txt.bak` | Your single-command loop shortcuts and the previous saved version |
| `IcesusGoto.*.lua`, `IcesusUI-entrances.tsv` | Mapper preferences, nicknames, custom exits, dangers and entrances |
| `mastery_changes_history.lua` | Mastery history |
| `icesus-fkeys.txt`, `icesus-fkeys.txt.bak` | Active layout, custom labels and commands, and the previous saved version |
| `IcesusUI-updates.txt` | Daily check preference, last successful check time and latest known version |
| `IcesusUI-updates/backup-VERSION/IcesusUI.mpackage` | Recovery installer for the version you were running before an update |

See [Updates](../README.md#updates) for the clickable notice and commands. If automatic recovery fails, use the path Mudlet prints to find the previous installer. In Package Manager, remove any incomplete **IcesusUI** entry, install that recovery file and reopen the profile. Leave the official **Icesus** package installed.

For a consistent backup, close the profile and copy the whole profile folder. Restore the map and database from the same backup. The core alone does not read the extra SQLite records. To hide the layout temporarily, use `iui off` instead of uninstalling. For a full rollback, return to the profile backup from before installation. Keep newer backups too if you have explored since then.

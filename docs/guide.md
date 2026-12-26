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

1. At a mapped room, open `iui help` and click **Open run planner**. Click **+ New run**, type a name and press Enter.
2. Click **Mark here** to save the room's map name. To use a different name, choose **Mark with label** instead. Walk to the next room and repeat.
3. **Edit** beside a stop lets you rename, reorder or remove it. Reordering preserves the destination. Removing a stop resets the run to stop 1.
4. **Set next**, **Skip** and **Reset** change the selected stop without moving. **Travel next** walks to one stop and pauses. If you are already there, the planner advances without walking. After the last stop, the first becomes next again.
5. **Stop** cancels the trip and keeps the destination selected. **Delete run** shows the run name and stop count. Choose **Cancel** or **Confirm delete**.

Use the newest menu after editing or travelling. Old links can expire when the run changes. See `iui help runs` for the keyboard commands.

## Map and navigation

Outdoors, `@` marks your location. Grey tiles show the shape of unvisited terrain. Visiting reveals its colours. The terrain grid alone cannot tell you whether a passage is open. The mapper uses actual exits when available. `iui auto` switches back to the room map indoors.

- `rn NAME` saves a nickname for the current room. Use `rn list` to browse nicknames.
- `gt plan #1` previews the first result of the latest destination search. `gt ow #1` starts outdoor travel. Use `gt stop` to stop it. Keep this travel separate from `irun next`.
- `iui data` shows atlas data. `iui performance db` shows outstanding map writes and failures. If writes remain pending, keep the profile open and check for storage errors.
- `iui performance memory` reports Lua memory across the profile. Mudlet's native map uses additional memory.

## Skills and key bindings

The number pad handles movement. Ctrl plus a direction requests road walking. F1 uses available combat momentum. F2 is unassigned by IcesusUI. Use `fkeys` to check the selection. The default is Gaesati.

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

Use `iui help skills` for skill aliases. The skill loop can reuse the last skill when an attack begins. To disable this behaviour, open Mudlet's trigger editor and disable **skill-loop auto-start on new attack**. Mastery comparisons stay local. `masteryreset` clears the saved baselines.

## Local data and recovery

The installer contains the public terrain grid. Your visits, destinations and saved runs live in your own Mudlet profile. Important files include the following.

| Files | Purpose |
| --- | --- |
| `Icesus.map.dat`, `Icesus.idmap.lua` | Core map and room identities |
| `IcesusUI-map.sqlite3` and any companion files | Room changes, exits, symbols and visits |
| `IcesusRuns.lua`, `IcesusRuns.lua.bak` | Saved runs and the previous saved version |
| `IcesusGoto.*.lua`, `IcesusUI-entrances.tsv` | Mapper preferences, nicknames, custom exits, dangers and entrances |
| `mastery_changes_history.lua`, `icesus-fkeys.txt` | Mastery history and function key selection |

For a consistent backup, close the profile and copy the whole profile folder. Restore the map and database from the same backup. The core alone does not read the extra SQLite records. To hide the layout temporarily, use `iui off` instead of uninstalling. For a full rollback, return to the profile backup from before installation. Keep newer backups too if you have explored since then.

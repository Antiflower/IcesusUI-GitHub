# IcesusUI

**[Download IcesusUI.mpackage](IcesusUI.mpackage?raw=true)** · [Player guide](docs/guide.md) · [Build and test](#build-and-test)

IcesusUI puts your map, party formation, combat status and session experience beside the main [Icesus](https://icesus.org/) console. It runs on top of the official Icesus package for Mudlet. Type `iui help` to browse the controls.

## Install

1. **Back up your Mudlet profile**, including its map files. If you are trying this for the first time, a separate Icesus profile works well.
2. Install the [official Icesus package](https://github.com/Icesus-mud/mudlet-package/releases/latest) first. Keep it installed. IcesusUI uses its map and game status updates.
3. If you used older standalone add-ons, [check for duplicates](docs/guide.md#upgrading-from-standalone-packages) before continuing.
4. Download **IcesusUI.mpackage** above. If GitHub shows a file page, use **Download raw file**. In Mudlet, choose **Toolbox → Package Manager → Install** and select the downloaded file.
5. Reopen the profile, connect and log in. Type `iui help` and then `iui modules`. You should see one help page and 14 included components.

The installer is the single `.mpackage` file. Keep the filenames and package name as supplied so the atlas can find its terrain file.

## First steps

| To do this | Type this |
| --- | --- |
| Open clickable help or search for a command | `iui help` · `iui help find party` |
| See the run planner and all 18 command examples | `iui help runs` · `irun` |
| Switch between the ASCII atlas and native room map | `iui atlas` · `iui native` · `iui auto` |
| Inspect exits or recent movement | `iui exits` · `iui trail` |
| Look up a destination and preview a route | `gt list NAME` · `gt plan #1` |
| Review combat, effects or earned experience | `iui fight` · `iui effects` · `iui xp` |
| Change the layout | `iui compact` · `iui full` · `iui off` · `iui on` |
| Inspect mapper timing, storage and Lua memory | `iui performance` |

In help, **blue links** open pages and **yellow links** replace the command line with editable text. Press Enter when ready. **Open run planner** takes you straight to saved runs. In the planner, **Travel next** starts walking and pauses at the destination.

> **Use one travel command at a time.** Starting `irun` travel and `gt ow` together can send two moves. Finish the trip or stop it with `irun stop` or `gt stop` before switching.

## Before you play

- **Map storage** — Grey ASCII terrain shows unexplored locations. The atlas is a terrain snapshot. Recorded visits, rooms and exits are saved locally as you explore. Keep the map database and the core map files together when moving profiles.
- **Combat** — Skill shortcuts can repeat a skill and restart it on a later attack. Use `loopstop` to stop the active loop. Check the [guide](docs/guide.md#skills-and-key-bindings) for key assignments and how to disable automatic restarts.
- **Compatibility** — Developed with Mudlet 5.1.2 on Windows. The offline mapper tests covered the Icesus 1.0.23 mapper. A full login and play session with this release on a fresh profile remains to be verified. The live map uses the `lsqlite3` and `yajl` libraries provided by the tested Mudlet installation.

## Build and test

To edit the package, use Python 3.10 or later. Run these commands from the repository root.

```sh
python build.py
python build.py --check
python tests/check.py
```

The first command creates `IcesusUI.mpackage` using only Python's standard library. The second checks the archive against the source without changing it. The tests need a Lua 5.1 shared library. They look for Mudlet's Windows DLL or the system Lua 5.1 library. Alternatively, set `LUA51_LIBRARY` to its full path.

Edit the bindings in [src/package.xml](src/package.xml) and the linked Lua files in [src](src/). The `src` attributes list the files to combine in execution order. The installer contains only `config.lua`, `IcesusUI.xml` and `terrain.txt`. The GitHub check verifies the committed installer and runs offline tests without installing anything in a game profile.

See [release notes](CHANGELOG.md) and [credits](NOTICE.md).

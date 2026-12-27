# Release notes

## 0.22.0

- IcesusUI checks GitHub daily. When a newer public version is available, click **What's new** to read these notes or **iui update** to download and install it. Checking alone never installs anything.
- Open `iui help updates` for clickable controls. Use `iui update check` to check now, `iui changelog` to read the notes and `iui update off` or `iui update on` to control daily checks.
- The updater saves a recovery copy before replacement and tries to restore it if installation fails. It waits for you to finish combat, travel and skill loops before you can install.
- **Upgrading from 0.21.1 or earlier?** Follow the [one-time installation steps](README.md#updates) to get the updater.

## 0.21.1

- Fixed the session panel’s **RESET** button becoming unresponsive after Mudlet rebuilt the interface. Click **RESET**, then **CONFIRM** within five seconds to restart EXP tracking and keep recent fights. A double-click also works.
- Net EXP and earned EXP now start fresh together after a reset or reconnect. The session clock no longer carries over from a previous connection.

## 0.21.0

- The character header now uses smaller text and a 25% thinner EXP bar. With the sidebar open, chat moves up 24 pixels in both full and compact layouts, leaving more room for game text.
- Both rows of function keys keep their original height. Use `iui off` to restore the standard Icesus header.

## 0.20.0

- Type `loops` or click **Open looper** in `iui help` to save, edit and start individual combat commands. Each shortcut repeats one command. Stop the current loop before starting another.
- Use **Save last** to keep a shortcut to your last loop command. Saved shortcuts stay in your Mudlet profile across restarts.
- Keep the health check when a saved sacrifice command restarts.

## 0.19.0

- Press **Numpad /** to walk to the next stop on a saved run and pause, just like `irun next`. The regular slash key stays available for typing.

## 0.18.0

- Open the clickable F2–F12 editor from `iui help`, `iui keys`, `fkeys` or a label on the bar. F1 remains Momentum.
- Customise Gaesati and Scion separately or start with an empty Custom layout. Assign a label and one or more commands or aliases per key.
- Preview and save edits, confirm removals and restore built-in actions. Existing profile layout selections carry forward.

## 0.17.0

First combined public build of IcesusUI.

- One Mudlet installer for 14 components, with clickable topics, searchable help and a direct run planner link.
- A saved run editor with stop ordering, labels, one-stop travel and confirmation before deletion.
- An ASCII Outworld atlas with grey unexplored terrain, indoor room mapping and persistent room and exit changes.
- Party formation, combat history, cooldowns, filtered chat, local mastery comparisons and two function key layouts.
- Mapper timing, storage, route and memory diagnostics under `iui performance`.

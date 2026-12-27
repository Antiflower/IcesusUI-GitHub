"""Compile the shipped scripts and run offline tests with the Lua 5.1 library."""
import ctypes as C
from ctypes.util import find_library
import os
import re
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as ET
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]


def library():
    path = os.environ.get("LUA51_LIBRARY") or find_library("lua5.1")
    if not path and sys.platform == "win32":
        candidates = (Path(os.environ["LOCALAPPDATA"]) / "Mudlet_64_").glob("app-*/lua51.dll")
        path = max(candidates, key=lambda p: p.stat().st_mtime, default=None)
    if not path:
        raise SystemExit("Set LUA51_LIBRARY to the Lua 5.1 shared library.")
    lua = C.CDLL(str(path))
    for name, result, args in [
        ("luaL_newstate", C.c_void_p, []),
        ("luaL_openlibs", None, [C.c_void_p]),
        ("luaL_loadstring", C.c_int, [C.c_void_p, C.c_char_p]),
        ("lua_pcall", C.c_int, [C.c_void_p, C.c_int, C.c_int, C.c_int]),
        ("lua_tolstring", C.c_char_p, [C.c_void_p, C.c_int, C.c_void_p]),
        ("lua_settop", None, [C.c_void_p, C.c_int]),
        ("lua_close", None, [C.c_void_p]),
    ]:
        fn = getattr(lua, name)
        fn.restype, fn.argtypes = result, args
    return lua


def main():
    with ZipFile(ROOT / "IcesusUI.mpackage") as package:
        doc = ET.fromstring(package.read("IcesusUI.xml"))
    aliases = [n.findtext("regex") for n in doc.iter("Alias")]
    assert all(aliases) and len(aliases) == len(set(aliases))
    assert len({n.findtext("name") for group in doc for n in group}) == 14
    assert len(doc.findall(".//Alias[name='Icesus run commands']")) == 1
    assert len(doc.findall(".//Alias[name='IcesusUI.Alias']")) == 1
    shortcut, = doc.findall(".//Alias[name='Icesus loop shortcuts']")
    updater, = doc.findall(".//Script[name='IcesusUI updater']")
    assert updater.get("isActive") == "yes"
    iui = doc.findtext(".//Alias[name='IcesusUI.Alias']/regex")
    for command in ("update", "update check", "update on", "update off", "changelog", "help updates"):
        assert [a for a in aliases if re.fullmatch(a, "iui " + command)] == [iui]
    assert shortcut.get("isActive") == "yes" and not shortcut.findtext("command")
    for example in ("loops", "loops rush", "loops add rush use shield rush"):
        assert [pattern for pattern in aliases if re.fullmatch(pattern, example)] == [shortcut.findtext("regex")]
    for example in ("loop", "loop orc", "loopstop", "bjstop"):
        assert not re.fullmatch(shortcut.findtext("regex"), example)
    slash, = [key for key in doc.iter("Key") if key.findtext("keyCode") == "47"]
    assert slash.get("isActive") == "yes" and slash.findtext("keyModifier") == "536870912"
    assert not slash.findtext("command")
    lua = library()
    state = lua.luaL_newstate()

    def run(label, script, execute=True):
        status = lua.luaL_loadstring(state, script.encode("utf-8"))
        if not status and execute:
            status = lua.lua_pcall(state, 0, 0, 0)
        if status:
            raise AssertionError(label + ": " + lua.lua_tolstring(state, -1, None).decode())
        lua.lua_settop(state, 0)

    try:
        lua.luaL_openlibs(state)
        scripts = [n for n in doc.iter() if (n.findtext("script") or "").strip()]
        for node in scripts:
            run(node.findtext("name"), node.findtext("script"), False)
        print(f"Compiled {len(scripts)} Lua scripts in the installer.")
        run("Numpad /", "function keypadNext()\n" + slash.findtext("script") + "\nend")
        for name, kind, fn in [("IcesusUI.Alias", "Alias", "showHelp"),
                               ("Icesus loop shortcuts", "Alias", "runShortcut"),
                               ("Icesus loop shortcuts", "Script", "startLooper"),
                               ("skill-loop functions", "Script", "startSkills"),
                               ("skill-loop maneuver slot free", "Trigger", "maneuver"),
                               ("skill-loop auto-start on new attack", "Trigger", "autoStart"),
                               ("skill-loop fleeing", "Trigger", "flee"),
                               ("loopstop", "Alias", "stopLoop"),
                               ("Icesus run manager", "Script", "startRuns"),
                               ("Mastery Changes", "Script", "startMastery"),
                               ("Scion function-key HUD bar", "Script", "startBar"),
                               ("Icesus function key loadouts", "Script", "startKeys")]:
            code = doc.findtext(f".//{kind}[name='{name}']/script")
            run(name, f"function {fn}()\n{code}\nend")
        with TemporaryDirectory() as temp:
            run("temp path", f"keyHome=[[{Path(temp).as_posix()}]]")
            run("updater", "function startUpdater()\n" + updater.findtext("script") + "\nend")
            run("updates", (ROOT / "tests/update.lua").read_text(encoding="utf-8"))
            run("smoke", (ROOT / "tests/smoke.lua").read_text(encoding="utf-8"))
    finally:
        lua.lua_close(state)
    print("Passed updater, help, planner, mastery, function key and single-command looper tests.")


if __name__ == "__main__":
    main()

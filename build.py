"""Build or verify the installable IcesusUI package with Python 3.10+."""
import argparse
import hashlib
import re
from io import BytesIO
from pathlib import Path
import xml.etree.ElementTree as ET
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "src"
PACKAGE = ROOT / "IcesusUI.mpackage"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def contents():
    # Only the three named files below go into the installer.
    config = (ROOT / "config.lua").read_text(encoding="utf-8")
    require('mpackage = "IcesusUI"' in config, "Unexpected package name")
    match = re.search(r'^version = "(\d+\.\d+\.\d+)"$', config, re.M)
    require(match, "Expected a numeric major.minor.patch version in config.lua")
    version = match.group(1)
    terrain = (ROOT / "assets/terrain.txt").read_bytes()
    rows = terrain.splitlines()
    require(len(rows) == 1200 and all(len(row) == 1600 for row in rows),
            "Expected 1200 atlas rows, each 1600 characters wide")
    require(set(terrain) <= set(b"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ .-^~/#|\\=+?*_\n"),
            "Unsupported atlas symbol or line ending")

    doc = ET.parse(SRC / "package.xml").getroot()
    files = {p.relative_to(SRC).as_posix(): p for p in SRC.rglob("*.lua")}
    for node in doc.iter("script"):
        if "src" not in node.attrib:
            continue
        chunks = []
        for name in node.attrib.pop("src").split():
            require(name in files, f"Missing or repeated source: {name}")
            path = files.pop(name)
            require(path.resolve().is_relative_to(SRC), f"Source outside src: {name}")
            source = path.read_text(encoding="utf-8")
            if name == "update.lua":
                require(source.count("@IUI_VERSION@") == 1, "Missing updater version marker")
                source = source.replace("@IUI_VERSION@", version)
            chunks.append(source)
        node.text = "\n".join(chunks)
    require(not files, f"Unreferenced Lua files: {list(files)}")
    xml = b'<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE MudletPackage>\n'
    xml += ET.tostring(doc, encoding="utf-8") + b"\n"
    return {"config.lua": config.encode("utf-8"), "IcesusUI.xml": xml, "terrain.txt": terrain}


def verify(path, expected):
    with ZipFile(path) as archive:
        require(archive.namelist() == list(expected), "Unexpected installer entries")
        for name, data in expected.items():
            require(archive.read(name) == data, f"Rebuild required: {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify the installer without changing it")
    args = parser.parse_args()
    expected = contents()
    if not args.check:
        buffer = BytesIO()
        with ZipFile(buffer, "w") as archive:
            for name, data in expected.items():
                info = ZipInfo(name)
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)
        verify(buffer, expected)
        stage = PACKAGE.with_suffix(".mpackage.tmp")
        stage.write_bytes(buffer.getvalue())
        stage.replace(PACKAGE)
    verify(PACKAGE, expected)
    print("Verified", PACKAGE.name, "SHA256", hashlib.sha256(PACKAGE.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()

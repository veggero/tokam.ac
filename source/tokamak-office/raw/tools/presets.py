#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Makes views/Objects/ObjectPresets.qml and resources/textures/: the gradients, textures, patterns,
# dashes and line ends LibreOffice comes with, by the names it takes them by. From its palettes:
#   tools/presets.py [FOLDER OF LIBREOFFICE'S share/palette]
import io, json, pathlib, re, sys, xml.etree.ElementTree as tree, zipfile
from fontTools.pens.boundsPen import BoundsPen
from fontTools.svgLib.path import parse_path
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
PALETTES = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "/usr/lib/libreoffice/share/palette")
TEXTURES = ROOT / "resources/textures"
SIDE = 56

plain = lambda name: re.sub(r"^\{.*\}", "", name)
def entries(text): return [({plain(k): v for k, v in e.attrib.items()}, e) for e in tree.fromstring(text)]
def named(values): return values.get("display-name") or values["name"]
percent = lambda v: float(v.rstrip("%"))

gradients = []
for values, element in entries((PALETTES / "standard.sog").read_bytes()):
    stops = [{plain(k): v for k, v in stop.attrib.items()} for stop in element]
    stops = [[round(float(s["offset"]), 3), s.get("color-value") or s.get("stop-color") or s["color"]] for s in stops] or [[0, values["start-color"]], [1, values["end-color"]]]
    stops = [[at, "#" + color[1:].ljust(6, "0")] for at, color in stops]
    angle = values.get("angle", "0")
    gradients.append({"name": named(values), "style": values["style"], "angle": float(angle[:-3]) if angle.endswith("deg") else float(angle) / 10,
                      "border": percent(values.get("border", "0%")) / 100, "x": percent(values.get("cx", "50%")) / 100, "y": percent(values.get("cy", "50%")) / 100, "stops": stops})

TEXTURES.mkdir(parents=True, exist_ok=True)
for old in TEXTURES.iterdir(): old.unlink()
def pictures(file):
    found = []
    with zipfile.ZipFile(PALETTES / file) as archive:
        for values, _ in entries(archive.read("Content.xml")):
            picture = Image.open(io.BytesIO(archive.read(values["href"]))).convert("RGB")
            small = max(picture.size) <= 64
            if small:
                # A pattern repeats.
                tile = Image.new("RGB", (SIDE, SIDE))
                for x in range(0, SIDE, picture.width):
                    for y in range(0, SIDE, picture.height): tile.paste(picture, (x, y))
                picture = tile
            else:
                side = min(picture.size)
                picture = picture.crop((0, 0, side, side)).resize((SIDE, SIDE), Image.LANCZOS)
            name = pathlib.Path(values["href"]).stem + (".png" if small else ".jpg")
            picture.save(TEXTURES / name, **({"optimize": True} if small else {"quality": 80}))
            found.append({"name": named(values), "picture": name})
    return found
textures, patterns = pictures("standard.sob"), pictures("standard.sop")

# In widths of the line: a dash, how many dots, a gap. The ones with lengths of their own look like these at any width but one.
dashes = [{"name": v["name"], "round": v["style"] == "round", "dash": percent(v["dots1-length"]) / 100, "dots": int(v.get("dots2", 0)), "gap": percent(v["distance"]) / 100}
          for v, _ in entries((PALETTES / "standard.sod").read_bytes()) if v.get("dots1-length", "").endswith("%") and "var" not in v["name"] and v["name"] != "Sparse Dash"]
def bounds(path):
    pen = BoundsPen(None)
    parse_path(path, pen)
    return [round(v, 1) for v in (pen.bounds[0], pen.bounds[1], pen.bounds[2] - pen.bounds[0], pen.bounds[3] - pen.bounds[1])]
# The boxes the palette gives are not always around what is drawn.
ends = [{"name": v["name"], "box": bounds(v["d"]), "path": re.sub(r"\s+", " ", v["d"])}
        for v, _ in entries((PALETTES / "standard.soe").read_bytes())]

text = lambda v: json.dumps(v, ensure_ascii=False)
def rows(list, context, **contexts):
    lines = []
    for one in list:
        values = [f"{k}: {text(v)}" for k, v in one.items()]
        values.insert(1, f'text: i18nc("{context}", {text(one["name"])})')
        lines.append("        { " + ", ".join(values) + " }")
    return ",\n".join(lines)
(ROOT / "views/Objects/ObjectPresets.qml").write_text(f"""// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQml

// The gradients, textures, dashes and line ends LibreOffice comes with, by the names it takes them by. Made by tools/presets.py.
QtObject {{
    function picture(name) {{ return Qt.resolvedUrl("../../resources/textures/" + name) }}
    readonly property var gradients: [
{rows(gradients, "@item a gradient")}
    ]
    readonly property var textures: [
{rows(textures, "@item a texture to fill with")}
    ]
    readonly property var patterns: [
{rows(patterns, "@item a pattern to fill with")}
    ]
    // Lengths in widths of the line.
    readonly property var dashes: [
{rows(dashes, "@item a kind of dashed line")}
    ]
    // Pointing up, in a box of their own.
    readonly property var ends: [
{rows(ends, "@item what a line ends with")}
    ]
}}
""")
print(len(gradients), "gradients", len(textures), "textures", len(patterns), "patterns", len(dashes), "dashes", len(ends), "ends")

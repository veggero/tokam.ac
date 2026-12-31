#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Makes resources/shapes/*.svg and views/Objects/ShapeIndex.qml: an icon and an outline of every
# shape LibreOffice can draw, from LibreOffice's own geometry. Run it again when it has new ones:
#   tools/shapes.py            (it starts a LibreOffice of its own, with python3-uno)
import json, math, os, pathlib, re, shutil, subprocess, sys, tempfile, time
import uno
from com.sun.star.awt import Point, Size
from com.sun.star.beans import PropertyValue

ROOT = pathlib.Path(__file__).resolve().parent.parent
ICONS = ROOT / "resources/shapes"
PORT = 2720

# The order they are shown in.
ORDER = "basic lines arrows symbols stars flowchart callouts connectors solids".split()
# By LibreOffice's own menus.
CUSTOM = {
    "basic": ("BasicShapes", "rectangle round-rectangle quadrat round-quadrat ellipse circle circle-pie isosceles-triangle right-triangle trapezoid diamond parallelogram "
              "pentagon hexagon octagon cross ring block-arc sinusoid can cube paper frame"),
    "symbols": ("SymbolShapes", "smiley sun moon lightning heart flower cloud forbidden puzzle bracket-pair left-bracket right-bracket brace-pair left-brace right-brace "
                "quad-bevel octagon-bevel diamond-bevel"),
    "arrows": ("ArrowShapes", "left-arrow right-arrow up-arrow down-arrow left-right-arrow up-down-arrow up-right-arrow up-right-down-arrow quad-arrow corner-right-arrow "
               "split-arrow striped-right-arrow notched-right-arrow pentagon-right chevron right-arrow-callout left-arrow-callout up-arrow-callout down-arrow-callout "
               "left-right-arrow-callout up-down-arrow-callout up-right-arrow-callout quad-arrow-callout circular-arrow split-round-arrow s-sharped-arrow"),
    "flowchart": ("FlowChartShapes", "process alternate-process decision data predefined-process internal-storage document multidocument terminator preparation manual-input "
                  "manual-operation connector off-page-connector card punched-tape summing-junction or collate sort extract merge stored-data delay sequential-access "
                  "magnetic-disk direct-access-storage display"),
    "callouts": ("CalloutShapes", "rectangular-callout round-rectangular-callout round-callout cloud-callout line-callout-1 line-callout-2 line-callout-3"),
    "stars": ("StarShapes", "bang star4 star5 star6 concave-star6 star8 star12 star24 vertical-scroll horizontal-scroll signet doorplate"),
}
WIDE = set("rectangle round-rectangle ellipse trapezoid parallelogram sinusoid cloud left-arrow right-arrow left-right-arrow striped-right-arrow notched-right-arrow pentagon-right "
           "process alternate-process decision data predefined-process document multidocument terminator preparation manual-input manual-operation card punched-tape stored-data delay "
           "direct-access-storage display rectangular-callout round-rectangular-callout round-callout cloud-callout line-callout-1 line-callout-2 line-callout-3 horizontal-scroll doorplate".split())
TALL = set("left-bracket right-bracket left-brace right-brace up-arrow down-arrow up-down-arrow moon collate sort".split())
SLIM = set("left-bracket right-bracket left-brace right-brace".split())
FLAT = set("terminator alternate-process".split())
# Handles moved for the icon alone, where a fold or a pointer would be too small or too large to read.
ADJUSTED = {"paper": [15000], "rectangular-callout": [6000, 30000], "round-rectangular-callout": [6000, 30000], "round-callout": [5000, 28000], "cloud-callout": [3500, 27000],
            "line-callout-1": [-9000, 26000, -1000, 3000], "line-callout-2": [-9500, 26000, -5000, 3000, -1000, 3000]}

# Too fine for 22 pixels as it is.
DRAWN = {"multidocument": "M3.5 8.5H14.5V15.5C12 14.7 10.5 15 9 16C7.5 17.2 5 17.5 3.5 16.5ZM5.5 8.5V6.5H16.5V13.5L14.5 13.3M7.5 6.5V4.5H18.5V11.5L16.5 11.3",
         "line-callout-3": "M8.5 7.5H18.5V14.5H8.5ZM8.5 9.5H5.5V13.5L3.5 16.5"}

# ---- outlines: [[(x, y, control)…]…], what LibreOffice draws with a line

def outlines(shape, found=None):
    found = [] if found is None else found
    if shape.supportsService("com.sun.star.drawing.GroupShape"):
        for i in range(shape.Count): outlines(shape[i], found)
        return found
    if shape.LineStyle.value == "NONE": return found
    at, size = shape.Position, shape.Size
    x, y, w, h = at.X, at.Y, size.Width, size.Height
    if shape.ShapeType.endswith("RectangleShape"):
        found.append([(x, y, 0), (x + w, y, 0), (x + w, y + h, 0), (x, y + h, 0), (x, y, 0)])
    elif shape.ShapeType.endswith("EllipseShape"):
        k = 0.5522847
        cx, cy, a, b = x + w / 2, y + h / 2, w / 2, h / 2
        found.append([(cx, y, 0), (cx + a * k, y, 1), (x + w, cy - b * k, 1), (x + w, cy, 0), (x + w, cy + b * k, 1), (cx + a * k, y + h, 1), (cx, y + h, 0),
                      (cx - a * k, y + h, 1), (x, cy + b * k, 1), (x, cy, 0), (x, cy - b * k, 1), (cx - a * k, y, 1), (cx, y, 0)])
    else:
        shapes = shape.PolyPolygonBezier
        closed = "Closed" in shape.ShapeType or shape.ShapeType.endswith("PolyPolygonShape")
        for points, flags in zip(shapes.Coordinates, shapes.Flags):
            line = [(p.X, p.Y, 1 if f.value == "CONTROL" else 0) for p, f in zip(points, flags)]
            if closed and line and line[0][:2] != line[-1][:2]: line.append(line[0])
            if len(line) > 1 and line not in found: found.append(line)
    return found

def adjust(shape, values):
    geometry = list(shape.CustomShapeGeometry)
    for item in geometry:
        if item.Name != "AdjustmentValues": continue
        held = list(item.Value)
        for a, value in zip(held, values): a.Value = value
        item.Value = uno.Any("[]com.sun.star.drawing.EnhancedCustomShapeAdjustmentValue", tuple(held))
    uno.invoke(shape, "setPropertyValue", ("CustomShapeGeometry", uno.Any("[]com.sun.star.beans.PropertyValue", tuple(geometry))))

def path(lines, number):
    out = []
    for line in lines:
        out.append("M" + number(line[0][0]) + " " + number(line[0][1]))
        i = 1
        while i < len(line):
            if line[i][2] and i + 2 < len(line):
                out.append("C" + " ".join(number(v) for p in line[i:i + 3] for v in p[:2]))
                i += 3
            else:
                out.append("L" + number(line[i][0]) + " " + number(line[i][1]))
                i += 1
        if line[0][:2] == line[-1][:2]:
            out[-1] = "Z" if out[-1][0] == "L" else out[-1] + "Z"
    return "".join(out)

# ---- the icon: 22 pixels, a line of one pixel, its upright and level edges on whole pixels

BOX = 15

def edges(lines, axis):
    "Where the edges across `axis` are, with how much of an edge each is."
    held = {}
    for line in lines:
        for a, b in zip(line, line[1:]):
            if not a[2] and not b[2] and abs(a[axis] - b[axis]) < 0.05 and abs(a[1 - axis] - b[1 - axis]) > 1.5: held[round(a[axis], 2)] = True
    return sorted(held)

def hinted(lines):
    for axis in (0, 1):
        values = [p[axis] for line in lines for p in line]
        low, high = min(values), max(values)
        # An edge in the middle needs an odd number of pixels either side.
        size = high - low
        steps = round(size)
        middle = (low + high) / 2
        at = edges(lines, axis)
        if any(abs(e - middle) < 0.2 for e in at) and steps % 2: steps -= 1
        start = math.floor(11 - steps / 2) + 0.5
        marks = [(low, start), (high, start + steps)]
        scaled = lambda v: start + (v - low) * steps / size if size else start
        for e in at:
            if e - low < 0.3 or high - e < 0.3: continue
            to = math.floor(scaled(e)) + 0.5
            if to - start < 2: to = start + 2
            if start + steps - to < 2: to = start + steps - 2
            # What mirrors stays mirrored.
            twin = next((m for m in marks if abs(m[0] - (low + high - e)) < 0.2 and abs(m[0] - e) > 0.4), None)
            if twin: to = 2 * start + steps - twin[1]
            if all(abs(to - m[1]) > 0.9 for m in marks): marks.append((e, to))
        marks.sort()
        def moved(v):
            for (a, to_a), (b, to_b) in zip(marks, marks[1:]):
                if v <= b or (b, to_b) == marks[-1]: return to_a + (v - a) * (to_b - to_a) / (b - a) if b > a else to_a
            return v
        lines = [[tuple(moved(v) if i == axis else v for i, v in enumerate(p)) for p in line] for line in lines]
    return lines

def fitted(lines):
    xs, ys = [p[0] for line in lines for p in line], [p[1] for line in lines for p in line]
    scale = BOX / max(max(xs) - min(xs), max(ys) - min(ys))
    return hinted([[(p[0] * scale, p[1] * scale, p[2]) for p in line] for line in lines])

def short(value): return re.sub(r"\.?0+$", "", f"{value:.2f}") if "." in f"{value:.2f}" else f"{value:.2f}"

def icon(name, drawn):
    ICONS.mkdir(parents=True, exist_ok=True)
    (ICONS / f"{name}.svg").write_text(f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 22 22" width="22" height="22">
  <style type="text/css" id="current-color-scheme">.ColorScheme-Text {{ color: #232629; }}</style>
  <path class="ColorScheme-Text" style="fill:none;stroke:currentColor;stroke-width:1;stroke-linejoin:round;stroke-linecap:round" d="{drawn}"/>
</svg>
""")

# ---- lines and connectors, which have no geometry until they are drawn

def ending(kind, x, y, angle):
    "What a line ends with, and where the line itself has to stop."
    if kind == "arrow":
        return "".join(f"M{short(x + 4.5 * math.cos(angle + s))} {short(y + 4.5 * math.sin(angle + s))}L{short(x)} {short(y)}" for s in (math.pi * 0.8, -math.pi * 0.8)), (x, y)
    r = 1.5
    cx, cy = x - r * math.cos(angle), y - r * math.sin(angle)
    if kind == "circle": return f"M{short(cx - r)} {short(cy)}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0", (cx - r * math.cos(angle), cy - r * math.sin(angle))
    if kind == "square": return f"M{short(cx - r)} {short(cy - r)}h{2 * r}v{2 * r}h{-2 * r}z", (cx - r * math.cos(angle), cy - r * math.sin(angle))
    return "", (x, y)

def ended(route, start, end):
    "`route`: points, or a cubic with a \"C\" before its last three."
    curve = route[1] == "C"
    points = [p for p in route if p != "C"]
    way = lambda a, b: math.atan2(b[1] - a[1], b[0] - a[0])
    first, a = ending(start, *points[0], way(points[1], points[0]))
    last, b = ending(end, *points[-1], way(points[-2], points[-1]))
    inner = points[1:-1]
    return f"M{short(a[0])} {short(a[1])}" + ("C" + " ".join(f"{short(p[0])} {short(p[1])}" for p in inner + [b]) if curve else "".join(f"L{short(p[0])} {short(p[1])}" for p in inner + [b])) + first + last

LINE = [(3.5, 18.5), (18.5, 3.5)]
LINES = {
    "Line": ended(LINE, "", ""), "LineArrowEnd": ended(LINE, "", "arrow"), "LineArrowStart": ended(LINE, "arrow", ""), "LineArrows": ended(LINE, "arrow", "arrow"),
    "LineArrowCircle": ended(LINE, "arrow", "circle"), "LineCircleArrow": ended(LINE, "circle", "arrow"), "LineArrowSquare": ended(LINE, "arrow", "square"), "LineSquareArrow": ended(LINE, "square", "arrow"),
    "MeasureLine": "M3.5 5.5V16.5M18.5 5.5V16.5M3.5 11.5H18.5M6.5 8.5L3.5 11.5L6.5 14.5M15.5 8.5L18.5 11.5L15.5 14.5",
    "Bezier_Unfilled": "M3.5 16.5C5 4 10 4 11.5 11C13 18 17 18 18.5 5.5",
    "BezierFill": "M4 14C2 7 8 2 13 5C16 7 14 9 16.5 11C20 14 17 19 12 18C8 17 5 18 4 14Z",
    "Polygon_Unfilled": "M3.5 17.5L7.5 5.5L12.5 14.5L18.5 4.5",
    "Polygon": "M3.5 16.5L6.5 5.5L12.5 8.5L18.5 4.5L16.5 17.5Z",
    "Freeline_Unfilled": "M3.5 15.5C4 9 8 3 9.5 6C11 9 5 15 8 16C11 17 12 8 14 9C16 10 12 16 14.5 16C16.5 16 17.5 14 18.5 12.5",
    "Freeline": "M5 9C5 5 9 3 11 5C12.5 6.5 15 3 17 5.5C19 8 16.5 9.5 17.5 12C19 16 15 19 12 17C10 15.5 8 19 5.5 17C3 15 5 12 5 9Z",
    "Arc": "M3.5 14.5C3.5 1.5 18.5 1.5 18.5 14.5",
    "CircleCut": "M14.5 3.8A7.6 7.6 0 1 1 3.8 14.5Z",
}
KINDS = {"": [(3.5, 5.5), (11.5, 5.5), (11.5, 16.5), (18.5, 16.5)], "Line": [(3.5, 5.5), (18.5, 16.5)],
         "Curve": [(3.5, 5.5), "C", (13, 5.5), (9, 16.5), (18.5, 16.5)], "Lines": [(3.5, 5.5), (7.5, 5.5), (14.5, 16.5), (18.5, 16.5)]}
ENDS = {"": ("", ""), "ArrowEnd": ("", "arrow"), "ArrowStart": ("arrow", ""), "Arrows": ("arrow", "arrow"), "CircleEnd": ("", "circle"), "CircleStart": ("circle", ""), "Circles": ("circle", "circle")}
CONNECTORS = {f"Connector{kind}{end}": ended(route, *ends) for kind, route in KINDS.items() for end, ends in ENDS.items()}
SOLIDS = {
    "Cube": "M3.5 7.5H14.5V18.5H3.5ZM3.5 7.5L7.5 3.5H18.5L14.5 7.5M18.5 3.5V14.5L14.5 18.5",
    "Sphere": "M3.5 11A7.5 7.5 0 1 0 18.5 11A7.5 7.5 0 1 0 3.5 11ZM3.5 11A7.5 2.5 0 0 0 18.5 11M11 3.5A3 7.5 0 0 0 11 18.5",
    "Cylinder": "M4.5 5.5A6.5 2 0 1 0 17.5 5.5A6.5 2 0 1 0 4.5 5.5V16.5A6.5 2 0 0 0 17.5 16.5V5.5",
    "Cone": "M3.5 15.5A7.5 2.5 0 0 0 18.5 15.5L11 3.5ZM3.5 15.5A7.5 2.5 0 0 1 18.5 15.5",
    "Cyramid": "M11.5 3.5L3.5 14.5L9.5 18.5L18.5 13.5ZM11.5 3.5L9.5 18.5",
    "Torus": "M3.5 11A7.5 5.5 0 1 0 18.5 11A7.5 5.5 0 1 0 3.5 11ZM7 10.5C8.5 13.5 13.5 13.5 15 10.5M8 11.7C9.5 9.5 12.5 9.5 14 11.7",
    "Shell3D": "M3.5 8A7.5 2.5 0 1 0 18.5 8A7.5 2.5 0 1 0 3.5 8V8.5A7.5 9 0 0 0 18.5 8.5V8M5.5 9.5A5.5 6 0 0 0 16.5 9.5",
    "HalfSphere": "M3.5 14.5A7.5 9 0 0 1 18.5 14.5A7.5 2.5 0 0 1 3.5 14.5ZM3.5 14.5A7.5 2.5 0 0 1 18.5 14.5",
}

def main():
    profile = tempfile.mkdtemp(prefix="shapes-", dir=os.environ.get("XDG_CACHE_HOME", str(pathlib.Path.home() / ".cache")))
    office = subprocess.Popen(["systemd-run", "--user", "--quiet", "--scope", "-p", "MemoryMax=3G", "soffice", "--headless", "--norestore", f"-env:UserInstallation=file://{profile}",
                               f"--accept=socket,host=localhost,port={PORT};urp;"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    local = uno.getComponentContext()
    resolver = local.ServiceManager.createInstanceWithContext("com.sun.star.bridge.UnoUrlResolver", local)
    for attempt in range(80):
        try:
            context = resolver.resolve(f"uno:socket,host=localhost,port={PORT};urp;StarOffice.ComponentContext")
            break
        except Exception:
            time.sleep(0.5)
    services = context.ServiceManager
    desktop = services.createInstanceWithContext("com.sun.star.frame.Desktop", context)
    dispatcher = services.createInstanceWithContext("com.sun.star.frame.DispatchHelper", context)
    drawing = desktop.loadComponentFromURL("private:factory/sdraw", "_blank", 0, ())
    controller = drawing.CurrentController
    shutil.rmtree(ICONS, ignore_errors=True)
    index = []

    def entry(command, name, **more): return {"command": command, "icon": name, **more}

    for drawn in (LINES, CONNECTORS, SOLIDS):
        for name, d in drawn.items(): icon(name, d)
    kinds = {"Line": "line", "MeasureLine": "measure", "Bezier_Unfilled": "curve", "BezierFill": "curve", "Polygon_Unfilled": "polygon", "Polygon": "polygon",
             "Freeline_Unfilled": "freehand", "Freeline": "freehand", "Arc": "arc", "CircleCut": "arc"}
    index.append({"id": "lines", "shapes": [entry(n, n, kind=kinds.get(n, "line"), closed=n in ("BezierFill", "Polygon", "Freeline")) for n in LINES]})
    index.append({"id": "connectors", "shapes": [entry(n, n, kind="connector") for n in CONNECTORS]})
    modifier = PropertyValue("KeyModifier", 0, uno.Any("short", 8192), 0)
    for category, (prefix, names) in CUSTOM.items():
        shapes = []
        for name in names.split():
            command = f"{prefix}.{'flowchart-' if category == 'flowchart' else ''}{name}"
            dispatcher.executeDispatch(controller.Frame, ".uno:" + command, "", 0, (modifier,))
            shape = controller.Selection[0]
            width, height = (15000, 8000) if name in FLAT else (15000, 11000) if name in WIDE else (6000 if name in SLIM else 11000, 15000) if name in TALL else (15000, 15000)
            shape.Position, shape.Size = Point(10000, 10000), Size(width, height)
            render = lambda: outlines(services.createInstanceWithArgumentsAndContext("com.sun.star.drawing.EnhancedCustomShapeEngine", (PropertyValue("CustomShape", 0, shape, 0),), context).render())
            lines = render()
            if not lines: sys.exit(f"{command} has no outline")
            if name in ADJUSTED: adjust(shape, ADJUSTED[name])
            icon(command.split(".")[1], DRAWN.get(name) or path(fitted(render()), short))
            thousandths = [[((p[0] - 10000) * 1000 / width, (p[1] - 10000) * 1000 / height, p[2]) for p in line] for line in lines]
            shapes.append(entry(command, command.split(".")[1], kind="shape", outline=path(thousandths, lambda v: str(round(v))), aspect=round(width / height, 2)))
        index.append({"id": category, "shapes": shapes})
    index.append({"id": "solids", "shapes": [entry(n, n, kind="solid") for n in SOLIDS]})
    index.sort(key=lambda category: ORDER.index(category["id"]))
    drawing.setModified(False)
    drawing.close(True)
    try: desktop.terminate()
    except Exception: pass
    office.wait()
    shutil.rmtree(profile, ignore_errors=True)

    text = lambda v: json.dumps(v, ensure_ascii=False)
    rows = ",\n".join("        { id: %s, shapes: [\n%s\n        ] }" % (text(c["id"]), ",\n".join("            { " + ", ".join(f"{k}: {text(v)}" for k, v in s.items()) + " }" for s in c["shapes"])) for c in index)
    (ROOT / "views/Objects/ShapeIndex.qml").write_text(f"""// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQml

// Every shape LibreOffice can draw, by category. Made by tools/shapes.py.
//   kind: how it is drawn     outline: its line, in thousandths of its width and height     aspect: how much wider than tall it is made
QtObject {{
    function icon(name) {{ return Qt.resolvedUrl("../../resources/shapes/" + name + ".svg") }}
    function find(command) {{
        for (const category of categories) for (const shape of category.shapes) if (shape.command === command) return shape
        return null
    }}
    readonly property var categories: [
{rows}
    ]
}}
""")
    print(sum(len(c["shapes"]) for c in index), "shapes")

main()

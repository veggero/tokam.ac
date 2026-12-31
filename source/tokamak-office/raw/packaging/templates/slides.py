# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
"""The templates of presentations: a few masters each, and a slide of every kind made from them."""

import io
import random
from collections import namedtuple
from xml.sax.saxutils import escape

from PIL import Image, ImageDraw, ImageFilter

from odf import SANS, SERIF, cm, document, paragraph_properties, picture, tag, text_properties

WIDE, HIGH = 28, 15.75

# Where a placeholder is and how its words look.
Box = namedtuple("Box", "x y w h size color bold font align sits", defaults=(False, SANS, "start", "top"))
# A kind of slide: its ground, the shapes on it, its title, its body, and whether it has a number.
Master = namedtuple("Master", "ground shapes title body number", defaults=(None,))


def box(b, **more):
    return {"svg:x": cm(b.x), "svg:y": cm(b.y), "svg:width": cm(b.w), "svg:height": cm(b.h)} | more


def shape(kind, x, y, w, h, color):
    """A plain shape: rect, circle, or an SVG path in hundredths of its size."""
    place = {"svg:x": cm(x), "svg:y": cm(y), "svg:width": cm(w), "svg:height": cm(h), "draw:style-name": f"fill{color[1:]}", "draw:layer": "backgroundobjects"}
    if kind in ("rect", "circle"):
        return tag(f"draw:{'ellipse' if kind == 'circle' else 'rect'}", place)
    return tag("draw:path", place | {"svg:viewBox": "0 0 1000 1000", "svg:d": kind})


# A quarter of a disc, with its corner at the top left, top right, bottom right or bottom left.
QUARTERS = {
    "tl": "M0 0 L1000 0 C1000 552 552 1000 0 1000 Z", "tr": "M1000 0 L1000 1000 C448 1000 0 552 0 0 Z",
    "br": "M1000 1000 L0 1000 C0 448 448 0 1000 0 Z", "bl": "M0 1000 L0 0 C552 0 1000 448 1000 1000 Z",
}


def presentation_style(name, parent=None, b=None, graphic=None, marks="", **look):
    frame = {"draw:stroke": "none", "draw:fill": "none", "draw:auto-grow-height": "false", "fo:padding": "0cm",
             "draw:textarea-vertical-align": b and {"top": "top", "middle": "middle", "bottom": "bottom"}[b.sits]} | (graphic or {})
    words = {} if b is None else {"size": b.size, "color": b.color, "bold": b.bold, "font": b.font, "align": b.align}
    look = words | look
    return tag("style:style", {"style:name": name, "style:family": "presentation", "style:parent-style-name": parent},
               tag("style:graphic-properties", frame, marks) + paragraph_properties(**look) + text_properties(**look))


def signs(name, accent):
    """The marks before points."""
    def level(n):
        return tag("text:list-level-style-bullet", {"text:level": n, "text:bullet-char": "•" if n % 2 else "–"},
                   tag("style:list-level-properties", {"text:space-before": cm(0.8 * (n - 1)), "text:min-label-width": cm(0.8)})
                   + tag("style:text-properties", {"style:font-name": SANS, "fo:color": accent, "fo:font-size": "100%"}))
    return tag("text:list-style", {"style:name": name}, "".join(level(n) for n in range(1, 10)))


def master_styles(name, m, accent):
    title, body = m.title, m.body
    shrink = {"draw:fit-to-size": "shrink-to-fit"}
    out = presentation_style(f"{name}-title", b=title, line=100 if title.size > 30 else 105, graphic=shrink)
    out += presentation_style(f"{name}-subtitle", b=body, line=120, graphic=shrink)
    out += presentation_style(f"{name}-outline1", b=body, line=115, before=0, after=round(body.size * 0.022, 2), marks=signs(f"{name}-outline1", accent), graphic=shrink)
    for level in range(2, 10):
        out += presentation_style(f"{name}-outline{level}", f"{name}-outline{level - 1}", size=round(max(body.size * 0.85, 12)) if level == 2 else None, after=0.25 if level == 2 else None)
    return out + presentation_style(f"{name}-notes", size=14, font=SANS, graphic={"draw:fill": "none"}) \
        + presentation_style(f"{name}-backgroundobjects", size=11, font=SANS) \
        + tag("style:style", {"style:name": f"{name}-background", "style:family": "presentation"}, tag("style:graphic-properties", {"draw:stroke": "none", "draw:fill": "solid", "draw:fill-color": m.ground}))


def master_page(name, m):
    held = lambda kind, b, inside="": tag("draw:frame", box(b, **{"presentation:class": kind, "presentation:style-name": f"{name}-{'outline1' if kind == 'outline' else kind}",
                                                                  "draw:layer": "backgroundobjects", "presentation:placeholder": "true"}), tag("draw:text-box", {}, inside))
    shapes = "".join(m.shapes) + held("title", m.title) + held("outline", m.body)
    if m.number:
        x, y, color = m.number
        place = {"svg:x": cm(x), "svg:y": cm(y), "svg:width": "3cm", "svg:height": "0.7cm", "draw:layer": "backgroundobjects"}
        shapes += tag("draw:frame", place | {"presentation:class": "page-number", "presentation:style-name": f"number{color[1:]}"},
                      tag("draw:text-box", {}, tag("text:p", {}, tag("text:page-number", {}, "&lt;number&gt;"))))
        shapes += tag("draw:frame", place | {"svg:x": cm(m.title.x), "svg:width": "14cm", "presentation:class": "footer", "presentation:style-name": f"footer{color[1:]}"},
                      tag("draw:text-box", {}, tag("text:p", {}, tag("presentation:footer"))))
    return tag("style:master-page", {"style:name": name, "style:page-layout-name": "PM1", "draw:style-name": f"ground-{name}"}, shapes)


LAYOUTS = {"title": ("AL0T0", ("title", "subtitle")), "content": ("AL1T1", ("title", "outline")), "two": ("AL2T3", ("title", "outline", "outline")), "only": ("AL3T19", ("title",)), "none": ("AL4T20", ())}


def layouts():
    return "".join(tag("style:presentation-page-layout", {"style:name": name}, "".join(
        tag("presentation:placeholder", {"presentation:object": kind, "svg:x": "2cm", "svg:y": "2cm", "svg:width": "10cm", "svg:height": "5cm"}) for kind in kinds))
        for name, kinds in LAYOUTS.values())


def words(text, style=None):
    """Lines of a title: | goes on to the next."""
    return tag("text:p", {"text:style-name": style}, escape(text).replace("|", tag("text:line-break")))


def points(lines):
    items = ""
    for line in lines:
        items += tag("text:list-item", {}, tag("text:list", {}, tag("text:list-item", {}, words(line[2:]))) if line.startswith("- ") else words(line))
    return tag("text:list", {"text:style-name": "Marks"}, items)


class Deck:
    def __init__(self, title, accent, masters):
        self.title, self.accent, self.masters = title, accent, masters
        self.pages, self.looks = [], {}

    def look(self, b):
        """The style of words in a box of their own."""
        return self.looks.setdefault(b[4:], f"words{len(self.looks)}")

    def slide(self, name, master, layout, title=None, *bodies, before="", after="", places=None):
        m, held = self.masters[master], before
        def frame(kind, b, inside, moved=False):
            return tag("draw:frame", box(b, **{"presentation:class": kind, "presentation:style-name": f"{master}-{'outline1' if kind == 'outline' else kind}.a", "draw:layer": "layout",
                                               "presentation:user-transformed": "true" if moved else None}), tag("draw:text-box", {}, inside))
        if title:
            held += frame("title", m.title, words(title))
        for i, body in enumerate(bodies):
            b = places[i] if places else m.body
            held += frame("subtitle", b, words(body), bool(places)) if isinstance(body, str) else frame("outline", b, points(body), bool(places))
        self.pages.append(tag("draw:page", {"draw:name": name, "draw:style-name": "shown" if m.number else "plain", "draw:master-page-name": master,
                                            "presentation:presentation-page-layout-name": LAYOUTS[layout][0]}, held + after))

    def text(self, b, *lines):
        look = self.look(b)
        return tag("draw:frame", box(b, **{"draw:style-name": look, "draw:layer": "layout"}), tag("draw:text-box", {}, "".join(words(line, look) for line in lines)))

    def write(self):
        colors = sorted({part.split('draw:style-name="fill')[1][:6] for m in self.masters.values() for part in m.shapes} | {p[:6] for page in self.pages for p in page.split('draw:style-name="fill')[1:]})
        numbers = sorted({m.number[2] for m in self.masters.values() if m.number})
        styles = tag("style:default-style", {"style:family": "graphic"}, tag("style:text-properties", {"style:font-name": SANS, "fo:font-size": "18pt"}))
        styles += tag("style:style", {"style:name": "standard", "style:family": "graphic"}, tag("style:graphic-properties", {"draw:stroke": "none", "draw:fill": "solid", "draw:fill-color": self.accent})
                      + tag("style:text-properties", {"style:font-name": SANS, "fo:font-size": "18pt"}))
        styles += tag("draw:opacity", {"draw:name": "Fade", "draw:display-name": "Fade", "draw:style": "linear", "draw:start": "0%", "draw:end": "78%", "draw:angle": "0", "draw:border": "0%"})
        styles += "".join(master_styles(name, m, self.accent) for name, m in self.masters.items()) + layouts()
        automatic = tag("style:page-layout", {"style:name": "PM1"}, tag("style:page-layout-properties", {
            "fo:margin-top": "0cm", "fo:margin-bottom": "0cm", "fo:margin-left": "0cm", "fo:margin-right": "0cm", "fo:page-width": cm(WIDE), "fo:page-height": cm(HIGH), "style:print-orientation": "landscape"}))
        page = lambda name, **values: tag("style:style", {"style:name": name, "style:family": "drawing-page"}, tag("style:drawing-page-properties", values))
        automatic += "".join(page(f"ground-{name}", **{"draw:fill": "solid", "draw:fill-color": m.ground, "draw:background-size": "border"}) for name, m in self.masters.items())
        for name, number in (("plain", "false"), ("shown", "true")):
            automatic += page(name, **{"presentation:background-visible": "true", "presentation:background-objects-visible": "true", "presentation:display-page-number": number,
                                       "presentation:display-footer": number, "presentation:display-date-time": "false"})
        automatic += signs("Marks", self.accent)
        for name in self.masters:
            for kind in ("title", "subtitle", "outline1"):
                automatic += tag("style:style", {"style:name": f"{name}-{kind}.a", "style:family": "presentation", "style:parent-style-name": f"{name}-{kind}"})
        graphic = lambda name, inside: tag("style:style", {"style:name": name, "style:family": "graphic", "style:parent-style-name": "standard"}, tag("style:graphic-properties", inside))
        automatic += "".join(graphic(f"fill{color}", {"draw:stroke": "none", "draw:fill": "solid", "draw:fill-color": f"#{color}"}) for color in colors)
        automatic += graphic("fade", {"draw:stroke": "none", "draw:fill": "solid", "draw:fill-color": "#000000", "draw:opacity-name": "Fade"})
        automatic += graphic("photo", {"draw:stroke": "none", "draw:fill": "none"})
        for color in numbers:
            for kind, align in (("number", "end"), ("footer", "start")):
                automatic += presentation_style(f"{kind}{color[1:]}", size=10, color=color, font=SANS, align=align, graphic={"draw:textarea-vertical-align": "middle"})
        for (size, color, bold, font, align, sits), name in self.looks.items():
            automatic += graphic(name, {"draw:stroke": "none", "draw:fill": "none", "fo:padding": "0cm", "draw:auto-grow-height": "false", "draw:textarea-vertical-align": sits})
            automatic += tag("style:style", {"style:name": name, "style:family": "paragraph"}, paragraph_properties(align=align, line=115) + text_properties(size=size, color=color, bold=bold, font=font))
        masters = "".join(master_page(name, m) for name, m in self.masters.items())
        return document("presentation", self.title, styles, automatic, masters, tag("office:presentation", {}, "".join(self.pages)))


def common(deck, big, small, two):
    """What every one of them has: a slide of each kind."""
    left, right = two
    deck.slide("Points", "Content", "content", "What this is about", ["Start with what the room already knows", "Say the one thing they should remember", "Three or four points are plenty", "- Details fit one step in"])
    deck.slide("Section", "Section", "title", "First part", "What it answers, in a line")
    deck.slide("Two columns", "Content", "two", "Before and after", ["How it works today", "What it costs us", "Who waits, and for how long"], ["How it could work", "What it would save", "What has to happen first"], places=(left, right))
    third = (right.x + right.w - left.x - 2) / 3
    numbers = "".join(deck.text(big._replace(x=left.x + i * (third + 1), w=third), number) + deck.text(small._replace(x=left.x + i * (third + 1), w=third), what)
                      for i, (number, what) in enumerate((("72 %", "of visitors come back within a month"), ("3×", "faster than the old way, measured in March"), ("14 days", "from the first call to the opening"))))
    deck.slide("Three numbers", "Content", "only", "Three numbers", after=numbers)
    deck.slide("Quote", "Quote", "title", "“A sentence worth a slide of its own.”", "Who said it, and where")


def plain():
    ink, grey, blue = "#111827", "#6b7280", "#2563eb"
    number = (WIDE - 2 - 3, 14.2, "#9ca3af")
    head, body = Box(2, 1.5, 24, 1.8, 30, ink, sits="middle"), Box(2, 4.1, 24, 9.4, 20, "#374151")
    deck = Deck("Plain Slides", blue, {
        "Title": Master("#ffffff", [shape("rect", 2, 2, 1.6, 0.18, blue)], Box(2, 5, 22, 5.2, 54, ink, sits="bottom"), Box(2, 10.8, 22, 2.4, 20, grey)),
        "Section": Master("#f3f4f6", [shape("rect", 2, 2, 1.6, 0.18, blue)], Box(2, 5.4, 22, 3.6, 44, ink, sits="bottom"), Box(2, 9.6, 22, 2.4, 20, grey), number),
        "Content": Master("#ffffff", [], head, body, number),
        "Quote": Master("#ffffff", [shape("rect", 2, 4, 0.12, 6.4, blue)], Box(3, 4, 20, 6.4, 34, ink, sits="middle"), Box(3, 11, 20, 1.6, 16, grey), number),
    })
    deck.slide("Title", "Title", "title", "Title of the Talk", "Your Name|Name of the event, 3 May 2027")
    common(deck, Box(0, 5, 0, 2.8, 54, blue, sits="bottom"), Box(0, 8.2, 0, 3, 16, grey), (body._replace(w=11.5), body._replace(x=14.5, w=11.5)))
    deck.slide("End", "Title", "title", "Thank you", "you@example.org|example.org/talk")
    return deck.write()


def dark():
    white, soft, cyan, violet = "#f8fafc", "#a5b4cb", "#22d3ee", "#8b5cf6"
    ground, raised = "#0f172a", "#1e293b"
    number = (WIDE - 2 - 3, 14.2, "#64748b")
    rings = lambda x, y, d: [shape("circle", x, y, d, d, violet), shape("circle", x + d * 0.17, y + d * 0.17, d * 0.66, d * 0.66, cyan), shape("circle", x + d * 0.33, y + d * 0.33, d * 0.34, d * 0.34, ground)]
    head, body = Box(2, 1.5, 24, 1.8, 30, white, True, sits="middle"), Box(2, 4.1, 24, 9.4, 20, "#e2e8f0")
    deck = Deck("Dark Slides", cyan, {
        "Title": Master(ground, rings(16.6, -3.4, 17), Box(2, 5.4, 17, 5, 52, white, True, sits="bottom"), Box(2, 11, 17, 2.4, 18, soft)),
        "Section": Master(raised, rings(-3.2, 9.4, 9.6), Box(8.6, 5.2, 17.4, 3.6, 44, white, True, sits="bottom"), Box(8.6, 9.4, 17.4, 2.4, 20, soft), number),
        "Content": Master(ground, [shape("rect", 0, 1.9, 0.3, 1, cyan)], head, body, number),
        "Quote": Master(ground, [shape("circle", 22, 9.6, 10, 10, violet)], Box(2, 3.6, 20, 6.8, 34, white, sits="middle"), Box(2, 11, 18, 1.6, 16, cyan), number),
    })
    deck.slide("Title", "Title", "title", "Title of the Talk", "Your Name|Name of the event, 3 May 2027")
    common(deck, Box(0, 5, 0, 2.8, 54, cyan, True, sits="bottom"), Box(0, 8.2, 0, 3, 16, soft), (body._replace(w=11.5), body._replace(x=14.5, w=11.5)))
    deck.slide("End", "Title", "title", "Thank you", "you@example.org|example.org/talk")
    return deck.write()


def color():
    ink, coral, sun, teal, rose, cream = "#1c1917", "#ff5a3c", "#ffc83d", "#0b7a75", "#ffb3c7", "#fffaf0"
    number = (19.8, 14.2, "#78716c")
    q = lambda corner, x, y, d, c: shape(QUARTERS[corner], x, y, d, d, c)
    head, body = Box(2, 1.4, 21, 2, 32, ink, True, sits="middle"), Box(2, 4.3, 21, 9.2, 20, ink)
    side = [shape("rect", 24.8, 0, 3.2, 3.2, coral), q("bl", 24.8, 3.2, 3.2, sun), q("tr", 24.8, 6.4, 3.2, teal), shape("circle", 24.8, 9.6, 3.2, 3.2, rose)]
    deck = Deck("Color Slides", coral, {
        "Title": Master(coral, [shape("rect", 17.5, 0, 10.5, 15.75, sun), q("tl", 17.5, 0, 5.25, teal), q("br", 22.75, 0, 5.25, coral), shape("circle", 17.5, 5.25, 5.25, 5.25, cream), q("tr", 22.75, 5.25, 5.25, teal),
                                q("bl", 17.5, 10.5, 5.25, rose), q("tl", 22.75, 10.5, 5.25, cream)],
                        Box(2, 3.4, 14.2, 7, 50, "#ffffff", True, sits="bottom"), Box(2, 11, 14.2, 2.6, 18, "#fff1ec")),
        "Section": Master(teal, [q("br", 20, 7.75, 8, sun), shape("circle", 22.4, 1.2, 4, 4, rose)], Box(2, 5, 18, 3.8, 46, "#ffffff", True, sits="bottom"), Box(2, 9.4, 17, 2.4, 20, "#d5efed")),
        "Content": Master(cream, side, head, body, number),
        "Quote": Master(sun, [q("bl", 0, 9.75, 6, coral), q("tr", 23, 0, 5, teal)], Box(4, 2.6, 19, 7.4, 36, ink, True, sits="middle"), Box(8, 11, 15, 1.6, 16, ink)),
    })
    deck.slide("Title", "Title", "title", "Title of the Talk", "Your Name|Name of the event, 3 May 2027")
    common(deck, Box(0, 5, 0, 2.8, 46, coral, True, sits="bottom"), Box(0, 8.2, 0, 3, 16, ink), (body._replace(w=10), body._replace(x=13, w=10)))
    deck.slide("End", "Title", "title", "Thank you", "you@example.org|example.org/talk")
    return deck.write()


# ---- pictures drawn for the photo slides, to be replaced

def landscape(width, height, sky, hills, seed, sun=None):
    chance, scale = random.Random(seed), 2
    w, h = width * scale, height * scale
    image = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(image)
    mix = lambda a, b, t: tuple(round(p + (q - p) * t) for p, q in zip(a, b))
    for y in range(h):
        draw.line((0, y, w, y), fill=mix(*sky, min(1, y / h * 1.25)))
    if sun:
        x, y, r, tint = sun
        glow = Image.new("L", (w, h))
        ImageDraw.Draw(glow).ellipse((x * w - r * h * 2.2, y * h - r * h * 2.2, x * w + r * h * 2.2, y * h + r * h * 2.2), fill=70)
        image.paste(tint, mask=glow.filter(ImageFilter.GaussianBlur(h // 14)))
        ImageDraw.Draw(image).ellipse((x * w - r * h, y * h - r * h, x * w + r * h, y * h + r * h), fill=tint)
    draw = ImageDraw.Draw(image)
    for k, tint in enumerate(hills):
        base, rough = 0.52 + 0.46 * k / len(hills), 0.17 - 0.09 * k / len(hills)
        ridge = [chance.uniform(-1, 1), chance.uniform(-1, 1)]
        for step in range(8):
            ridge = [v for a, b in zip(ridge, ridge[1:]) for v in (a, (a + b) / 2 + chance.uniform(-1, 1) * 0.55 ** (step + 1))] + [ridge[-1]]
        line = [(i * w / (len(ridge) - 1), (base + v * rough) * h) for i, v in enumerate(ridge)]
        draw.polygon([(0, h), *line, (w, h)], fill=tint)
    out = io.BytesIO()
    image.resize((width, height), Image.LANCZOS).save(out, "JPEG", quality=84, optimize=True)
    return out.getvalue()


def photo():
    ink, grey, clay = "#292524", "#78716c", "#9a5b3c"
    number = (WIDE - 2 - 3, 14.2, "#a8a29e")
    dawn = landscape(1600, 900, ((58, 74, 120), (250, 190, 150)), ((156, 120, 150), (112, 88, 128), (72, 62, 100), (38, 36, 66)), 11, (0.68, 0.44, 0.045, (255, 240, 214)))
    forest = landscape(900, 1013, ((196, 218, 214), (240, 240, 224)), ((158, 190, 180), (106, 150, 138), (58, 104, 94), (26, 62, 58)), 5)
    sea = landscape(1600, 900, ((24, 52, 82), (120, 170, 190)), ((84, 134, 158), (50, 98, 126), (28, 66, 94), (14, 38, 60)), 23, (0.24, 0.3, 0.035, (244, 248, 244)))
    whole, half = Box(0, 0, WIDE, HIGH, 0, ""), Box(14, 0, 14, HIGH, 0, "")
    image = lambda data, b: picture(data, b.x, b.y, b.w, b.h, **{"draw:style-name": "photo", "draw:layer": "layout"})
    fade = tag("draw:rect", {"svg:x": "0cm", "svg:y": cm(HIGH / 3), "svg:width": cm(WIDE), "svg:height": cm(HIGH * 2 / 3), "draw:style-name": "fade", "draw:layer": "layout"})
    head, body = Box(2, 1.5, 24, 1.8, 30, ink, font=SERIF, sits="middle"), Box(2, 4.1, 24, 9.4, 19, "#44403c")
    deck = Deck("Photo Slides", clay, {
        "Title": Master("#1c1917", [], Box(2, 6.6, 24, 4.6, 54, "#ffffff", font=SERIF, sits="bottom"), Box(2, 11.7, 24, 2.2, 18, "#f5f5f4")),
        "Section": Master("#1c1917", [], Box(2, 7.2, 24, 3.6, 44, "#ffffff", font=SERIF, sits="bottom"), Box(2, 11.3, 24, 2.2, 18, "#f5f5f4")),
        "Content": Master("#faf8f5", [], head, body, number),
        "Beside a picture": Master("#faf8f5", [], Box(2, 1.5, 10.4, 3.4, 30, ink, font=SERIF, sits="bottom"), Box(2, 5.6, 10.4, 7.9, 18, "#44403c"), (9.4, 14.2, "#a8a29e")),
        "Quote": Master("#efe9e1", [], Box(4, 3.4, 20, 6.8, 34, ink, font=SERIF, align="center", sits="middle"), Box(4, 11, 20, 1.6, 16, clay, align="center"), number),
    })
    deck.slide("Title", "Title", "title", "Title of the Talk", "Your Name  ·  Name of the event, 3 May 2027", before=image(dawn, whole) + fade)
    deck.slide("Points and a picture", "Beside a picture", "content", "What this is about", ["Start with what the room already knows", "Say the one thing they should remember", "Let the picture do the rest"], before=image(forest, half))
    deck.slide("Section", "Section", "title", "First part", "What it answers, in a line", before=image(sea, whole) + fade)
    left, right = body._replace(w=11.5), body._replace(x=14.5, w=11.5)
    deck.slide("Two columns", "Content", "two", "Before and after", ["How it works today", "What it costs us", "Who waits, and for how long"], ["How it could work", "What it would save", "What has to happen first"], places=(left, right))
    deck.slide("Quote", "Quote", "title", "“A sentence worth a slide of its own.”", "Who said it, and where")
    deck.slide("End", "Title", "title", "Thank you", "you@example.org  ·  example.org/talk", before=image(dawn, whole) + fade)
    return deck.write()


ALL = {"plain-slides": plain, "dark-slides": dark, "color-slides": color, "photo-slides": photo}

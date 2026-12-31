# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
"""The templates of text documents."""

from xml.sax.saxutils import escape

from odf import SANS, SERIF, cm, document, ident, paragraph_style, tag

GREY, LINE = "#6b7280", "0.5pt solid #d1d5db"


def blank(text):
    """What is to be written over: a click selects all of it."""
    return tag("loext:content-control", {"loext:showing-place-holder": "true", "loext:plain-text": "true"}, escape(text))


def fill(text):
    """[Words in brackets] are blanks, | is a line break, a tab stays one, a label ends with ::."""
    if "::" in text:
        label, text = text.split("::", 1)
        return tag("text:span", {"text:style-name": "Strong_20_Emphasis"}, fill(label)) + fill(text)
    out, rest = "", text
    while "[" in rest:
        before, rest = rest.split("[", 1)
        inside, rest = rest.split("]", 1)
        out += escape(before) + blank(inside)
    out += escape(rest)
    return out.replace("|", tag("text:line-break")).replace("\t", tag("text:tab"))


def p(style, *lines):
    return "".join(tag("text:p", {"text:style-name": ident(style)}, fill(line)) for line in lines)


def h(level, text):
    return tag("text:h", {"text:style-name": f"Heading_20_{level}", "text:outline-level": level}, fill(text))


def points(*lines, style="List Bullet", signs="Bullets"):
    return tag("text:list", {"text:style-name": ident(signs)}, "".join(tag("text:list-item", {}, p(style, line)) for line in lines))


def bullets(name, sign, left, color=None, checks=False):
    level = tag("text:list-level-style-bullet", {"text:level": 1, "text:bullet-char": sign, "text:style-name": None},
                tag("style:list-level-properties", {"text:list-level-position-and-space-mode": "label-alignment"},
                    tag("style:list-level-label-alignment", {"text:label-followed-by": "listtab", "text:list-tab-stop-position": cm(left), "fo:text-indent": cm(-0.5),
                                                             "fo:margin-left": cm(left)}))
                + tag("style:text-properties", {"style:font-name": SANS, "fo:color": color}))
    return tag("text:list-style", {"style:name": ident(name), "style:display-name": name}, level)


def table(name, widths, rows, numbers=()):
    """`rows` are lists of texts, the first one the heading; `numbers` are the columns set right."""
    columns = "".join(tag("table:table-column", {"table:style-name": f"{name}.c{i}"}) for i in range(len(widths)))
    def row(texts, style, cell):
        return tag("table:table-row", {}, "".join(
            tag("table:table-cell", {"table:style-name": cell, "office:value-type": "string"}, p(style + " Number" if i in numbers else style, text)) for i, text in enumerate(texts)))
    return tag("table:table", {"table:name": name, "table:style-name": name}, columns
               + tag("table:table-header-rows", {}, row(rows[0], "Table Heading", "Cell.head")) + "".join(row(r, "Table Contents", "Cell") for r in rows[1:]))


def table_styles(name, widths):
    return tag("style:style", {"style:name": name, "style:family": "table"},
               tag("style:table-properties", {"style:width": cm(sum(widths)), "table:align": "left", "fo:margin-top": "0.2cm", "fo:margin-bottom": "0.5cm"})) \
        + "".join(tag("style:style", {"style:name": f"{name}.c{i}", "style:family": "table-column"}, tag("style:table-column-properties", {"style:column-width": cm(w)}))
                  for i, w in enumerate(widths))


def cell_styles(accent, fill=None):
    def cell(name, **more):
        return tag("style:style", {"style:name": name, "style:family": "table-cell"},
                   tag("style:table-cell-properties", {"fo:padding": "0.15cm", "fo:border-left": "none", "fo:border-right": "none", "fo:border-top": "none"} | more))
    return cell("Cell", **{"fo:border-bottom": LINE}) + cell("Cell.head", **{"fo:border-bottom": f"1pt solid {accent}", "fo:background-color": fill})


def page(name="Standard", layout="pm1", margins=(2.5, 2.5, 2.2, 2.5), header=None, footer=None, following=None, width=21, height=29.7):
    """One kind of page: top, right, bottom and left margin; what is on top and at the bottom of it."""
    top, right, bottom, left = margins
    edge = lambda name, present, side: tag(name, {}, tag("style:header-footer-properties", {"fo:min-height": "0.6cm", f"fo:margin-{side}": "0.6cm"}) if present else "")
    look = tag("style:page-layout", {"style:name": layout}, tag("style:page-layout-properties", {
        "fo:page-width": cm(width), "fo:page-height": cm(height), "style:print-orientation": "portrait", "fo:margin-top": cm(top), "fo:margin-right": cm(right),
        "fo:margin-bottom": cm(bottom), "fo:margin-left": cm(left)}) + edge("style:header-style", header, "bottom") + edge("style:footer-style", footer, "top"))
    master = tag("style:master-page", {"style:name": name, "style:page-layout-name": layout, "style:next-style-name": following},
                 (tag("style:header", {}, header) if header else "") + (tag("style:footer", {}, footer) if footer else ""))
    return look, master


NUMBER = tag("text:page-number", {"text:select-page": "current"}, "1")
COUNT = tag("text:page-count", {}, "1")


def numbered(style, before="", after=""):
    return tag("text:p", {"text:style-name": style}, fill(before) + NUMBER + after)


def styles(font, size, accent, heading=SANS, line=130, after=0.25, h1=16, h2=12.5, title=30, extra=""):
    s = paragraph_style
    return (
        tag("style:default-style", {"style:family": "paragraph"}, tag("style:paragraph-properties", {"style:tab-stop-distance": "1.25cm", "fo:orphans": 2, "fo:widows": 2})
            + tag("style:text-properties", {"style:font-name": font, "fo:font-size": f"{size}pt", "fo:hyphenate": "false"}))
        + tag("style:default-style", {"style:family": "graphic"}, tag("style:graphic-properties", {"draw:stroke": "none"}))
        + s("Standard", None, line=line)
        + s("Text body", then="Text body", after=after)
        + s("Heading", then="Text body", group="text", font=heading, before=0.6, after=0.2, keep=True, line=115)
        + s("Heading 1", "Heading", then="Text body", level=1, size=h1, color=accent, before=round(h1 * 0.045, 2), after=0.2)
        + s("Heading 2", "Heading", then="Text body", level=2, size=h2, bold=True, before=0.55, after=0.12)
        + s("Heading 3", "Heading", then="Text body", level=3, size=size, bold=True, color=GREY, before=0.4, after=0.08)
        + s("Title", "Heading", then="Subtitle", group="chapter", size=title, color=accent, before=0, after=0.1, line=105)
        + s("Subtitle", "Heading", then="Text body", group="chapter", size=round(title * 0.45, 1), color=GREY, before=0, after=0.8)
        + s("Header", group="extra", font=heading, size=8.5, color=GREY, line=100, tabs=[(16, "right")])
        + s("Footer", "Header", group="extra")
        + s("Table Contents", group="extra", font=heading, size=9.5, line=115)
        + s("Table Heading", "Table Contents", group="extra", bold=True, color=accent)
        + s("Table Contents Number", "Table Contents", group="extra", align="end")
        + s("Table Heading Number", "Table Heading", group="extra", align="end")
        + s("Caption", group="extra", font=heading, size=8.5, color=GREY, before=0.1, after=0.5)
        + s("List Bullet", "Text body", then="List Bullet", group="list", list_style="Bullets", after=0.1)
        + bullets("Bullets", "•", 0.6, accent)
        + tag("style:style", {"style:name": "Strong_20_Emphasis", "style:display-name": "Strong Emphasis", "style:family": "text"}, tag("style:text-properties", {"fo:font-weight": "bold"}))
        + tag("style:style", {"style:name": "Frame", "style:family": "graphic"}, tag("style:graphic-properties", {"fo:border": "none", "fo:padding": "0cm", "draw:fill": "none"}))
        + extra)


def text(title, look, automatic, masters, body):
    return document("text", title, look, automatic, masters, tag("office:text", {}, body))


def placed(style, x, y, width, order, height=None):
    return {"draw:style-name": style, "text:anchor-type": "page", "text:anchor-page-number": 1, "svg:x": cm(x), "svg:y": cm(y), "svg:width": cm(width), "svg:height": cm(height),
            "draw:z-index": order}


def shape_style(name, color):
    """Of a shape behind the words, or without a colour of a frame of them."""
    return tag("style:style", {"style:name": name, "style:family": "graphic", "style:parent-style-name": None if color else "Frame"}, tag("style:graphic-properties", {
        "draw:stroke": "none", "draw:fill": "solid" if color else "none", "draw:fill-color": color, "style:run-through": "background" if color else "foreground",
        "style:wrap": "run-through", "style:vertical-pos": "from-top", "style:vertical-rel": "page", "style:horizontal-pos": "from-left", "style:horizontal-rel": "page",
        "fo:border": "none", "fo:padding": "0cm", "fo:background-color": None if color else "transparent", "style:background-transparency": None if color else "100%",
        "style:flow-with-text": "false"}))


# ---- letters

def letter():
    accent = "#0f766e"
    s = paragraph_style
    look = styles(SERIF, 11, accent, line=145, after=0.35, extra=(
        s("Sender", font=SANS, size=9, color=GREY, group="extra", line=140)
        + s("Sender Name", "Sender", then="Sender", group="extra", size=22, color=accent, line=110, after=0.15)
        + s("Date", "Text body", group="text", before=1.6, after=0.9)
        + s("Salutation", "Text body", then="Text body", group="text")
        + s("Signature", "Text body", group="extra", before=1.4)))
    layout, master = page(margins=(2.2, 3.2, 2.2, 3.2))
    body = p("Sender Name", "[Your Name]") + p("Sender", "[12 Harbour Street, Lisbon]  ·  [you@example.org]  ·  [+351 21 000 0000]")
    body += p("Date", "[3 May 2027]") + p("Salutation", "Dear [Ana],")
    body += p("Text body",
              "[Thank you for the days by the sea. The house was full of light, the table was never empty, and the children still talk about the boat.]",
              "[We are back home and back to work, but the garden waited for us: the first figs are ripe, and there will be more than we can eat. Come and take some before the birds do.]",
              "[Write to me when you know your dates. The room upstairs is ready, and so is the good coffee.]")
    body += p("Text body", "With love,") + p("Signature", "[Your Name]")
    return text("Letter", look, layout, master, body)


def formal_letter():
    accent = "#1e3a5f"
    s = paragraph_style
    look = styles(SANS, 10, accent, line=140, after=0.3, extra=(
        s("Sender", size=8.5, color=GREY, group="extra", left=10.8, line=140)
        + s("Sender Name", "Sender", then="Sender", group="extra", size=15, bold=True, color=accent, line=110, after=0.15)
        + s("Addressee", group="extra", line=135)
        + s("Date", "Text body", group="text", before=1.0, after=0.7)
        + s("Subject", "Text body", then="Salutation", group="text", bold=True, size=11, color=accent, after=0.5)
        + s("Salutation", "Text body", then="Text body", group="text")
        + s("Signature", "Text body", group="extra", before=1.5, after=0)))
    # Folded in three, the address is behind the window of a DL envelope.
    foot = p("Footer", "[Company Name]  ·  [Registered in Lyon, no. 000 000 000]  ·  [IBAN FR00 0000 0000 0000 0000 0000 000]")
    layout, master = page(margins=(1.8, 2.2, 1.4, 2.5), footer=foot)
    body = p("Sender Name", "[Company Name]") + p("Sender", "[Street and number]|[Postcode and city]|[+33 4 00 00 00 00]|[office@example.com]")
    body += p("Addressee", "[Recipient’s Name]|[Company]|[Street and number]|[Postcode and city]")
    body += p("Date", "[Lyon, 3 May 2027]") + p("Subject", "[Your offer of 12 April, reference 2027-118]") + p("Salutation", "Dear [Ms Laurent],")
    body += p("Text body",
              "[Thank you for your offer. We are glad to accept it as it stands, with the work beginning on 1 June and ending by 30 September.]",
              "[Please send us the signed contract and the names of the people who will need access to the building. Our reception will have their passes ready on the first morning.]",
              "[If anything is unclear, call me directly at the number above.]")
    body += p("Text body", "Yours sincerely,") + p("Signature", "[Your Name]") + p("Text body", "[Your position]")
    return text("Formal Letter", look, layout, master, body)


# ---- work

def cv():
    accent = "#b4452c"
    s = paragraph_style
    look = styles(SANS, 9.5, accent, line=140, after=0.15, title=32, extra=(
        s("Role", then="Contact", size=13, color=GREY, after=0.35)
        + s("Contact", size=9, color=GREY, after=0.5, rule=LINE, padding=0.35)
        + s("Section", "Heading 1", then="Entry", level=1, size=10, bold=True, caps=True, spacing=1, color=accent, before=0.65, after=0.2)
        + s("Entry", "Text body", then="Entry Text", bold=True, left=4.2, indent=-4.2, tabs=[(4.2, "left")], before=0.25, after=0.03, keep=True)
        + s("Entry Text", "Text body", then="Entry", left=4.2, after=0.1)
        + s("Skill", "Text body", then="Skill", left=4.2, indent=-4.2, tabs=[(4.2, "left")], after=0.08)
        + s("Entry Point", "Entry Text", then="Entry Point", list_style="Entry Bullets", after=0.05)
        + bullets("Entry Bullets", "•", 4.7, accent)))
    layout, master = page(margins=(1.8, 2.2, 1.6, 2.2))
    def section(name):
        return tag("text:h", {"text:style-name": "Section", "text:outline-level": 1}, name)
    done = lambda *lines: points(*lines, style="Entry Point", signs="Entry Bullets")
    body = p("Title", "[Your Name]") + p("Role", "[Landscape architect]")
    body += p("Contact", "[Porto, Portugal]   ·   [+351 22 000 0000]   ·   [you@example.org]   ·   [example.org]")
    body += p("Text body", "[Ten years of parks, school yards and river banks, from the first sketch to the last tree. Happiest on site, at ease with budgets, and used to explaining a plan to a room of neighbours.]")
    body += section("Experience")
    body += p("Entry", "[2022 – today]\t[Lead designer, Studio Name]") + done("[Led the renewal of a 9-hectare riverside park, opened on time and 4 % under budget]", "[Brought four schools and two associations into the design]")
    body += p("Entry", "[2018 – 2022]\t[Landscape architect, City of Porto]") + done("[Drew and followed the building of eleven playgrounds]", "[Wrote the city’s guide to shade trees]")
    body += p("Entry", "[2016 – 2018]\t[Junior designer, Another Studio]") + p("Entry Text", "[Site surveys, planting plans and models.]")
    body += section("Education") + p("Entry", "[2014 – 2016]\t[Master of Landscape Architecture]") + p("Entry Text", "[University of Porto, with distinction]")
    body += p("Entry", "[2011 – 2014]\t[Bachelor of Architecture]") + p("Entry Text", "[University of Coimbra]")
    body += section("Skills") + p("Skill", "Languages::\t[Portuguese, English, Spanish]", "Software::\t[QGIS, Krita, LibreOffice]", "Other::\t[Site safety certificate, driving licence]")
    return text("CV", look, layout, master, body)


def outline_numbers():
    levels = "".join(tag("text:outline-level-style", {"text:level": n, "style:num-format": "1", "text:display-levels": n if n > 1 else None,
                                                      "loext:num-list-format": ".".join(f"%{i}%" for i in range(1, n + 1))},
                         tag("style:list-level-properties", {"text:list-level-position-and-space-mode": "label-alignment"},
                             tag("style:list-level-label-alignment", {"text:label-followed-by": "listtab", "text:list-tab-stop-position": "1cm", "fo:text-indent": "-1cm", "fo:margin-left": "1cm"})))
                     for n in (1, 2))
    return tag("text:outline-style", {"style:name": "Outline"}, levels)


def contents():
    """A table of contents of the two first levels."""
    entry = lambda level: tag("text:table-of-content-entry-template", {"text:outline-level": level, "text:style-name": f"Contents_20_{level}"},
                              tag("text:index-entry-link-start") + tag("text:index-entry-chapter") + tag("text:index-entry-span", {}, " ") + tag("text:index-entry-text")
                              + tag("text:index-entry-tab-stop", {"style:type": "right", "style:leader-char": " "}) + tag("text:index-entry-page-number") + tag("text:index-entry-link-end"))
    return tag("text:table-of-content", {"text:name": "Contents", "text:protected": "false"},
               tag("text:table-of-content-source", {"text:outline-level": 2},
                   tag("text:index-title-template", {"text:style-name": "Contents_20_Heading"}, "Contents") + entry(1) + entry(2))
               + tag("text:index-body", {}, tag("text:index-title", {"text:name": "Contents_Head"}, p("Contents Heading", "Contents"))))


def report():
    accent = "#1d4ed8"
    s = paragraph_style
    widths = (7, 3, 3, 3)
    look = styles(SERIF, 10.5, accent, line=145, after=0.3, h1=18, h2=13, title=38, extra=(
        s("Cover Title", "Title", then="Cover Subtitle", group="chapter", size=44, color="#ffffff", before=8.2, after=0.5)
        + s("Cover Subtitle", "Subtitle", then="Cover Text", group="chapter", size=17, color="#dbe5ff", after=7)
        + s("Cover Text", font=SANS, size=10.5, color=GREY, group="chapter", line=150)
        + s("Contents Heading", "Heading", group="index", size=18, color=accent, before=0, after=0.5, page=True)
        + s("Contents 1", group="index", font=SANS, size=10, bold=True, before=0.2, tabs=[(16, "right")])
        + s("Contents 2", group="index", font=SANS, size=10, left=0.6, tabs=[(16, "right")])
        + s("Summary", "Text body", group="text", font=SANS, size=10, fill="#eff4ff", padding=0.4, left=0.4, right=0.4, after=0.6)
        + outline_numbers()))
    head = tag("text:p", {"text:style-name": "Header"}, tag("text:title", {}, "Report Title") + tag("text:tab") + tag("text:chapter", {"text:display": "name", "text:outline-level": 1}))
    cover, first = page("First_20_Page", "pm0", (2.5, 2.5, 2.2, 2.5), following="Standard")
    layout, master = page(margins=(1.8, 2.5, 1.4, 2.5), header=head, footer=numbered("Footer", "\t"))
    automatic = cover + layout + table_styles("Costs", widths) + cell_styles(accent) \
        + tag("style:style", {"style:name": "Cover", "style:family": "paragraph", "style:parent-style-name": "Cover_20_Title", "style:master-page-name": "First_20_Page"})
    automatic += shape_style("Block", accent) + shape_style("Edge", "#60a5fa")
    body = tag("draw:rect", placed("Block", 0, 0, 21.1, 0, 18.2)) + tag("draw:rect", placed("Edge", 0, 18.2, 21.1, 1, 0.35))
    body += tag("text:p", {"text:style-name": "Cover"}, blank("Report Title")) + p("Cover Subtitle", "[What it is about, in one line]")
    body += p("Cover Text", "[Your Name]|[Organization]|[3 May 2027]") + contents()
    body += tag("text:h", {"text:style-name": "Chapter", "text:outline-level": 1}, "Summary")
    automatic += tag("style:style", {"style:name": "Chapter", "style:family": "paragraph", "style:parent-style-name": "Heading_20_1"}, tag("style:paragraph-properties", {"fo:break-before": "page"}))
    body += p("Summary", "[The whole report in one paragraph: what was asked, what was found, what should happen now. Many readers will read only this.]")
    body += h(1, "Background") + p("Text body", "[Why this report exists, who asked for it, and what happened before.]")
    body += h(2, "What was asked") + p("Text body", "[The question, in the words of whoever asked it.]")
    body += h(2, "How we worked") + p("Text body", "[Where the numbers come from, who was interviewed, what was measured and when.]")
    body += h(1, "Findings") + p("Text body", "[Start with the finding that matters most. One idea a paragraph, and the evidence right after it.]")
    body += points("[The first thing we learned]", "[The second]", "[The third]")
    body += table("Costs", widths, [["Item", "2025", "2026", "2027"], ["[Materials]", "[12,400]", "[13,100]", "[12,900]"], ["[Work]", "[31,000]", "[33,500]", "[36,200]"], ["[Transport]", "[4,800]", "[4,650]", "[4,900]"]], numbers=(1, 2, 3))
    body += p("Caption", "[Costs a year, in euros]")
    body += h(1, "Recommendations") + p("Text body", "[What to do, who should do it, and by when.]") + h(1, "Sources") + p("Text body", "[Author, title, year.]")
    return text("Report Title", look, automatic, first + master, body)


def meeting_notes():
    accent = "#6d28d9"
    s = paragraph_style
    widths = (9.4, 3.8, 3.3)
    look = styles(SANS, 9.5, accent, line=135, after=0.12, h1=13, h2=10.5, title=26, extra=(
        s("Footer", "Header", group="extra", tabs=[(16.5, "right")])
        + s("Facts", then="Facts", left=2.8, indent=-2.8, tabs=[(2.8, "left")], after=0.05)
        + s("Decision", "Text body", then="Decision", group="list", list_style="Decisions", after=0.1)
        + bullets("Decisions", "→", 0.6, accent)))
    layout, master = page(margins=(1.8, 2.25, 1.2, 2.25), footer=numbered("Footer", "[Name of the meeting]\t"))
    body = p("Title", "[Name of the meeting]") + p("Subtitle", "Meeting notes")
    body += p("Facts", "When::\t[Monday 3 May 2027, 10:00 – 11:00]", "Where::\t[Room 2, or a link]", "Present::\t[Ada, Ben, Chiara, Deniz]", "Absent::\t[Emil]", "Notes by::\t[Chiara]")
    body += h(1, "Agenda") + points("[What changed since last time]", "[The new opening hours]", "[Anything else]")
    body += h(1, "What was said") + h(2, "[What changed since last time]") + p("Text body", "[The points made, and who made them.]") + h(2, "[The new opening hours]") + p("Text body", "[The points made, and who made them.]")
    body += h(1, "Decisions") + points("[Open until 20:00 on Thursdays, from June]", "[Ask for two more quotes for the sign]", style="Decision", signs="Decisions")
    body += h(1, "To do") + table("Actions", widths, [["What", "Who", "By when"], ["[Write to the suppliers]", "[Ben]", "[7 May]"], ["[Update the website]", "[Ada]", "[14 May]"], ["[Book the room for the next meeting]", "[Deniz]", "[14 May]"]])
    body += p("Text body", "Next meeting::  [Monday 17 May 2027, 10:00]")
    return text("Meeting Notes", look, layout + table_styles("Actions", widths) + cell_styles(accent), master, body)


# ---- school and home

def essay():
    accent = "#1f2937"
    s = paragraph_style
    look = styles(SERIF, 12, accent, heading=SERIF, line=180, after=0, h1=12, h2=12, title=16, extra=(
        s("Student", then="Student")
        + s("Essay Title", "Title", then="First Line", group="chapter", size=16, align="center", before=0.6, after=0.6)
        + s("First Line", "Text body", then="First Line", group="text", indent=1.25)
        + s("Quotations", "Text body", group="html", left=1.25, right=1.25, after=0.3, before=0.3, line=150)
        + s("Bibliography", "Text body", then="Bibliography", group="index", left=1.25, indent=-1.25)
        + s("Bibliography Heading", "Heading", then="Bibliography", group="index", size=12, align="center", page=True)))
    layout, master = page(margins=(1.5, 2.54, 2.54, 2.54), header=tag("text:p", {"text:style-name": "Header"}, tag("text:tab") + blank("Surname") + " " + NUMBER))
    body = p("Student", "[Your Name]", "[Teacher’s Name]", "[Course]", "[3 May 2027]") + p("Essay Title", "[Title of the Essay]")
    body += p("First Line", "[Open with the question the essay answers and why it is worth asking. End the paragraph with your answer, in one sentence: everything after this defends it.]",
              "[Give each paragraph one reason. Say it, show where it comes from, and explain how it supports your answer.]")
    body += p("Quotations", "[A longer quotation goes in its own paragraph, without quotation marks, and is followed by its author and page.] ([Author] [12])")
    body += p("First Line", "[Meet the best argument against your answer, and reply to it.]", "[Close by saying what follows from your answer, without repeating the opening.]")
    body += p("Bibliography Heading", "Works Cited") + p("Bibliography", "[Surname, Name. Title of the Book. Publisher, 2020.]", "[Surname, Name. “Title of the Article.” Title of the Journal, vol. 12, no. 3, 2024, pp. 45–61.]")
    return text("Essay", look, layout, master, body)


def flyer():
    coral, cream, ink, sun = "#e4572e", "#fff4e6", "#2b2118", "#f7b32b"
    s = paragraph_style
    look = styles(SANS, 12, coral, line=130, after=0.2, extra=(
        s("Flyer Kicker", then="Flyer Title", size=13, bold=True, caps=True, spacing=2, color=ink, after=0.3)
        + s("Flyer Title", "Title", then="Flyer Text", group="chapter", size=64, bold=True, color=cream, line=95, after=0.5)
        + s("Flyer Text", "Text body", size=15, color=cream, line=135)
        + s("Flyer When", then="Flyer Text", size=26, bold=True, color=coral, line=110)
        + s("Flyer Facts", size=12, color=ink, line=140)))
    layout, master = page(margins=(2.2, 2, 1.5, 2))
    shapes = tag("draw:rect", placed("Ground", 0, 0, 21.1, 0, 29.7)) + tag("draw:rect", placed("Block", 0, 0, 21.1, 1, 20.4))
    shapes += tag("draw:circle", placed("Sun", 12.2, 10.6, 11, 2, 11)) + tag("draw:circle", placed("Moon", 15.05, 13.45, 5.3, 3, 5.3)) + tag("draw:rect", placed("Ground", 0, 20.4, 21.1, 4, 9.3))
    frame = lambda x, y, width, height, inside, order: tag("draw:frame", placed("Words", x, y, width, order), tag("draw:text-box", {"fo:min-height": cm(height)}, inside))
    shapes += frame(1.8, 2, 17, 14, p("Flyer Kicker", "[Every Friday in June]") + p("Flyer Title", "[Music in the Garden]")
                    + p("Flyer Text", "[Four evenings of songs under the trees. Bring a blanket and something to share.]"), 5)
    shapes += frame(1.8, 21.8, 8.6, 5, p("Flyer When", "[From 7 pm]") + p("Flyer Facts", "[4, 11, 18 and 25 June]", "[Free for everyone]"), 6)
    shapes += frame(11, 21.8, 8.2, 5, p("Flyer When", "[Where]") + p("Flyer Facts", "[Community garden]", "[Via dei Tigli 14]", "[example.org/garden]"), 7)
    automatic = layout + "".join(shape_style(*one) for one in (("Ground", cream), ("Block", coral), ("Sun", sun), ("Moon", coral), ("Words", None)))
    return text("Flyer", look, automatic, master, shapes + p("Standard", ""))


ALL = {"letter": letter, "formal-letter": formal_letter, "cv": cv, "report": report, "meeting-notes": meeting_notes, "essay": essay, "flyer": flyer}

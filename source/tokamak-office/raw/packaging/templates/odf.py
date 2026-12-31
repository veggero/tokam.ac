# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
"""The words templates are written in: styles, shapes and pages of OpenDocument, short."""

import base64
from xml.sax.saxutils import escape, quoteattr

SANS, SERIF = "Noto Sans", "Noto Serif"

SPACES = {
    "office": "office:1.0", "style": "style:1.0", "text": "text:1.0", "table": "table:1.0", "draw": "drawing:1.0",
    "fo": "xsl-fo-compatible:1.0", "svg": "svg-compatible:1.0", "presentation": "presentation:1.0", "meta": "meta:1.0",
}
XMLNS = " ".join(f'xmlns:{k}="urn:oasis:names:tc:opendocument:xmlns:{v}"' for k, v in SPACES.items()) \
    + ' xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:xlink="http://www.w3.org/1999/xlink"' \
    + ' xmlns:loext="urn:org:documentfoundation:names:experimental:office:xmlns:loext:1.0"'


def attrs(values):
    return "".join(f" {k}={quoteattr(str(v))}" for k, v in values.items() if v is not None)


def tag(name, values=None, inside=""):
    return f"<{name}{attrs(values or {})}>{inside}</{name}>" if inside else f"<{name}{attrs(values or {})}/>"


def cm(value):
    return None if value is None else f"{value:g}cm"


def ident(name):
    return name.replace(" ", "_20_")


def text_properties(font=None, size=None, color=None, bold=None, italic=None, caps=None, spacing=None, **_):
    values = {
        "fo:font-size": size and f"{size:g}pt", "fo:color": color,
        "fo:font-weight": None if bold is None else "bold" if bold else "normal",
        "fo:font-style": None if italic is None else "italic" if italic else "normal",
        "fo:text-transform": caps and "uppercase", "fo:letter-spacing": spacing and f"{spacing:g}pt",
        "style:font-name": font,
    }
    return tag("style:text-properties", values) if any(v is not None for v in values.values()) else ""


def paragraph_properties(before=None, after=None, line=None, align=None, left=None, right=None, indent=None, keep=None, tabs=(), rule=None, over=None,
                         padding=None, fill=None, page=None, number=None, **_):
    values = {
        "fo:margin-top": cm(before), "fo:margin-bottom": cm(after), "fo:line-height": line and f"{line}%", "fo:text-align": align,
        "fo:margin-left": cm(left), "fo:margin-right": cm(right), "fo:text-indent": cm(indent), "fo:keep-with-next": keep and "always",
        "fo:border-bottom": rule, "fo:border-top": over, "fo:background-color": fill, "fo:break-before": page and "page", "text:number-lines": number,
    }
    if padding is not None:
        values |= {"fo:padding-bottom" if rule else "fo:padding-top" if over else "fo:padding": cm(padding)}
    if rule or over:
        values |= {"fo:border-left": "none", "fo:border-right": "none", "fo:border-top": over or "none", "fo:border-bottom": rule or "none"}
    stops = "".join(tag("style:tab-stop", {"style:position": cm(at), "style:type": kind}) for at, kind in tabs)
    inside = tag("style:tab-stops", {}, stops) if stops else ""
    return tag("style:paragraph-properties", values, inside) if inside or any(v is not None for v in values.values()) else ""


def paragraph_style(name, parent="Standard", then=None, level=None, list_style=None, group="text", master=None, **look):
    """A paragraph style; `then` is the one Enter goes on with."""
    values = {
        "style:name": ident(name), "style:display-name": name if " " in name else None, "style:family": "paragraph",
        "style:parent-style-name": parent and ident(parent), "style:next-style-name": then and ident(then), "style:class": group,
        "style:default-outline-level": level, "style:list-style-name": list_style and ident(list_style), "style:master-page-name": master,
    }
    return tag("style:style", values, paragraph_properties(**look) + text_properties(**look))


def fonts():
    return tag("office:font-face-decls", {}, "".join(
        tag("style:font-face", {"style:name": name, "svg:font-family": f"'{name}'", "style:font-family-generic": kind, "style:font-pitch": "variable"})
        for name, kind in ((SANS, "swiss"), (SERIF, "roman"))))


def picture(data, x, y, w, h, **more):
    """A picture from its bytes."""
    return tag("draw:frame", {"svg:x": cm(x), "svg:y": cm(y), "svg:width": cm(w), "svg:height": cm(h)} | more,
               tag("draw:image", {}, tag("office:binary-data", {}, base64.b64encode(data).decode())))


def document(kind, title, styles, automatic, masters, body):
    return (f'<?xml version="1.0" encoding="UTF-8"?>\n<office:document {XMLNS} office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.{kind}">'
            + tag("office:meta", {}, tag("dc:title", {}, escape(title)))
            + fonts() + tag("office:styles", {}, styles) + tag("office:automatic-styles", {}, automatic)
            + tag("office:master-styles", {}, masters) + tag("office:body", {}, body) + "</office:document>")

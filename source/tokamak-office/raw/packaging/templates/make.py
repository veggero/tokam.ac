#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
"""Makes the templates beside it, all or the ones named: make.py [--pictures FOLDER] [NAME…]
Needs LibreOffice, its Python bridge (python3-uno), Pillow, poppler's tools and the Noto fonts; it works in a profile of its own."""

import argparse
import io
import pathlib
import re
import subprocess
import tempfile
import time
import zipfile

import uno
from com.sun.star.beans import PropertyValue
from com.sun.star.connection import NoConnectException
from PIL import Image

import sheets
import slides
import texts

HERE = pathlib.Path(__file__).resolve().parent
KINDS = {"ott": ("writer8_template", "writer_pdf_Export"), "ots": ("calc8_template", "calc_pdf_Export"), "otp": ("impress8_template", "impress_pdf_Export")}


def options(**values):
    return tuple(PropertyValue(Name=name, Value=value) for name, value in values.items())


def desktop(profile, pipe):
    office = subprocess.Popen(["soffice", f"-env:UserInstallation=file://{profile}", "--headless", "--norestore", "--nologo", f"--accept=pipe,name={pipe};urp;"])
    resolver = uno.getComponentContext().ServiceManager.createInstance("com.sun.star.bridge.UnoUrlResolver")
    for _ in range(120):
        try:
            context = resolver.resolve(f"uno:pipe,name={pipe};urp;StarOffice.ComponentContext")
            return office, context.ServiceManager.createInstanceWithContext("com.sun.star.frame.Desktop", context)
        except NoConnectException:
            time.sleep(0.25)
    raise SystemExit("LibreOffice does not answer")


def picture(pages):
    """The first page of a PDF as the welcome screen shows it."""
    drawn = subprocess.run(["pdftoppm", "-f", "1", "-l", "1", "-scale-to", "512", "-png", pages], check=True, capture_output=True).stdout
    small = io.BytesIO()
    Image.open(io.BytesIO(drawn)).convert("RGB").quantize(128, dither=Image.Dither.NONE).save(small, "PNG", optimize=True)
    return small.getvalue()


def tidy(path, thumbnail):
    """Leaves out what only this machine said, so that a document begun from it is in its writer's language."""
    whole = path.with_suffix(".tmp")
    with zipfile.ZipFile(path) as old, zipfile.ZipFile(whole, "w") as new:
        for item in old.infolist():
            data = old.read(item)
            if item.filename in ("styles.xml", "content.xml"):
                data = re.sub(rb' (fo|style|number):(language|country)(-asian|-complex)?="[^"]*"', b"", data)
            elif item.filename == "Thumbnails/thumbnail.png":
                data = thumbnail
            elif item.filename == "meta.xml":
                data = re.sub(rb"<(dc:date|dc:creator|meta:initial-creator|meta:creation-date|meta:editing-duration|meta:editing-cycles|meta:generator)>[^<]*</\1>", b"", data)
            new.writestr(item, data, zipfile.ZIP_STORED if item.filename == "mimetype" else zipfile.ZIP_DEFLATED)
    whole.replace(path)


def main():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--pictures", type=pathlib.Path, help="also draws the pages of each there")
    arguments.add_argument("names", nargs="*")
    asked = arguments.parse_args()
    with tempfile.TemporaryDirectory(dir=HERE) as folder:
        work = pathlib.Path(folder)
        office, desk = desktop(work / "profile", work.name)
        try:
            for ending, module in (("ott", texts), ("ots", sheets), ("otp", slides)):
                store, pdf = KINDS[ending]
                for name, make in module.ALL.items():
                    if asked.names and name not in asked.names:
                        continue
                    if ending == "ots":
                        document = desk.loadComponentFromURL("private:factory/scalc", "_blank", 0, options(Hidden=True))
                        make(document)
                    else:
                        source = work / f"{name}.xml"
                        source.write_text(make())
                        document = desk.loadComponentFromURL(source.as_uri(), "_blank", 0, options(Hidden=True))
                    if ending == "ott":
                        for index in range(document.DocumentIndexes.Count):
                            document.DocumentIndexes.getByIndex(index).update()
                    target = HERE / f"{name}.{ending}"
                    document.storeToURL(target.as_uri(), options(FilterName=store))
                    pages = work / f"{name}.pdf"
                    document.storeToURL(pages.as_uri(), options(FilterName=pdf))
                    document.close(True)
                    if asked.pictures:
                        asked.pictures.mkdir(parents=True, exist_ok=True)
                        subprocess.run(["pdftoppm", "-r", "60", "-png", pages, asked.pictures / name], check=True)
                    tidy(target, picture(pages))
                    print(target.name)
        finally:
            desk.terminate()
            office.wait(20)


if __name__ == "__main__":
    main()

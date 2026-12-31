# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
"""The templates of spreadsheets, written into a new one LibreOffice has open."""

import datetime

import uno
from com.sun.star.awt import FontWeight, Rectangle, Size
from com.sun.star.beans import PropertyValue
from com.sun.star.lang import Locale
from com.sun.star.sheet.ConditionOperator import FORMULA
from com.sun.star.sheet.ValidationType import LIST
from com.sun.star.table import BorderLine2, CellRangeAddress
from com.sun.star.table.CellHoriJustify import CENTER, LEFT, RIGHT
from com.sun.star.table.CellVertJustify2 import CENTER as MIDDLE

from odf import SANS

INK, GREY, PALE, LINE = 0x1F2937, 0x6B7280, 0xF3F4F6, 0xD1D5DB
MONEY, WHOLE, PERCENT, DATE = "#,##0.00", "0", "0%", "D MMM YYYY"
SIDES = {"left": LEFT, "center": CENTER, "right": RIGHT}


def hundredths(cm):
    return round(cm * 1000)


def line(color=LINE, width=0.5):
    return BorderLine2(Color=color, OuterLineWidth=round(width * 35.3), LineWidth=round(width * 35.3))


class Book:
    """The new workbook: its styles by name, its sheets by what is in them."""

    def __init__(self, document, accent, title):
        self.document, self.accent = document, accent
        document.DocumentProperties.Title = title
        self.styles = document.StyleFamilies.getByName("CellStyles")
        self.look("Default", font=SANS, size=10, color=INK)
        self.look("Title", size=22, color=accent)
        self.look("Small", size=9, color=GREY)
        self.look("Label", size=9, color=GREY)
        self.look("Label Right", "Label", align="right")
        self.look("Heading", size=9.5, bold=True, color=accent, under=line(accent, 1))
        self.look("Heading Right", "Heading", align="right")
        self.look("Heading Center", "Heading", align="center")
        self.look("Text", under=line())
        self.look("Amount", "Text", number=MONEY)
        self.look("Date", "Text", number=DATE, align="left")
        self.look("Total", bold=True, size=11, number=MONEY, over=line(accent, 1))

    def look(self, name, parent="Default", font=None, size=None, color=None, bold=None, fill=None, align=None, number=None, under=None, over=None, box=None, indent=None, wrap=None):
        if not self.styles.hasByName(name):
            self.styles.insertByName(name, self.document.createInstance("com.sun.star.style.CellStyle"))
            self.styles.getByName(name).ParentStyle = parent
        style = self.styles.getByName(name)
        if name == "Default":
            style.VertJustify = MIDDLE
        for key, value in {
            "CharFontName": font, "CharHeight": size, "CharColor": color, "CharWeight": None if bold is None else FontWeight.BOLD if bold else FontWeight.NORMAL,
            "CellBackColor": fill, "HoriJustify": align and SIDES[align], "BottomBorder2": under or box, "TopBorder2": over or box, "LeftBorder2": box, "RightBorder2": box,
            "ParaIndent": indent and hundredths(indent), "IsTextWrapped": wrap, "NumberFormat": number and self.format(number),
        }.items():
            if value is not None:
                setattr(style, key, value)
        return name

    def format(self, code):
        known, locale = self.document.NumberFormats, Locale("en", "US", "")
        key = known.queryKey(code, locale, False)
        return key if key != -1 else known.addNew(code, locale)

    def sheet(self, name, widths, first=False, landscape=False, row=0.62):
        sheets = self.document.Sheets
        if first:
            sheets.getByIndex(0).Name = name
        else:
            sheets.insertNewByName(name, sheets.Count)
        return Sheet(self, sheets.getByName(name), widths, landscape, row)

    def show(self, sheet, cell="A1"):
        """The sheet and the cell it opens at."""
        window = self.document.CurrentController
        for one in self.document.Sheets:
            window.setActiveSheet(one)
            window.ShowGrid = False
        window.setActiveSheet(sheet.sheet)
        window.select(sheet.sheet.getCellRangeByName(cell))


class Sheet:
    def __init__(self, book, sheet, widths, landscape, row):
        self.book, self.sheet = book, sheet
        for column, width in enumerate(widths):
            sheet.Columns.getByIndex(column).Width = hundredths(width)
        sheet.Rows.Height = hundredths(row)
        pages = book.document.StyleFamilies.getByName("PageStyles")
        if not pages.hasByName(sheet.Name):
            pages.insertByName(sheet.Name, book.document.createInstance("com.sun.star.style.PageStyle"))
        page = pages.getByName(sheet.Name)
        page.IsLandscape = landscape
        page.Size = Size(29700, 21000) if landscape else Size(21000, 29700)
        page.LeftMargin = page.RightMargin = 1500
        page.TopMargin = page.BottomMargin = 1500
        page.HeaderIsOn = page.FooterIsOn = False
        page.CenterHorizontally = True
        page.ScaleToPagesX = page.ScaleToPagesY = 1
        sheet.PageStyle = sheet.Name

    def put(self, at, value, style=None):
        """A number, a date, a formula or words; `at` may be a range, which then only gets the style, the first cell the value."""
        place = self.sheet.getCellRangeByName(at)
        cell = place.getCellByPosition(0, 0)
        if style:
            place.CellStyle = style
        if isinstance(value, datetime.date):
            cell.Value = (value - datetime.date(1899, 12, 30)).days
        elif isinstance(value, (int, float)):
            cell.Value = value
        elif value and value.startswith("="):
            cell.Formula = value
        elif value:
            cell.String = value

    def row(self, column, row, values, styles):
        for offset, value in enumerate(values):
            style = styles if isinstance(styles, str) else styles[offset]
            self.put(name(column + offset, row), value, style)

    def height(self, row, cm):
        self.sheet.Rows.getByIndex(row - 1).Height = hundredths(cm)

    def merge(self, at):
        self.sheet.getCellRangeByName(at).merge(True)

    def when(self, at, *rules):
        """The styles cells of a range have while a formula, written for the first of them, holds."""
        place = self.sheet.getCellRangeByName(at)
        conditions, first = place.ConditionalFormat, place.getCellByPosition(0, 0).CellAddress
        for formula, style in rules:
            conditions.addNew((PropertyValue(Name="Operator", Value=FORMULA), PropertyValue(Name="Formula1", Value=formula),
                               PropertyValue(Name="SourcePosition", Value=first), PropertyValue(Name="StyleName", Value=style)))
        place.ConditionalFormat = conditions

    def choose(self, at, source):
        """A list to choose from in the cells of a range."""
        place = self.sheet.getCellRangeByName(at)
        rule = place.Validation
        rule.Type, rule.ShowList, rule.ShowErrorMessage, rule.IgnoreBlankCells = LIST, 1, False, True
        rule.setFormula1(source)
        place.Validation = rule

    def freeze(self, column, row):
        self.book.document.CurrentController.setActiveSheet(self.sheet)
        self.book.document.CurrentController.freezeAtPosition(column, row)

    def chart(self, title, at, ranges, diagram, colors, legend=True, **more):
        """`at` is its place in centimetres: x, y, width and height."""
        place = Rectangle(*map(hundredths, at))
        self.sheet.Charts.addNewByName(title, place, tuple(self.sheet.getCellRangeByName(r).RangeAddress for r in ranges), True, True)
        chart = self.sheet.Charts.getByName(title).EmbeddedObject
        chart.Diagram = chart.createInstance(f"com.sun.star.chart.{diagram}")
        chart.HasMainTitle = False
        chart.HasLegend = legend
        for part in (chart.Area, chart.Legend, chart.Diagram.Wall):
            part.LineStyle, part.FillStyle = uno.Enum("com.sun.star.drawing.LineStyle", "NONE"), uno.Enum("com.sun.star.drawing.FillStyle", "NONE")
        if legend:
            chart.Legend.CharHeight, chart.Legend.CharFontName, chart.Legend.CharColor = 9, SANS, INK
        series = chart.FirstDiagram.CoordinateSystems[0].ChartTypes[0].DataSeries
        if diagram == "DonutDiagram":
            for point, color in enumerate(colors):
                series[0].getDataPointByIndex(point).Color = color
        else:
            for one, color in zip(series, colors):
                one.Color = color
            wall = chart.Diagram
            wall.YMainGrid.LineColor = LINE
            for axis in (wall.XAxis, wall.YAxis):
                axis.CharHeight, axis.CharFontName, axis.CharColor, axis.LineColor = 8.5, SANS, GREY, LINE
        for key, value in more.items():
            setattr(chart.Diagram, key, value)


def name(column, row):
    """0, 1 is A1."""
    letters = ""
    column += 1
    while column:
        column, rest = divmod(column - 1, 26)
        letters = chr(65 + rest) + letters
    return f"{letters}{row}"


# ---- work

def invoice(document):
    book = Book(document, 0x0F766E, "Invoice")
    book.look("Company", size=18, color=book.accent)
    book.look("Kind", size=18, color=GREY, align="right")
    book.look("Fact", align="right")
    book.look("Fact Date", "Fact", number=DATE)
    book.look("Quantity", "Text", align="right", number="#,##0.##")
    book.look("Rate", number="0.##%", align="right")
    book.look("Sum", number=MONEY)
    book.look("Total Label", "Total", align="left")
    book.look("Strong", bold=True)
    s = book.sheet("Invoice", (8.4, 2.6, 3.0, 3.6), first=True)
    s.height(1, 1.1)
    s.put("A1", "Company Name", "Company"), s.put("D1", "Invoice", "Kind")
    s.put("A2", "Street and number, postcode and city", "Small"), s.put("A3", "office@example.com  ·  VAT number 000000000", "Small")
    s.put("A5", "Bill to", "Label"), s.put("A6", "Customer’s name", "Strong"), s.put("A7", "Street and number"), s.put("A8", "Postcode and city")
    for row, label, value, style in ((5, "Invoice number", "2027-001", "Fact"), (6, "Date", datetime.date(2027, 5, 3), "Fact Date"), (7, "Days to pay", 30, "Fact"),
                                     (8, "Due", "=D6+D7", "Fact Date"), (9, "Currency", "EUR", "Fact")):
        s.put(f"C{row}", label, "Label"), s.put(f"D{row}", value, style)
    s.row(0, 11, ("Description", "Quantity", "Price", "Amount"), ("Heading", "Heading Right", "Heading Right", "Heading Right"))
    items = (("Design of the poster and the programme", 12, 45), ("Illustrations", 4, 120), ("Printing, 500 copies", 1, 310))
    for i in range(12):
        row = 12 + i
        s.row(0, row, (*(items[i] if i < len(items) else ("", "", "")), f'=IF(COUNT(B{row}:C{row})=2;ROUND(B{row}*C{row};2);"")'), ("Text", "Quantity", "Amount", "Amount"))
    s.put("C25", "Subtotal", "Label"), s.put("D25", "=SUM(D12:D23)", "Sum")
    s.put("B26", 0.2, "Rate"), s.put("C26", "VAT", "Label"), s.put("D26", "=ROUND(D25*B26;2)", "Sum")
    s.height(27, 0.9)
    s.put("C27", '="Total "&D9', "Total Label"), s.put("D27", "=D25+D26", "Total")
    s.put("A29", "How to pay", "Label"), s.put("A30", "IBAN IT00 X000 0000 0000 0000 0000 000"), s.put("A31", '="Please give the number "&D5&" with the payment."')
    s.put("A33", "Thank you!", "Small")
    book.show(s)


def project_plan(document):
    book = Book(document, 0x4F46E5, "Project Plan")
    book.look("Phase", bold=True, fill=PALE)
    book.look("Phase Date", "Phase", number="D MMM", align="center")
    book.look("Phase Days", "Phase", number=WHOLE, align="center")
    book.look("Phase Percent", "Phase", number=PERCENT, align="center")
    book.look("Task", indent=0.35)
    book.look("Day", number="D MMM", align="center")
    book.look("Days", number="0", align="center")
    book.look("Percent", number=PERCENT, align="center")
    book.look("Percent Left", "Percent", align="left", bold=True)
    book.look("Start", number=DATE, align="left", bold=True)
    book.look("Week", size=7.5, color=GREY, number="D MMM", align="center", under=line(book.accent, 1))
    book.look("This Week", "Week", bold=True, color=0xFFFFFF, fill=0xDB2777)
    grid = line(0xEEF0F3)
    book.look("Time", box=grid)
    book.look("Bar", "Time", fill=0xC7D2FE)
    book.look("Bar Done", "Time", fill=book.accent)
    book.look("Bar Phase", "Time", fill=0x9CA3AF)
    weeks = 22
    s = book.sheet("Plan", (6.4, 2.4, 1.7, 1.3, 1.7, 1.4) + (1.15,) * weeks, first=True, landscape=True)
    s.height(1, 1.1)
    s.put("A1", "Project Name", "Title")
    s.put("A2", "Starts on", "Label"), s.put("B2", datetime.date(2027, 5, 3), "Start"), s.put("A3", "Done so far", "Label"), s.put("B3", "=IFERROR(SUMPRODUCT((B6:B34<>\"\")*D6:D34*F6:F34)/SUMPRODUCT((B6:B34<>\"\")*D6:D34);0)", "Percent Left")
    s.row(0, 5, ("Task", "Who", "Start", "Days", "End", "Done"), ("Heading", "Heading") + ("Heading Center",) * 4)
    first = name(6, 5)
    s.put(first, "=B2-WEEKDAY(B2;2)+1", "Week")
    for week in range(1, weeks):
        s.put(name(6 + week, 5), f"={name(5 + week, 5)}+7", "Week")
    plan = (("Prepare", (("Agree on the goals", "Ada", 0, 5, 1), ("Ask for quotes", "Ben", 5, 10, 1), ("Choose the supplier", "Ada", 15, 5, 0.5))),
            ("Make", (("First version", "Chiara", 20, 20, 0.2), ("Try it with ten people", "Deniz", 40, 10, 0), ("Second version", "Chiara", 50, 15, 0))),
            ("Launch", (("Write to everybody", "Ben", 60, 5, 0), ("Opening day", "Ada", 68, 1, 0))))
    row = 6
    for phase, tasks in plan:
        a, b = row + 1, row + len(tasks)
        s.row(0, row, (phase, "", f"=MIN(C{a}:C{b})", f"=E{row}-C{row}+1", f"=MAX(E{a}:E{b})", f"=SUMPRODUCT(D{a}:D{b}*F{a}:F{b})/SUM(D{a}:D{b})"),
              ("Phase", "Phase", "Phase Date", "Phase Days", "Phase Date", "Phase Percent"))
        for i, (task, who, start, days, done) in enumerate(tasks):
            at = row + 1 + i
            s.row(0, at, (task, who, f"=WORKDAY(B$2-1;{start * 5 // 7 + 1})", max(1, days * 5 // 7), f'=IF(C{at}="";"";WORKDAY(C{at}-1;D{at}))', done), ("Task", "Default", "Day", "Days", "Day", "Percent"))
        row += len(tasks) + 1
    for at in range(row, 35):
        s.row(0, at, ("", "", "", "", f'=IF(OR(C{at}="";D{at}="");"";WORKDAY(C{at}-1;D{at}))', ""), ("Task", "Default", "Day", "Days", "Day", "Percent"))
    chart = f"{name(6, 6)}:{name(5 + weeks, 34)}"
    s.put(chart, None, "Time")
    here, begins, ends, done = "G$5", "$C6", "$E6", "$F6"
    inside = f'AND(ISNUMBER({begins});ISNUMBER({ends});{here}<={ends};{here}+6>={begins})'
    s.when(chart, (f'AND({inside};$B6="")', "Bar Phase"), (f"AND({inside};{done}>0;{here}<={begins}+({ends}-{begins}+1)*{done}-1)", "Bar Done"), (inside, "Bar"))
    s.when(f"{first}:{name(5 + weeks, 5)}", ("AND(G5<=TODAY();G5+6>=TODAY())", "This Week"))
    s.freeze(1, 5)
    book.show(s)


# ---- home

def budget(document):
    book = Book(document, 0x15803D, "Monthly Budget")
    book.look("Month", size=11, color=GREY, number="MMMM YYYY", align="left")
    book.look("Tile", size=9, color=GREY, fill=PALE, align="left", indent=0.3)
    book.look("Tile Value", size=16, color=INK, fill=PALE, number=MONEY, align="left", indent=0.3)
    book.look("Tile Good", "Tile Value", color=book.accent)
    book.look("Tile Bad", "Tile Value", color=0xB91C1C)
    book.look("Better", "Amount", color=book.accent)
    book.look("Worse", "Amount", color=0xB91C1C)
    s = book.sheet("Budget", (4.8, 2.8, 2.6, 2.6, 2.6, 0.8, 3.4, 3.4, 3.4), first=True, landscape=True)
    s.height(1, 1.1)
    s.put("A1", "Monthly Budget", "Title"), s.put("A2", datetime.date(2027, 5, 1), "Month")
    s.row(0, 4, ("Coming in", "", "Planned", "Actual", "Difference"), ("Heading", "Heading", "Heading Right", "Heading Right", "Heading Right"))
    for i, (what, planned, actual) in enumerate((("Salary", 2150, 2150), ("Side work", 200, 260), ("", "", ""))):
        s.row(0, 5 + i, (what, "", planned, actual, f'=IF(C{5 + i}&D{5 + i}="";"";D{5 + i}-C{5 + i})'), ("Text", "Text", "Amount", "Amount", "Amount"))
    s.row(0, 8, ("Total", "", "=SUM(C5:C7)", "=SUM(D5:D7)", "=D8-C8"), "Total")
    s.row(0, 10, ("Going out", "Kind", "Planned", "Actual", "Difference"), ("Heading", "Heading", "Heading Right", "Heading Right", "Heading Right"))
    spent = (("Rent", "Home", 780, 780), ("Electricity and gas", "Home", 95, 88.4), ("Internet and phone", "Home", 45, 45), ("Groceries", "Food", 320, 341.75), ("Eating out", "Food", 90, 112),
             ("Train pass", "Transport", 59, 59), ("Bicycle", "Transport", 20, 0), ("Doctor and pharmacy", "Health", 40, 23.5), ("Gym", "Health", 35, 35), ("Books and films", "Fun", 40, 27.9),
             ("Weekend away", "Fun", 150, 164), ("Gifts", "Fun", 30, 0), ("Savings", "Savings", 300, 300))
    last = 30
    for row in range(11, last + 1):
        what = spent[row - 11] if row - 11 < len(spent) else ("", "", "", "")
        s.row(0, row, (*what, f'=IF(C{row}&D{row}="";"";C{row}-D{row})'), ("Text", "Text", "Amount", "Amount", "Amount"))
    s.row(0, last + 1, ("Total", "", f"=SUM(C11:C{last})", f"=SUM(D11:D{last})", f"=C{last + 1}-D{last + 1}"), "Total")
    for first in (5, 11):
        s.when(f"E{first}:E{7 if first == 5 else last}", (f"AND(ISNUMBER(E{first});E{first}<0)", "Worse"), (f"AND(ISNUMBER(E{first});E{first}>0)", "Better"))
    for column, label, value in ((6, "Came in", "=D8"), (7, "Went out", f"=D{last + 1}"), (8, "Left over", f"=D8-D{last + 1}")):
        s.put(name(column, 1), label, "Tile"), s.put(name(column, 2), value, "Tile Value")
    s.height(2, 1.0)
    s.when("I2", ("I2<0", "Tile Bad"), ("I2>0", "Tile Good"))
    s.row(6, 4, ("Kind", "Planned", "Actual"), ("Heading", "Heading Right", "Heading Right"))
    kinds = ("Home", "Food", "Transport", "Health", "Fun", "Savings")
    for i, kind in enumerate(kinds):
        s.row(6, 5 + i, (kind, f"=SUMIF(B$11:B${last};G{5 + i};C$11:C${last})", f"=SUMIF(B$11:B${last};G{5 + i};D$11:D${last})"), ("Text", "Amount", "Amount"))
    s.choose(f"B11:B{last}", "$G$5:$G$10")
    left = 4.8 + 2.8 + 2.6 * 3 + 0.8
    s.chart("Spending", (left, 7.6, 10.2, 6.2), ("G4:G10", "I4:I10"), "DonutDiagram", (0x15803D, 0xF59E0B, 0x0EA5E9, 0xEF4444, 0x8B5CF6, 0x14B8A6))
    s.chart("Planned and actual", (left, 13.9, 10.2, 6.0), ("G4:I10",), "BarDiagram", (0xBBF7D0, 0x15803D))
    book.show(s, "C5")


def calendar(document):
    book = Book(document, 0xC2410C, "Year Calendar")
    book.look("Year", size=30, color=book.accent, align="left", number=WHOLE)
    book.look("Month Name", size=12, bold=True, color=book.accent, number="MMMM", align="left", indent=0.1)
    book.look("Weekday", size=7.5, color=GREY, number="NN", align="center")
    book.look("Day", size=9.5, number="D", align="center")
    book.look("Weekend", "Day", color=0x9CA3AF)
    book.look("Today", "Day", bold=True, color=0xFFFFFF, fill=book.accent)
    book.look("Marked", "Day", bold=True, color=book.accent, fill=0xFFEDD5)
    dates = "$Dates.$A$4:$A$120"
    s = book.sheet("Calendar", ((0.8,) * 7 + (0.55,)) * 3, first=True)
    d = book.sheet("Dates", (4.2, 9))
    document.NamedRanges.addNewByName("FirstDay", '=IF($Dates.$B$1="Sunday";1;2)', uno.createUnoStruct("com.sun.star.table.CellAddress"), 0)
    s.height(1, 1.6)
    s.merge("A1:G1"), s.put("A1", 2027, "Year")
    for month in range(12):
        left, top = month % 3 * 8, 3 + month // 3 * 9
        begins = f"DATE($A$1;{month + 1};1)"
        s.merge(f"{name(left, top)}:{name(left + 6, top)}")
        s.height(top, 0.8)
        s.put(name(left, top), f"={begins}", "Month Name")
        for day in range(7):
            s.put(name(left + day, top + 1), f"=DATE(2023;1;{1 + day})+FirstDay-1", "Weekday")
        for cell in range(42):
            shown = f"{begins}-WEEKDAY({begins};FirstDay)+{cell + 1}"
            s.put(name(left + cell % 7, top + 2 + cell // 7), f'=IF(MONTH({shown})={month + 1};{shown};"")', "Day")
        area, here = f"{name(left, top + 2)}:{name(left + 6, top + 7)}", name(left, top + 2)
        s.when(area, (f"{here}=TODAY()", "Today"), (f"AND(ISNUMBER({here});COUNTIF({dates};{here})>0)", "Marked"), (f"AND(ISNUMBER({here});WEEKDAY({here};2)>5)", "Weekend"))
    d.put("A1", "Weeks begin on", "Label"), d.put("B1", "Monday"), d.choose("B1", '"Monday";"Sunday"')
    d.row(0, 3, ("Date", "Shown on the calendar"), "Heading")
    marked = ((datetime.date(2027, 1, 1), "New Year"), (datetime.date(2027, 5, 1), "Labour Day"), (datetime.date(2027, 8, 9), "First day of the holidays"), (datetime.date(2027, 12, 25), "Christmas"))
    for row in range(4, 41):
        day, what = marked[row - 4] if row - 4 < len(marked) else ("", "")
        d.row(0, row, (day, what), ("Date", "Text"))
    d.freeze(0, 3)
    book.show(s)


# ---- school

def timetable(document):
    book = Book(document, 0x7C3AED, "Timetable")
    colors = (0xDDD6FE, 0xBFDBFE, 0xBBF7D0, 0xFEF08A, 0xFED7AA, 0xFECACA, 0xFBCFE8, 0xA5F3FC, 0xE5E7EB, 0xD9F99D)
    white = line(0xFFFFFF, 2)
    book.look("Weekday", bold=True, color=book.accent, align="center", under=line(book.accent, 1))
    book.look("Time", size=9, color=GREY, number="HH:MM", align="right")
    book.look("Lesson", bold=True, align="center", fill=0xFAFAFA, box=white, wrap=True)
    book.look("Break", size=9, color=GREY, align="center")
    for i, color in enumerate(colors):
        book.look(f"Subject {i + 1}", "Lesson", fill=color)
    s = book.sheet("Timetable", (1.8, 1.8) + (4.2,) * 5, first=True, landscape=True)
    t = book.sheet("Subjects", (5.5, 5.5, 3))
    s.height(1, 1.1)
    s.put("A1", "Timetable", "Title"), s.put("A2", "Class 3B, spring term", "Small")
    s.row(0, 4, ("From", "To"), ("Heading Right", "Heading Right"))
    for day in range(5):
        s.put(name(2 + day, 4), f"=DATE(2023;1;{2 + day})", book.look("Weekday", number="NNN"))
    hours = (("08:15", "09:05", ("Maths", "English", "Physics", "Maths", "History")), ("09:10", "10:00", ("Maths", "Biology", "Physics", "Spanish", "English")),
             ("10:00", "10:20", None), ("10:20", "11:10", ("History", "Spanish", "Maths", "Geography", "Art")), ("11:15", "12:05", ("English", "Geography", "Maths", "Biology", "Art")),
             ("12:05", "13:00", None), ("13:00", "13:50", ("Sport", "History", "Music", "English", "")), ("13:55", "14:45", ("Sport", "", "Music", "", "")), ("14:50", "15:40", ("", "", "", "", "")))
    row = 5
    for begins, ends, lessons in hours:
        for column, clock in enumerate((begins, ends)):
            hour, minute = clock.split(":")
            s.put(name(column, row), f"=TIME({int(hour)};{int(minute)};0)", "Time")
        if lessons is None:
            s.merge(f"C{row}:G{row}"), s.put(f"C{row}", "Break" if begins < "12" else "Lunch", "Break"), s.height(row, 0.7)
        else:
            s.height(row, 1.35), s.row(2, row, lessons, "Lesson")
        row += 1
    s.when(f"C5:G{row - 1}", *((f'AND(C5<>"";C5=$Subjects.$A${4 + i})', f"Subject {i + 1}") for i in range(len(colors))))
    for begins, end in ((5, 6), (8, 9), (11, 13)):
        s.choose(f"C{begins}:G{end}", "$Subjects.$A$4:$A$13")
    t.put("A1", "Subjects", "Title"), t.height(1, 1.1)
    t.row(0, 3, ("Subject", "Teacher", "Room"), "Heading")
    subjects = (("Maths", "Ms Conti", "12"), ("English", "Mr Hall", "4"), ("Biology", "Ms Ferri", "Lab 1"), ("Physics", "Mr Osei", "Lab 2"), ("History", "Ms Klein", "7"), ("Geography", "Ms Klein", "7"),
                ("Spanish", "Mr Vega", "5"), ("Art", "Ms Moreau", "Studio"), ("Music", "Mr Lind", "Hall"), ("Sport", "Ms Rossi", "Gym"))
    for i, subject in enumerate(subjects):
        t.row(0, 4 + i, subject, "Text")
        t.put(f"A{4 + i}", None, f"Subject {i + 1}")
    book.show(s, "C5")


def gradebook(document):
    book = Book(document, 0x0369A1, "Gradebook")
    book.look("Work", size=9, bold=True, color=book.accent, align="center", wrap=True)
    book.look("Points", size=9, color=GREY, align="center", number="0")
    book.look("Weight", size=9, color=GREY, align="center", number="0", under=line(book.accent, 1))
    book.look("Under", size=9, color=GREY, under=line(book.accent, 1))
    book.look("Mark", "Text", align="center", number="0.#")
    book.look("Average", "Text", align="center", bold=True, number="0.0%")
    book.look("Low", "Average", color=0xB91C1C, fill=0xFEE2E2)
    book.look("High", "Average", color=0x15803D, fill=0xDCFCE7)
    book.look("Missing", "Mark", fill=0xFEF9C3)
    book.look("Class", size=9, color=GREY)
    book.look("Class Mark", "Class", align="center", number="0.0")
    book.look("Class Average", "Class", align="center", number="0.0%")
    works = (("Quiz 1", 20, 10), ("Essay", 30, 20), ("Quiz 2", 20, 10), ("Project", 50, 25), ("Test", 100, 35), ("", "", ""), ("", "", ""), ("", "", ""))
    s = book.sheet("Grades", (5.6, 2.2) + (1.9,) * len(works), first=True, landscape=True)
    s.height(1, 1.1), s.height(4, 0.9)
    s.put("A1", "Class 3B", "Title"), s.put("A2", "Mathematics, spring term", "Small")
    s.put("A4", "Student", book.look("Head", "Work", align="left")), s.put("B4", "Average", "Work"), s.put("A5", "Points at most", "Label"), s.put("A6", "Weight", "Under"), s.put("B6", None, "Under")
    first, last = 7, 31
    end = name(1 + len(works), 1)[:-1]
    for i, (work, points, weight) in enumerate(works):
        s.row(2 + i, 4, (work,), "Work"), s.row(2 + i, 5, (points,), "Points"), s.row(2 + i, 6, (weight,), "Weight")
    marks = (("Amara Diallo", 18, 27, 17, 46, 91), ("Beatrice Conti", 15, 24, 16, 41, 78), ("Caspar Lind", 9, 17, 11, 30, 44), ("Dilan Kaya", 14, "", 15, 38, 71), ("Elsa Moreau", 19, 28, 20, 48, 96),
             ("Farid Haddad", 12, 21, 13, 35, 62), ("Greta Weiss", 16, 25, 18, 44, 83), ("Hugo Martins", 11, 19, 9, 29, 52))
    for row in range(first, last + 1):
        who = marks[row - first] if row - first < len(marks) else ("",) * 6
        got, most, weight = f"C{row}:{end}{row}", f"C$5:{end}$5", f"C$6:{end}$6"
        taken = f'({got}<>"")*({most}<>"")'
        s.put(f"A{row}", who[0], "Text")
        s.put(f"B{row}", f'=IF(COUNT({got})=0;"";SUMPRODUCT({taken}*N(+{got})*{weight}/IF({most}="";1;{most}))/SUMPRODUCT({taken}*{weight}))', "Average")
        s.row(2, row, [*who[1:], *("",) * (len(works) - 5)], "Mark")
    s.when(f"B{first}:B{last}", (f"AND(ISNUMBER(B{first});B{first}<0.5)", "Low"), (f"AND(ISNUMBER(B{first});B{first}>=0.85)", "High"))
    s.when(f"C{first}:{end}{last}", (f'AND($A{first}<>"";C$4<>"";C{first}="")', "Missing"))
    for offset, (label, function) in enumerate((("Class average", "AVERAGE"), ("Highest", "MAX"), ("Lowest", "MIN"))):
        row = last + 2 + offset
        s.put(f"A{row}", label, "Class")
        for column in range(1, 2 + len(works)):
            letter = name(column, 1)[:-1]
            s.put(f"{letter}{row}", f'=IF(COUNT({letter}{first}:{letter}{last})=0;"";{function}({letter}{first}:{letter}{last}))', "Class Average" if column == 1 else "Class Mark")
    s.freeze(2, 6)
    book.show(s, "A7")


ALL = {"invoice": invoice, "project-plan": project_plan, "budget": budget, "calendar": calendar, "timetable": timetable, "gradebook": gradebook}

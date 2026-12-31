// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
#include "app/DocumentSession.h"

using namespace Bench;

// engine/scripts/calc.mjs, rules.mjs, borders.mjs, pages.mjs, scenarios.mjs and math.mjs, on a LibreOffice.
class TestCalc : public QObject
{
    Q_OBJECT

private:
    std::unique_ptr<OfficeDocument> m_document;
    // `arguments` as they are written in a script, with ' around the texts.
    QJsonValue call(const char *name, QByteArray arguments = "{}") { return script(*m_document, name, QJsonDocument::fromJson(arguments.replace('\'', '"')).object()); }
    void go(const QString &place) { script(*m_document, "calc.goTo", {{QStringLiteral("text"), place}}); }
    // From a cell down.
    void put(const QString &place, const QStringList &column)
    {
        go(place);
        for (const QString &text : column) {
            type(*m_document, text);
            press(*m_document, QStringLiteral("Return"));
        }
    }
    QString total(const QString &place, const char *name = "SUM")
    {
        go(place);
        return call("calc.status", QByteArray("{'functions':['") + name + "']}")[QLatin1String(name)][u"text"].toString();
    }

private Q_SLOTS:
    void initTestCase() { QStandardPaths::setTestModeEnabled(true); }
    void init()
    {
        m_document = document(OfficeDocument::Spreadsheet);
        QVERIFY(m_document);
    }

    void totalsAreWrittenAsTheCells()
    {
        put(QStringLiteral("B1"), {QStringLiteral("Price"), QStringLiteral("1200"), QStringLiteral("300.5"), QStringLiteral("words")});
        QCOMPARE(total(QStringLiteral("B2:B4")), QStringLiteral("1500.5"));
        QCOMPARE(total(QStringLiteral("B2:B4"), "COUNT"), QStringLiteral("3"));
        go(QStringLiteral("B2:B4"));
        QVERIFY(call("calc.setFormat", "{'title':'Format','code':'#,##0.00'}").toBool());
        QCOMPARE(total(QStringLiteral("B1:B4")), QStringLiteral("1,500.50"));
    }

    void colorsAreNotAChange()
    {
        QSignalSpy modified(m_document.get(), &OfficeDocument::modifiedChanged);
        for (const char *colors : {"{'dark':true,'sheet':'#1e1c26','lines':'#2a2833'}", "{'dark':false,'sheet':'#f8fafd','lines':'#dddddd'}"}) call("calc.setColors", colors);
        QVERIFY(!modified.wait(300));
        QCOMPARE(m_document->modified(), false);
    }

    void formats()
    {
        put(QStringLiteral("A1"), {QStringLiteral("-1234.5")});
        go(QStringLiteral("A1"));
        QCOMPARE(call("calc.cells")[u"format"][u"kind"].toString(), QStringLiteral("general"));
        call("calc.setFormat", "{'title':'Format','kind':'number'}");
        call("calc.setFormat", "{'title':'Format','change':{'decimals':1,'red':true}}");
        const QJsonValue format = call("calc.cells")[u"format"];
        QCOMPARE(format[u"kind"].toString(), QStringLiteral("number"));
        QCOMPARE(format[u"decimals"].toInt(), 1);
        QCOMPARE(format[u"thousands"].toBool(), true);
        QCOMPARE(format[u"red"].toBool(), true);
        QCOMPARE(format[u"example"].toString(), QStringLiteral("-1,234.5"));
        QVERIFY(!call("calc.setFormat", "{'title':'Format','code':'[nothing'}").toBool());
        m_document->run(QStringLiteral("Undo"));
        QCOMPARE(call("calc.cells")[u"format"][u"decimals"].toInt(), 2);
    }

    void namesAndPlaces()
    {
        put(QStringLiteral("A1"), {QStringLiteral("2"), QStringLiteral("3")});
        go(QStringLiteral("A1:A2"));
        QCOMPARE(call("calc.goTo", "{'text':'Paid'}").toString(), QStringLiteral("named"));
        QCOMPARE(call("calc.names")[0][u"name"].toString(), QStringLiteral("Paid"));
        QCOMPARE(call("calc.goTo", "{'text':'C5'}").toString(), QStringLiteral("went"));
        QCOMPARE(call("calc.goTo", "{'text':'no name'}").toString(), QString());
        QCOMPARE(total(QStringLiteral("Paid")), QStringLiteral("5"));
    }

    void sheets()
    {
        const auto names = [this] {
            QStringList names;
            for (const QJsonValue sheet : call("calc.sheets").toArray()) names << sheet[u"name"].toString() + (sheet[u"shown"].toBool() ? QString() : QStringLiteral("-"));
            return names.join(u'|');
        };
        call("calc.addSheet", "{'at':1,'name':'Sheet','title':'New'}");
        call("calc.addSheet", "{'at':2,'name':'Sheet','title':'New'}");
        QCOMPARE(names(), QStringLiteral("Sheet1|Sheet 2|Sheet 3"));
        QVERIFY(call("calc.renameSheet", "{'at':0,'name':'Budget','title':'Rename'}").toBool());
        QVERIFY(!call("calc.renameSheet", "{'at':1,'name':'Budget','title':'Rename'}").toBool());
        call("calc.moveSheets", "{'sheets':[0],'to':1,'title':'Move'}");
        QCOMPARE(names(), QStringLiteral("Sheet 2|Budget|Sheet 3"));
        call("calc.moveSheets", "{'sheets':[1],'to':0,'title':'Move'}");
        QCOMPARE(names(), QStringLiteral("Budget|Sheet 2|Sheet 3"));
        call("calc.moveSheets", "{'sheets':[0],'to':2,'title':'Move'}");
        QCOMPARE(names(), QStringLiteral("Sheet 2|Sheet 3|Budget"));
        call("calc.moveSheets", "{'sheets':[1,2],'to':0,'title':'Move'}");
        QCOMPARE(names(), QStringLiteral("Sheet 3|Budget|Sheet 2"));
        call("calc.copySheets", "{'sheets':[1],'title':'Copy'}");
        QCOMPARE(names(), QStringLiteral("Sheet 3|Budget|Budget 2|Sheet 2"));
        call("calc.showSheets", "{'sheets':[0],'shown':false,'title':'Hide'}");
        call("calc.removeSheets", "{'sheets':[2],'title':'Delete'}");
        QCOMPARE(names(), QStringLiteral("Sheet 3-|Budget|Sheet 2"));
        call("calc.colorSheets", "{'sheets':[1],'color':'#118a63','title':'Color'}");
        QCOMPARE(call("calc.sheets")[1][u"color"].toString(), QStringLiteral("#118a63"));
        for (int i = 0; i < 3; ++i) m_document->run(QStringLiteral("Undo"));
        QCOMPARE(names(), QStringLiteral("Sheet 3|Budget|Budget 2|Sheet 2"));
    }

    void rules()
    {
        put(QStringLiteral("A1"), {QStringLiteral("1"), QStringLiteral("5"), QStringLiteral("9")});
        go(QStringLiteral("A1:A3"));
        QVERIFY(call("rules.setRule", "{'cells':'A1:A3','title':'Rule','rule':{'kind':'value','operator':3,'first':'4','style':'Good'}}").toBool());
        const QJsonArray rules = call("rules.rules").toArray();
        QCOMPARE(rules.size(), 1);
        QCOMPARE(rules[0][u"cells"].toString(), QStringLiteral("A1:A3"));
        QCOMPARE(rules[0][u"style"].toString(), QStringLiteral("Good"));
        QCOMPARE(rules[0][u"here"].toBool(), true);
        QVERIFY(!call("rules.setRule", "{'cells':'nowhere','title':'Rule','rule':{'kind':'value','operator':3,'first':'4','style':'Good'}}").toBool());
        script(*m_document, "rules.removeRule", {{QStringLiteral("format"), rules[0][u"format"]}, {QStringLiteral("entry"), rules[0][u"entry"]}, {QStringLiteral("title"), QStringLiteral("Delete")}});
        QCOMPARE(call("rules.rules").toArray().size(), 0);
        m_document->run(QStringLiteral("Undo"));
        QCOMPARE(call("rules.rules").toArray().size(), 1);
    }

    void pages()
    {
        go(QStringLiteral("A1:B4"));
        call("pages.setPrinted", "{'how':'these','title':'Print Area'}");
        call("pages.repeat", "{'rows':true,'on':true,'title':'Rows'}");
        call("pages.setPage", "{'title':'Page','values':{'ScaleToPagesX':1,'ScaleToPagesY':0,'PrintGrid':true}}");
        const QJsonValue page = call("pages.page");
        QCOMPARE(page[u"printed"][0].toString(), QStringLiteral("A1:B4"));
        QCOMPARE(page[u"rows"].toBool(), true);
        QCOMPARE(page[u"wide"].toInt(), 1);
        QCOMPARE(page[u"grid"].toBool(), true);
    }

    void pageBreaks()
    {
        put(QStringLiteral("A1"), {QStringLiteral("1"), QStringLiteral("2"), QStringLiteral("3"), QStringLiteral("4")});
        QCOMPARE(call("pages.breaks")[u"pages"].toArray().size(), 1);
        call("pages.moveBreak", "{'rows':true,'from':0,'to':2,'title':'Break'}");
        QCOMPARE(call("pages.breaks")[u"pages"][1][u"y"].toInt(), 2);
        QCOMPARE(call("pages.breaks")[u"rows"][0][u"manual"].toBool(), true);
        call("pages.moveBreak", "{'rows':true,'from':2,'to':3,'title':'Break'}");
        QCOMPARE(call("pages.breaks")[u"pages"][1][u"y"].toInt(), 3);
        call("pages.moveBreak", "{'rows':true,'from':3,'to':-1,'title':'Break'}");
        QCOMPARE(call("pages.breaks")[u"pages"].toArray().size(), 1);
    }

    void borders()
    {
        go(QStringLiteral("B2:C3"));
        call("borders.setBorders", "{'lines':['top','bottom','left','right'],'line':{'style':0,'width':35,'color':'#118a63'},'title':'Borders'}");
        QCOMPARE(call("borders.borders")[u"top"][u"color"].toString(), QStringLiteral("#118a63"));
        QCOMPARE(call("borders.borders")[u"top"][u"width"].toInt(), 35);
        QVERIFY(call("borders.borders")[u"across"].isNull());
        call("borders.setBorders", "{'lines':['top'],'line':null,'title':'Borders'}");
        QVERIFY(call("borders.borders")[u"top"].isNull());
        QVERIFY(!call("borders.borders")[u"bottom"].isNull());
        m_document->run(QStringLiteral("Undo"));
        QTRY_COMPARE(call("borders.borders")[u"top"][u"width"].toInt(), 35);
        call("borders.setBorders", "{'lines':['falling'],'line':{'style':0,'width':35,'color':'#118a63'},'title':'Borders'}");
        QCOMPARE(call("borders.borders")[u"falling"][u"width"].toInt(), 35);
        m_document->run(QStringLiteral("Undo"));
        QTRY_VERIFY(call("borders.borders")[u"falling"].isNull());
    }

    void undoPutsEverythingBack()
    {
        put(QStringLiteral("A1"), {QStringLiteral("1.5"), QStringLiteral("=0.25"), QStringLiteral("words")});
        go(QStringLiteral("A2:A3"));
        call("calc.setCells", "{'title':'Right','values':{'HoriJustify':'RIGHT'}}");
        const auto all = [this] {
            go(QStringLiteral("A1:B3"));
            QJsonArray all;
            for (const char *one : {"calc.cells", "calc.sheets", "pages.page", "pages.breaks", "borders.borders", "rules.rules"}) all << call(one);
            return QString::fromUtf8(QJsonDocument(all).toJson(QJsonDocument::Compact));
        };
        const QString before = all();
        for (const auto &[name, arguments] : std::initializer_list<std::pair<const char *, const char *>>{
                 {"calc.setCells", "{'title':'Wrap','values':{'IsTextWrapped':true}}"}, {"calc.setCells", "{'title':'Left','values':{'HoriJustify':'LEFT','ParaIndent':500}}"},
                 {"calc.setCells", "{'title':'Turn','values':{'RotateAngle':4500}}"}, {"calc.setCells", "{'title':'Color','values':{'CellBackColor':255}}"},
                 {"calc.setFormat", "{'title':'Format','kind':'percent'}"}, {"calc.colorSheets", "{'title':'Color','sheets':[0],'color':'#118a63'}"},
                 {"pages.setPage", "{'title':'Page','values':{'IsLandscape':true,'LeftMargin':500,'ScaleToPagesX':1}}"}, {"pages.setPrinted", "{'title':'Print','how':'these'}"},
                 {"pages.repeat", "{'title':'Rows','rows':true,'on':true}"}, {"pages.moveBreak", "{'title':'Break','rows':true,'from':0,'to':2}"},
                 {"borders.setBorders", "{'title':'Borders','lines':['top','across','rising'],'line':{'style':0,'width':35,'color':'#118a63'}}"}}) {
            call(name, arguments);
            QVERIFY2(all() != before, arguments);
            m_document->run(QStringLiteral("Undo"));
            QVERIFY2(all() == before, arguments);
        }
    }

    void groupsFoldAndUnfold()
    {
        put(QStringLiteral("A1"), {QStringLiteral("1"), QStringLiteral("10"), QStringLiteral("100"), QStringLiteral("1000")});
        put(QStringLiteral("C1"), {QStringLiteral("=SUBTOTAL(109;A1:A4)")});
        go(QStringLiteral("2:3"));
        m_document->run(QStringLiteral("Group"));
        QCOMPARE(total(QStringLiteral("C1:C2")), QStringLiteral("1111"));
        call("calc.fold", "{'columns':false,'level':0,'number':0,'folded':true,'before':[{'level':0,'number':0,'folded':false}],'title':'Fold'}");
        QTRY_COMPARE(total(QStringLiteral("C1:C2")), QStringLiteral("1001"));
        m_document->run(QStringLiteral("Undo"));
        QTRY_COMPARE(total(QStringLiteral("C1:C2")), QStringLiteral("1111"));
        m_document->run(QStringLiteral("Redo"));
        QTRY_COMPARE(total(QStringLiteral("C1:C2")), QStringLiteral("1001"));
    }

    void scenarios()
    {
        put(QStringLiteral("A1"), {QStringLiteral("1"), QStringLiteral("2")});
        go(QStringLiteral("A1:A2"));
        QCOMPARE(call("scenarios.list")[u"ready"].toBool(), true);
        call("scenarios.add", "{'name':'Low','title':'Scenario'}");
        go(QStringLiteral("A1:A2"));
        call("scenarios.add", "{'name':'High','title':'Scenario'}");
        put(QStringLiteral("A1"), {QStringLiteral("50"), QStringLiteral("60")});
        call("scenarios.show", "{'name':'Low','title':'Scenario'}");
        QCOMPARE(total(QStringLiteral("A1:A2")), QStringLiteral("3"));
        call("scenarios.show", "{'name':'High','title':'Scenario'}");
        QCOMPARE(total(QStringLiteral("A1:A2")), QStringLiteral("110"));
        call("scenarios.remove", "{'name':'Low','title':'Scenario'}");
        QCOMPARE(call("scenarios.list")[u"scenarios"].toArray().size(), 1);
    }

    void formulasOnASheet()
    {
        go(QStringLiteral("B2"));
        call("math.insertFormula", "{'text':'a over b','title':'Formula'}");
        QCOMPARE(call("math.readFormula")[u"formula"].toString(), QStringLiteral("a over b"));
        call("math.setFormula", "{'text':'a over c','title':'Formula'}");
        QCOMPARE(call("math.readFormula")[u"formula"].toString(), QStringLiteral("a over c"));
        m_document->run(QStringLiteral("Undo"));
        QTRY_COMPARE(call("math.readFormula")[u"formula"].toString(), QStringLiteral("a over b"));
        // What is over the cells counts as much as what is in them.
        QVERIFY(call("calc.extent", "{'selected':false}")[3].toInt() >= 3);
    }

    void comments()
    {
        go(QStringLiteral("B2"));
        m_document->run(QStringLiteral("InsertAnnotation"), {{QStringLiteral("Text"), QStringLiteral("Ask them")}});
        QVERIFY(until([&] { return m_document->comments().size() == 1; }));
        const QJsonObject said = QJsonValue::fromVariant(m_document->comments().at(0)).toObject();
        QCOMPARE(said[u"text"].toString(), QStringLiteral("Ask them"));
        QCOMPARE(said[u"cellRange"].toString(), QStringLiteral("1 1 1 1"));
    }

    void writingInTheFormulaLine()
    {
        put(QStringLiteral("A1"), {QStringLiteral("House")});
        go(QStringLiteral("A1"));
        for (const auto &[what, where] : {std::pair("mousedown", "0;0"), std::pair("mouseup", "0;0"), std::pair("textselection", "5;5;0;0")})
            m_document->dialogEvent(QStringLiteral("-3"), {{QStringLiteral("id"), QStringLiteral("sc_input_window")}, {QStringLiteral("cmd"), QLatin1String(what)},
                                                           {QStringLiteral("type"), QStringLiteral("drawingarea")}, {QStringLiteral("data"), QLatin1String(where)}});
        QTRY_COMPARE(m_document->context(), QStringLiteral("EditCell"));
        type(*m_document, QStringLiteral("boat"));
        press(*m_document, QStringLiteral("Return"));
        go(QStringLiteral("A1"));
        QTRY_COMPARE(m_document->cell().value(QStringLiteral("formula")).toString(), QStringLiteral("Houseboat"));
    }

    // Writing the file puts what is typed in a cell into it.
    void autosaveWaitsForTheCell()
    {
        put(QStringLiteral("A1"), {QStringLiteral("House")});
        DocumentSession session;
        session.setDocument(m_document.get());
        session.setAutosaveInterval(1);
        type(*m_document, QStringLiteral("=SUM"));
        QTRY_COMPARE(m_document->context(), QStringLiteral("EditCell"));
        QSignalSpy autosaved(&session, &DocumentSession::autosavedChanged);
        QVERIFY(!autosaved.wait(4500));
        QCOMPARE(m_document->context(), QStringLiteral("EditCell"));
        press(*m_document, QStringLiteral("Escape"));
        QVERIFY(autosaved.wait(8000));
        QVERIFY(session.autosaved().isValid());
    }
};

QTEST_MAIN(TestCalc)
#include "test_calc.moc"

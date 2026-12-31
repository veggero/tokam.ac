// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"

#include <KLocalizedQmlContext>
#include <QImage>
#include <QQmlComponent>
#include <QQmlEngine>

using namespace Qt::StringLiterals;

// The slides of a presentation and what is on them: views/Impress/Slides.qml, engine/scripts/impress.mjs, background.mjs, objects.mjs and charts.mjs.
class TestImpress : public QObject
{
    Q_OBJECT

private:
    std::unique_ptr<QQmlEngine> m_engine;
    std::unique_ptr<OfficeDocument> m_document;
    std::unique_ptr<QObject> m_slides;

    QJsonValue call(const char *function, const QJsonObject &arguments = {}) { return Bench::script(*m_document, function, arguments); }
    QJsonObject look() { return call("objects.look").toObject(); }
    void set(const QJsonObject &values) { call("objects.set", {{u"values"_s, values}, {u"title"_s, u"Look"_s}}); }
    // One thing of every slide, as "a, b, c".
    QString all(const QString &what)
    {
        QStringList out;
        for (const QJsonValue &slide : call("impress.slides").toObject().value(u"slides"_s).toArray()) out << slide[what].toVariant().toString();
        return out.join(u", "_s);
    }
    template<typename... Given> void ask(const char *what, Given... given) { QVERIFY(QMetaObject::invokeMethod(m_slides.get(), what, QVariant::fromValue(given)...)); }
    // A presentation with slides called a, b, c…
    void make(int count)
    {
        for (int i = 1; i < count; ++i) {
            ask("add", QVariant());
            QTRY_COMPARE(m_document->parts(), i + 1);
        }
        for (int i = 0; i < count; ++i) call("impress.rename", {{u"slide"_s, i}, {u"name"_s, QString(QChar(u'a' + i))}, {u"title"_s, u"Rename"_s}});
        QCOMPARE(all(u"name"_s), QStringList({u"a"_s, u"b"_s, u"c"_s, u"d"_s, u"e"_s}).mid(0, count).join(u", "_s));
    }
    void undo() { m_document->run(u"Undo"_s); }
    void redo() { m_document->run(u"Redo"_s); }

    // A picture of 200 by 100 pixels.
    QTemporaryDir m_folder;
    QJsonObject picture()
    {
        const QString path = m_folder.filePath(u"picture.png"_s);
        QImage image(200, 100, QImage::Format_RGB32);
        image.fill(Qt::darkCyan);
        image.save(path);
        return {{u"FileName"_s, QUrl::fromLocalFile(path).toString()}};
    }

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        m_engine = std::make_unique<QQmlEngine>();
        KLocalization::setupLocalizedContext(m_engine.get());
    }
    void init() { open(OfficeDocument::Presentation); }
    void open(OfficeDocument::Kind kind)
    {
        m_slides.reset();
        m_document = Bench::document(kind);
        QVERIFY(m_document);
        QQmlComponent component(m_engine.get());
        component.setData("import Office as Office\nOffice.Slides {}", QUrl());
        m_slides.reset(component.createWithInitialProperties({{u"document"_s, QVariant::fromValue(m_document.get())}}));
        QVERIFY2(m_slides, qPrintable(component.errorString()));
    }
    void cleanup()
    {
        m_slides.reset();
        m_document.reset();
    }

    void slides()
    {
        make(4);
        // Two are moved to the end and are still the ones picked.
        ask("pick", 0, 0);
        ask("pick", 1, int(Qt::ShiftModifier));
        ask("place", QVariantList{0, 1}, 4);
        QTRY_COMPARE(all(u"name"_s), u"c, d, a, b"_s);
        QCOMPARE(m_slides->property("picked").value<QJSValue>().toVariant().toList(), QVariantList({2, 3}));
        ask("move", -1);
        QTRY_COMPARE(all(u"name"_s), u"c, a, b, d"_s);
        undo();
        QTRY_COMPARE(all(u"name"_s), u"c, d, a, b"_s);
        redo();
        QTRY_COMPARE(all(u"name"_s), u"c, a, b, d"_s);
        // Hidden and shown again, both in one step.
        ask("hide", true);
        QTRY_COMPARE(all(u"hidden"_s), u"false, true, true, false"_s);
        undo();
        QTRY_COMPARE(all(u"hidden"_s), u"false, false, false, false"_s);
        ask("remove");
        QTRY_COMPARE(all(u"name"_s), u"c, d"_s);
        undo();
        QTRY_COMPARE(all(u"name"_s), u"c, a, b, d"_s);
        ask("pick", 3, 0);
        ask("duplicate");
        QTRY_COMPARE(m_document->parts(), 5);
        QCOMPARE(m_document->part(), 4);
        // Not the last one there is.
        ask("pickAll");
        ask("remove");
        QTest::qWait(100);
        QCOMPARE(m_document->parts(), 5);
    }

    void layouts()
    {
        call("impress.layout", {{u"slides"_s, QJsonArray{0}}, {u"layout"_s, 1}, {u"title"_s, u"Layout"_s}});
        QCOMPARE(all(u"layout"_s), u"1"_s);
        QVERIFY(call("impress.outline").toArray().at(0)[u"body"].toBool());
        undo();
        QTRY_COMPARE(all(u"layout"_s), u"0"_s);
    }

    void outline()
    {
        call("impress.layout", {{u"slides"_s, QJsonArray{0}}, {u"layout"_s, 1}, {u"title"_s, u"Layout"_s}});
        call("impress.setTitle", {{u"slide"_s, 0}, {u"text"_s, u"Library"_s}, {u"title"_s, u"Text"_s}});
        const QJsonArray lines{QJsonObject{{u"text"_s, u"one"_s}, {u"level"_s, 0}}, QJsonObject{{u"text"_s, u"two"_s}, {u"level"_s, 1}}};
        call("impress.setLines", {{u"slide"_s, 0}, {u"lines"_s, lines}, {u"title"_s, u"Text"_s}});
        const auto now = [this] { return call("impress.outline").toArray().at(0).toObject(); };
        QCOMPARE(now()[u"title"].toString(), u"Library"_s);
        QCOMPARE(now()[u"lines"].toArray(), lines);
        QCOMPARE(all(u"title"_s), u"Library"_s);
        undo();
        QTRY_COMPARE(now()[u"lines"].toArray(), QJsonArray());
        redo();
        QTRY_COMPARE(now()[u"lines"].toArray(), lines);
    }

    void notes()
    {
        // To see them is no change.
        call("impress.openNotes");
        QVERIFY(!m_document->modified());
        const QJsonObject slide{{u"slide"_s, 0}};
        for (const QString &text : {u"Say this"_s, u"Say all this"_s}) call("impress.setNotes", {{u"slide"_s, 0}, {u"text"_s, text}, {u"title"_s, u"Notes"_s}});
        QCOMPARE(call("impress.notes", slide).toString(), u"Say all this"_s);
        undo();
        QTRY_COMPARE(call("impress.notes", slide).toString(), u"Say this"_s);
    }

    void backgroundAndFoot()
    {
        make(2);
        const QJsonArray both{0, 1};
        const auto fill = [&] { return call("background.look", {{u"slides"_s, both}}).toObject()[u"FillColor"].toInt(-1); };
        const int before = fill();
        // As a color is chosen it changes many times: one step.
        for (const int color : {0x112233, 0x445566}) call("background.set", {{u"slides"_s, both}, {u"values"_s, QJsonObject{{u"FillStyle"_s, u"SOLID"_s}, {u"FillColor"_s, color}}}, {u"title"_s, u"Background"_s}, {u"live"_s, true}});
        call("background.settle");
        QCOMPARE(fill(), 0x445566);
        undo();
        QTRY_COMPARE(fill(), before);

        const auto foot = [&] { return call("impress.foot", {{u"slides"_s, both}}).toObject(); };
        call("impress.setFoot", {{u"slides"_s, QJsonArray{1}}, {u"values"_s, QJsonObject{{u"IsFooterVisible"_s, true}, {u"FooterText"_s, u"Northgate"_s}}}, {u"title"_s, u"Footer"_s}});
        QVERIFY(foot()[u"FooterText"].isNull());
        call("impress.setFoot", {{u"values"_s, QJsonObject{{u"FooterText"_s, u"Northgate"_s}}}, {u"title"_s, u"Footer"_s}});
        QCOMPARE(foot()[u"FooterText"].toString(), u"Northgate"_s);
        undo();
        QTRY_VERIFY(foot()[u"FooterText"].isNull());
    }

    void masters()
    {
        const auto count = [this] { return int(call("impress.slides").toObject()[u"slides"].toArray().size()); };
        m_document->run(u"SlideMasterPage"_s);
        QTRY_VERIFY(m_slides->property("masters").toBool());
        QVERIFY(!m_slides->property("removable").toBool());
        ask("add", QVariant());
        QTRY_COMPARE(m_document->part(), 1);
        QTRY_VERIFY(m_slides->property("removable").toBool());
        ask("remove");
        QTRY_COMPARE(count(), 1);
        undo();
        QTRY_COMPARE(count(), 2);
        const QString name = call("impress.slides").toObject()[u"slides"][1][u"name"].toString();
        m_document->run(u"CloseMasterView"_s);
        QTRY_VERIFY(!m_slides->property("masters").toBool());
        call("impress.setMaster", {{u"slides"_s, QJsonArray{0}}, {u"name"_s, name}, {u"title"_s, u"Master"_s}});
        QCOMPARE(all(u"master"_s), name);
        QCOMPARE(call("impress.masters", {{u"width"_s, 60}}).toArray().size(), 2);
    }

    void comments()
    {
        call("impress.comment", {{u"text"_s, u"Shorter"_s}});
        QJsonArray now;
        QTRY_COMPARE((now = call("impress.comments").toArray()).size(), 1);
        QCOMPARE(now[0][u"text"].toString(), u"Shorter"_s);
        QCOMPARE(now[0][u"slide"].toInt(), 0);
        undo();
        QTRY_COMPARE(call("impress.comments").toArray().size(), 0);
    }

    // Undo in a text that has nothing more to undo goes on in the document.
    void undoWhileWriting()
    {
        make(2);
        ask("hide", true);
        QTRY_COMPARE(all(u"hidden"_s), u"false, true"_s);
        call("impress.setTitle", {{u"slide"_s, 1}, {u"text"_s, u"Title"_s}, {u"title"_s, u"Text"_s}});
        undo();
        QTRY_COMPARE(all(u"title"_s), u", "_s);
        Bench::press(*m_document, u"Tab"_s);
        Bench::press(*m_document, u"F2"_s);
        const QString before = call("impress.back", {{u"command"_s, u"Undo"_s}, {u"writing"_s, true}}).toString();
        QTest::qWait(100);
        call("impress.goOnBack", {{u"command"_s, u"Undo"_s}, {u"before"_s, before}});
        QTRY_COMPARE(all(u"hidden"_s), u"false, false"_s);
    }

    void pictures()
    {
        // In the middle, and no larger than fits.
        call("objects.insert", {{u"command"_s, u"InsertGraphic"_s}, {u"given"_s, picture()}, {u"title"_s, u"Picture"_s}});
        QJsonObject now = look();
        QCOMPARE(now[u"kind"].toString(), u"picture"_s);
        const double wide = call("impress.slides")[u"size"][u"width"].toDouble();
        const auto middle = [&] { return now[u"Place"][u"X"].toDouble() + now[u"Size"][u"Width"].toDouble() / 2; };
        QVERIFY2(qAbs(middle() - wide / 2) < 20, qPrintable(QString::number(middle())));
        QVERIFY(now[u"Size"][u"Width"].toDouble() <= wide * 0.8 + 1);

        const QJsonValue size = now[u"Size"];
        set({{u"AdjustLuminance"_s, 20}, {u"GraphicColorMode"_s, u"GREYS"_s}});
        set({{u"Size"_s, QJsonObject{{u"Width"_s, 4000}, {u"Height"_s, 4000}}}});
        QCOMPARE(look()[u"AdjustLuminance"].toInt(), 20);
        QCOMPARE(look()[u"Size"][u"Height"].toInt(), 4000);
        // As it was made: twice as wide as high.
        call("objects.resetPicture", {{u"title"_s, u"Reset"_s}});
        QCOMPARE(look()[u"AdjustLuminance"].toInt(), 0);
        QCOMPARE(look()[u"Size"][u"Height"].toInt(), 2000);
        undo();
        QTRY_COMPARE(look()[u"AdjustLuminance"].toInt(), 20);
        QCOMPARE(look()[u"Size"][u"Height"].toInt(), 4000);
        undo();
        undo();
        QTRY_COMPARE(look()[u"Size"], size);
        QCOMPARE(look()[u"AdjustLuminance"].toInt(), 0);

        call("objects.turn", {{u"by"_s, 90}, {u"title"_s, u"Rotate"_s}});
        QCOMPARE(look()[u"RotateAngle"].toInt(), 9000);
        undo();
        QTRY_COMPARE(look()[u"RotateAngle"].toInt(), 0);
        QCOMPARE(look()[u"Place"], now[u"Place"]);
    }

    // To paint another slide, or this one, lets go of nothing.
    void paintingKeepsWhatIsSelected()
    {
        make(2);
        call("objects.insert", {{u"command"_s, u"InsertGraphic"_s}, {u"given"_s, picture()}, {u"title"_s, u"Picture"_s}});
        for (const int slide : {0, 1}) {
            QVERIFY(Bench::ask(*m_document, {Protocol::PaintPart, slide, 0, 160, 90}).isArray());
            QCOMPARE(look()[u"kind"].toString(), u"picture"_s);
        }
    }

    void tablesFormulasAndLanguage()
    {
        call("objects.insert", {{u"command"_s, u"InsertTable"_s}, {u"given"_s, QJsonObject{{u"Columns"_s, 3}, {u"Rows"_s, 2}}}, {u"title"_s, u"Table"_s}});
        QCOMPARE(look()[u"kind"].toString(), u"table"_s);
        const auto style = [this] { return call("objects.tableStyle")[u"name"].toString(); };
        const QString before = style();
        const QJsonArray styles = call("objects.tableStyles").toArray();
        QVERIFY(styles.size() > 5);
        const QString other = styles[styles[0][u"name"].toString() == before ? 1 : 0][u"name"].toString();
        call("objects.setTableStyle", {{u"name"_s, other}, {u"title"_s, u"Style"_s}});
        QCOMPARE(style(), other);
        undo();
        QTRY_COMPARE(style(), before);

        const QString language = call("objects.language").toString();
        call("objects.setLanguage", {{u"language"_s, u"it-IT"_s}, {u"title"_s, u"Language"_s}});
        QCOMPARE(call("objects.language").toString(), u"it-IT"_s);
        undo();
        QTRY_COMPARE(call("objects.language").toString(), language);

        call("math.insertFormula", {{u"text"_s, u"a over b"_s}, {u"title"_s, u"Formula"_s}});
        QCOMPARE(call("objects.kind").toString(), u"formula"_s);
        call("math.setFormula", {{u"text"_s, u"a over {b + c}"_s}, {u"title"_s, u"Formula"_s}});
        QCOMPARE(call("math.readFormula")[u"formula"].toString(), u"a over {b + c}"_s);
        undo();
        QTRY_COMPARE(call("math.readFormula")[u"formula"].toString(), u"a over b"_s);
    }

    void charts_data()
    {
        QTest::addColumn<int>("kind");
        QTest::newRow("slide") << int(OfficeDocument::Presentation);
        QTest::newRow("text") << int(OfficeDocument::Text);
    }
    void charts()
    {
        QFETCH(int, kind);
        open(OfficeDocument::Kind(kind));
        if (kind == OfficeDocument::Text) m_document->run(u"InsertObjectChart"_s);
        else call("objects.insert", {{u"command"_s, u"InsertObjectChart"_s}, {u"title"_s, u"Chart"_s}});
        const auto chart = [this] { return call("charts.look").toObject(); };
        QTRY_COMPARE(chart()[u"kind"].toString(), u"chart"_s);
        QVERIFY(chart()[u"Own"].toBool());
        const QString before = chart()[u"Type"].toString();
        const auto change = [this](const QJsonObject &values) { call("charts.set", {{u"values"_s, values}, {u"title"_s, u"Chart"_s}}); };
        change({{u"Type"_s, u"pie"_s}});
        QCOMPARE(chart()[u"Type"].toString(), u"pie"_s);
        undo();
        QTRY_COMPARE(chart()[u"Type"].toString(), before);
        const QJsonObject data{{u"columns"_s, QJsonArray{u"Budget"_s}}, {u"rows"_s, QJsonArray{u"Roof"_s, u"Doors"_s}}, {u"values"_s, QJsonArray{QJsonArray{3}, QJsonArray{QJsonValue::Null}}}};
        const QJsonValue was = call("charts.data");
        change({{u"Data"_s, data}});
        QCOMPARE(call("charts.data").toObject(), data);
        undo();
        QTRY_COMPARE(call("charts.data"), was);
    }

    // A picture of a text has other names for the same.
    void picturesOfTexts()
    {
        open(OfficeDocument::Text);
        Bench::type(*m_document, u"Words"_s);
        m_document->run(u"InsertGraphic"_s, picture().toVariantMap());
        QTRY_COMPARE(look()[u"kind"].toString(), u"picture"_s);
        const QJsonObject before = look();
        set({{u"Size"_s, QJsonObject{{u"Width"_s, 5000}}}, {u"AdjustContrast"_s, 30}, {u"TextWrap"_s, u"LEFT"_s}, {u"MoveProtect"_s, true}});
        const QJsonObject now = look();
        QVERIFY(qAbs(now[u"Size"][u"Width"].toInt() - 5000) < 3);
        QCOMPARE(now[u"AdjustContrast"].toInt(), 30);
        QCOMPARE(now[u"TextWrap"].toString(), u"LEFT"_s);
        QVERIFY(now[u"MoveProtect"].toBool());
        // One step, and only one.
        undo();
        QTRY_COMPARE(look()[u"Size"], before[u"Size"]);
        for (const QString name : {u"AdjustContrast"_s, u"TextWrap"_s, u"MoveProtect"_s}) QCOMPARE(look()[name], before[name]);
        // Held to a character it is still the one selected.
        set({{u"AnchorType"_s, u"AS_CHARACTER"_s}});
        QTRY_COMPARE(look()[u"AnchorType"].toString(), u"AS_CHARACTER"_s);
    }
};

QTEST_MAIN(TestImpress)
#include "test_impress.moc"

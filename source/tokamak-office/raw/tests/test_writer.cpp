// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"

#include <QImage>
#include <QProcess>
#include <QRegularExpression>
#include <QTemporaryDir>

using namespace Bench;

// engine/scripts/writer.mjs, on a LibreOffice.
class TestWriter : public QObject
{
    Q_OBJECT

private:
    std::unique_ptr<OfficeDocument> m_document;
    QJsonValue call(const char *name, const QJsonObject &arguments = {}) { return script(*m_document, (QByteArray("writer.") + name).constData(), arguments); }
    void write(const QString &text) { type(*m_document, text); }
    void key(const char *keys) { press(*m_document, QLatin1String(keys)); }
    void style(const char *name) { script(*m_document, "styles.apply", {{QStringLiteral("family"), QStringLiteral("ParagraphStyles")}, {QStringLiteral("name"), QLatin1String(name)}}); }
    int found(const char *text) { return call("search", {{QStringLiteral("text"), QLatin1String(text)}})[u"count"].toInt(); }

private Q_SLOTS:
    void initTestCase() { QStandardPaths::setTestModeEnabled(true); }
    void init()
    {
        m_document = document(OfficeDocument::Text);
        QVERIFY(m_document);
    }

    void paragraph()
    {
        write(QStringLiteral("Words"));
        call("setParagraph", {{QStringLiteral("title"), QStringLiteral("Indent")}, {QStringLiteral("values"), QJsonObject{{QStringLiteral("ParaLeftMargin"), 1000}, {QStringLiteral("ParaKeepTogether"), true}}}});
        const QJsonValue now = call("paragraph");
        QCOMPARE(now[u"left"].toInt(), 1000);
        QCOMPARE(now[u"keepWithNext"].toBool(), true);
        QCOMPARE(now[u"inBody"].toBool(), true);
    }

    void outlineKeepsTheCaret()
    {
        write(QStringLiteral("First"));
        style("Heading 1");
        key("Return");
        write(QStringLiteral("Some words"));
        key("Shift+Left");
        const QJsonArray headings = call("outline").toArray();
        QCOMPARE(headings.size(), 1);
        QCOMPARE(headings.at(0)[u"text"].toString(), QStringLiteral("First"));
        QCOMPARE(headings.at(0)[u"page"].toInt(), 1);
        QVERIFY(headings.at(0)[u"y"].toInt() > 0);
        // What was selected still is.
        write(QStringLiteral("k"));
        QCOMPARE(found("Some wordk"), 1);
    }

    void headingsMove()
    {
        const auto outline = [this] {
            QStringList names;
            for (const QJsonValue heading : call("outline").toArray()) names << QString::number(heading[u"level"].toInt()) + heading[u"text"].toString();
            return names.join(u' ');
        };
        const auto move = [this](int index, const char *how, int value) { call("moveHeading", {{QStringLiteral("index"), index}, {QLatin1String(how), value}}); };
        for (const char *name : {"A", "b", "C"}) {
            write(QLatin1String(name));
            style(*name == 'b' ? "Heading 2" : "Heading 1");
            key("Return");
            write(QStringLiteral("about ") + QLatin1String(name));
            if (*name != 'C') key("Return");
        }
        QCOMPARE(outline(), QStringLiteral("1A 2b 1C"));
        move(2, "by", -1);
        QCOMPARE(outline(), QStringLiteral("1C 1A 2b"));
        m_document->run(QStringLiteral(".uno:Undo"));
        QCOMPARE(outline(), QStringLiteral("1A 2b 1C"));
        move(0, "by", 1);
        QCOMPARE(outline(), QStringLiteral("1C 1A 2b"));
        move(2, "to", 0);
        QCOMPARE(outline(), QStringLiteral("2b 1C 1A"));
        move(0, "to", 100);
        QCOMPARE(outline(), QStringLiteral("1C 1A 2b"));
        call("levelHeading", {{QStringLiteral("index"), 1}, {QStringLiteral("by"), 1}});
        QCOMPARE(outline(), QStringLiteral("1C 2A 3b"));
        // Nothing lost or left over on the way.
        QCOMPARE(call("search", {{QStringLiteral("text"), QStringLiteral("about")}})[u"count"].toInt(), 3);
        QTRY_COMPARE(m_document->state(QStringLiteral(".uno:StateWordCount")).toString(), QStringLiteral("9 words, 24 characters"));
    }

    void headingsAreNumbered()
    {
        write(QStringLiteral("One"));
        style("Heading 1");
        key("Return");
        write(QStringLiteral("Two"));
        style("Heading 2");
        QJsonArray levels = call("headingNumbers").toArray();
        QCOMPARE(levels.size(), 10);
        QCOMPARE(levels.at(0)[u"kind"].toInt(), 5);
        for (int i = 0; i < 2; ++i) {
            QJsonObject level = levels.at(i).toObject();
            level.insert(QStringLiteral("kind"), 4);
            level.insert(QStringLiteral("shown"), i + 1);
            level.insert(QStringLiteral("after"), QStringLiteral(")"));
            levels[i] = level;
        }
        call("setHeadingNumbers", {{QStringLiteral("levels"), levels}});
        QCOMPARE(call("headingNumbers").toArray(), levels);
        QCOMPARE(call("outline").toArray().at(1)[u"number"].toString(), QStringLiteral("1.1"));
        m_document->run(QStringLiteral("Undo"));
        QTRY_COMPARE(call("headingNumbers").toArray().at(0)[u"kind"].toInt(), 5);
    }

    void tableIsFilledFromItsFirstCell()
    {
        m_document->run(QStringLiteral(".uno:InsertTable"), {{QStringLiteral("Columns"), 3}, {QStringLiteral("Rows"), 2}});
        call("enterTable");
        write(QStringLiteral("One"));
        call("outline");
        key("Tab");
        write(QStringLiteral("Two"));
        QCOMPARE(found("One"), 1);
        QCOMPARE(found("Two"), 1);
        QCOMPARE(call("paragraph")[u"inBody"].toBool(), false);
    }

    void formula()
    {
        call("insertFormula", {{QStringLiteral("text"), QStringLiteral("a")}});
        QCOMPARE(call("readFormula")[u"formula"].toString(), QStringLiteral("a"));
        call("setFormula", {{QStringLiteral("text"), QStringLiteral("{a} over {b}")}});
        QCOMPARE(call("readFormula")[u"formula"].toString(), QStringLiteral("{a} over {b}"));
    }

    void anotherPicture()
    {
        QTemporaryDir folder;
        const auto picture = [&](const char *name, int width, int height) {
            QImage image(width, height, QImage::Format_RGB32);
            image.fill(Qt::red);
            const QString file = folder.filePath(QLatin1String(name));
            return image.save(file) ? QUrl::fromLocalFile(file).toString() : QString();
        };
        m_document->run(QStringLiteral(".uno:InsertGraphic"), {{QStringLiteral("FileName"), picture("wide.png", 400, 200)}});
        call("replacePicture", {{QStringLiteral("url"), picture("tall.png", 100, 300)}, {QStringLiteral("title"), QStringLiteral("Replace")}});
        const QString saved = folder.filePath(QStringLiteral("it.fodt"));
        m_document->saveAs(QUrl::fromLocalFile(saved));
        QVERIFY(until([&] { return !m_document->saving() && QFile::exists(saved); }));
        QFile file(saved);
        QVERIFY(file.open(QIODevice::ReadOnly));
        static const QRegularExpression size(QStringLiteral("svg:width=\"([\\d.]+)(?:in|cm)\" svg:height=\"([\\d.]+)(?:in|cm)\"[^>]*>\\s*<draw:image"));
        const auto found = size.match(QString::fromUtf8(file.readAll()));
        QVERIFY(found.hasMatch());
        QCOMPARE(qRound(found.captured(2).toDouble() / found.captured(1).toDouble() * 10), 30);
    }

    void contents()
    {
        write(QStringLiteral("Heading"));
        style("Heading 1");
        key("Ctrl+Home");
        call("insertContents", {{QStringLiteral("title"), QStringLiteral("In here")}});
        QCOMPARE(found("In here"), 1);
        QCOMPARE(found("Heading"), 2);
    }

    // LibreOffice writes tabs of 20 cm once some of its styles have been looked at.
    void tabsInWordFiles()
    {
        write(QStringLiteral("Words"));
        call("outline");
        call("styles", {{QStringLiteral("family"), QStringLiteral("ParagraphStyles")}, {QStringLiteral("all"), true}});
        QTemporaryDir folder;
        const QString saved = folder.filePath(QStringLiteral("tabs.docx"));
        QCOMPARE(script(*m_document, "files.store", {{QStringLiteral("file"), QUrl::fromLocalFile(saved).toString()}, {QStringLiteral("format"), QStringLiteral("docx")}}).toString(), QString());
        QProcess unzip;
        unzip.start(QStringLiteral("unzip"), {QStringLiteral("-p"), saved, QStringLiteral("word/settings.xml")});
        QVERIFY(unzip.waitForFinished());
        static const QRegularExpression distance(QStringLiteral("defaultTabStop w:val=\"(\\d+)\""));
        const auto found = distance.match(QString::fromUtf8(unzip.readAllStandardOutput()));
        QVERIFY(found.hasMatch());
        QVERIFY(found.captured(1).toInt() < 1000);
    }

    void page()
    {
        call("setPage", {{QStringLiteral("title"), QStringLiteral("Page")}, {QStringLiteral("values"), QJsonObject{{QStringLiteral("HeaderIsOn"), true}, {QStringLiteral("LeftMargin"), 3000}}}, {QStringLiteral("columns"), QJsonObject{{QStringLiteral("count"), 2}, {QStringLiteral("gap"), 500}}}});
        const QJsonValue page = call("paragraph")[u"page"];
        QCOMPARE(page[u"left"].toInt(), 3000);
        QCOMPARE(page[u"header"].toBool(), true);
        QCOMPARE(page[u"columns"].toInt(), 2);
    }
};

QTEST_MAIN(TestWriter)
#include "test_writer.moc"

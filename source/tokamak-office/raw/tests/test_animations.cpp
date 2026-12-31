// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"

#include <QJsonDocument>
#include <QJsonObject>

// What moves on the slides, and how they follow each other: engine/scripts/animations.mjs and transitions.mjs.
class TestAnimations : public QObject
{
    Q_OBJECT

private:
    std::unique_ptr<OfficeDocument> m_document;

    static QJsonObject call(OfficeDocument &document, const char *function, const QByteArray &arguments = "{}")
    {
        const QCborArray answer = Bench::ask(document, {Protocol::CallScript, QString::fromLatin1(function), QString::fromUtf8(arguments)}).toArray();
        if (const QString error = answer.at(1).toString(); !error.isEmpty()) qWarning("%s", qPrintable(error));
        return QJsonDocument::fromJson(answer.at(0).toString().toUtf8()).object();
    }
    QJsonObject call(const char *function, const QByteArray &arguments = "{}") { return call(*m_document, function, arguments); }

    // Each effect as "trigger effect object paragraph", without what every name begins with.
    static QString told(const QJsonObject &answer)
    {
        QStringList out;
        const QJsonArray effects = answer.value(u"effects").toArray();
        for (const QJsonValue &value : effects) {
            const QJsonObject effect = value.toObject();
            out << QStringLiteral("%1 %2 %3%4").arg(effect.value(u"trigger").toString(), effect.value(u"effect").toString().section(u'-', 2)).arg(effect.value(u"shape").toInt())
                       .arg(effect.value(u"paragraph").toInt() < 0 ? QString() : QStringLiteral(".%1").arg(effect.value(u"paragraph").toInt()));
        }
        return out.join(QStringLiteral(", "));
    }
    QString now() { return told(call("animations.effects")); }
    static QJsonObject effect(const QJsonObject &answer, int at) { return answer.value(u"effects").toArray().at(at).toObject(); }
    // Undoes, sees `before`, does again, sees `after`.
    void goesBackAndForth(const QString &before, const QString &after)
    {
        m_document->run(QStringLiteral("Undo"));
        QTRY_COMPARE(now(), before);
        m_document->run(QStringLiteral("Redo"));
        QTRY_COMPARE(now(), after);
    }

private Q_SLOTS:
    void initTestCase() { QStandardPaths::setTestModeEnabled(true); }
    void init()
    {
        m_document = Bench::document(OfficeDocument::Presentation);
        QVERIFY(m_document);
    }
    void cleanup() { m_document.reset(); }

    void presets()
    {
        const QJsonObject all = call("animations.presets"), effects = all.value(u"effects").toObject();
        QVERIFY(effects.size() > 200);
        const QJsonArray classes = all.value(u"classes").toArray();
        QCOMPARE(classes.size(), 5);
        int listed = 0;
        for (const QJsonValue &one : classes)
            for (const QJsonValue &category : one.toObject().value(u"categories").toArray()) {
                QVERIFY(!category.toObject().value(u"name").toString().isEmpty());
                listed += int(category.toObject().value(u"effects").toArray().size());
            }
        QVERIFY(listed > 200);
        const QJsonObject flyIn = effects.value(u"ooo-entrance-fly-in").toObject();
        QCOMPARE(flyIn.value(u"variants").toArray().size(), 8);
        QCOMPARE(flyIn.value(u"duration").toDouble(), 0.5);
        QVERIFY(effects.value(u"ooo-motionpath-circle").toObject().value(u"path").toString().startsWith(u"M 0 0"));

        int variants = 0;
        const QJsonArray sets = call("transitions.presets").value(u"sets").toArray();
        for (const QJsonValue &set : sets) variants += int(set.toObject().value(u"variants").toArray().size());
        QVERIFY(sets.size() > 30);
        QVERIFY(variants > 70);
    }

    void changes()
    {
        QCOMPARE(now(), QString());
        call("animations.add", R"({"shape":0,"effect":"ooo-entrance-fly-in"})");
        const QString one = QStringLiteral("click fly-in 0");
        QCOMPARE(now(), one);
        goesBackAndForth({}, one);

        call("animations.add", R"({"shape":1,"effect":"ooo-exit-fade-out","trigger":"after"})");
        const QString two = QStringLiteral("click fly-in 0, after fade-out 1");
        QCOMPARE(now(), two);
        goesBackAndForth(one, two);

        QCOMPARE(told(call("animations.replace", R"({"ids":[1],"effect":"ooo-emphasis-spin"})")), QStringLiteral("click fly-in 0, after spin 1"));
        goesBackAndForth(two, QStringLiteral("click fly-in 0, after spin 1"));

        QCOMPARE(told(call("animations.move", R"({"ids":[1],"before":0})")), QStringLiteral("after spin 1, click fly-in 0"));
        goesBackAndForth(QStringLiteral("click fly-in 0, after spin 1"), QStringLiteral("after spin 1, click fly-in 0"));

        call("animations.remove", R"({"ids":[0]})");
        QCOMPARE(now(), one);
        goesBackAndForth(QStringLiteral("after spin 1, click fly-in 0"), one);
    }

    void settings()
    {
        call("animations.add", R"({"shape":0,"effect":"ooo-entrance-fly-in"})");
        call("animations.add", R"({"shape":1,"effect":"ooo-emphasis-spin"})");
        QJsonObject answer = call("animations.set", R"({"ids":[0],"values":{"trigger":"with","delay":0.5,"duration":2,"repeat":"click","rewind":true,"smoothStart":true,
            "variant":"from-left","sound":"stop","after":{"does":"dim","color":255},"iterate":2,"interval":0.3}})");
        const QJsonObject set = effect(answer, 0);
        QCOMPARE(set.value(u"trigger").toString(), QStringLiteral("with"));
        QCOMPARE(set.value(u"delay").toDouble(), 0.5);
        QCOMPARE(set.value(u"duration").toDouble(), 2.0);
        QCOMPARE(set.value(u"repeat").toString(), QStringLiteral("click"));
        QCOMPARE(set.value(u"rewind").toBool(), true);
        QCOMPARE(set.value(u"smoothStart").toBool(), true);
        QCOMPARE(set.value(u"variant").toString(), QStringLiteral("from-left"));
        QCOMPARE(set.value(u"sound").toString(), QStringLiteral("stop"));
        QCOMPARE(set.value(u"after").toObject().value(u"does").toString(), QStringLiteral("dim"));
        QCOMPARE(set.value(u"iterate").toInt(), 2);
        QCOMPARE(set.value(u"interval").toDouble(), 0.3);
        // What was read back is what was set, but for the nodes, which are others.
        const auto same = [](QJsonObject effect) { effect.remove(u"node"); return effect; };
        QCOMPARE(same(effect(call("animations.effects"), 0)), same(set));

        // The one thing a spin has of its own.
        answer = call("animations.set", R"({"ids":[1],"values":{"option":90}})");
        QCOMPARE(effect(answer, 1).value(u"option").toObject().value(u"value").toDouble(), 90.0);

        // Started by a click on the other object.
        answer = call("animations.set", R"({"ids":[1],"values":{"object":0}})");
        QCOMPARE(effect(answer, 1).value(u"object").toObject().value(u"shape").toInt(), 0);
        QCOMPARE(effect(answer, 1).value(u"sequence").toInt(), 1);
        QCOMPARE(effect(call("animations.effects"), 1).value(u"sequence").toInt(), 1);
        answer = call("animations.set", R"({"ids":[1],"values":{"object":-1}})");
        QVERIFY(effect(answer, 1).value(u"object").isNull());
    }

    void paragraphs()
    {
        // A list comes a paragraph at a time by itself.
        const QTemporaryDir folder;
        QFile file(folder.filePath(QStringLiteral("a.fodp")));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(R"(<?xml version="1.0" encoding="UTF-8"?>
            <office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
            xmlns:presentation="urn:oasis:names:tc:opendocument:xmlns:presentation:1.0" xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.presentation">
            <office:automatic-styles><style:style style:name="p" style:family="presentation"/></office:automatic-styles><office:body><office:presentation><draw:page draw:name="a">
            <draw:frame svg:width="20cm" svg:height="3cm" svg:x="2cm" svg:y="1cm"><draw:text-box><text:p>Title</text:p></draw:text-box></draw:frame>
            <draw:frame presentation:style-name="p" presentation:class="outline" svg:width="20cm" svg:height="8cm" svg:x="2cm" svg:y="5cm"><draw:text-box><text:list><text:list-item><text:p>One</text:p></text:list-item><text:list-item><text:p>Two</text:p></text:list-item><text:list-item><text:p>Three</text:p></text:list-item></text:list></draw:text-box></draw:frame>
            </draw:page></office:presentation></office:body></office:document>)");
        file.close();
        m_document = std::make_unique<OfficeDocument>();
        m_document->open(QUrl::fromLocalFile(file.fileName()));
        QTRY_COMPARE_WITH_TIMEOUT(m_document->status(), OfficeDocument::Ready, 20000);
        QCOMPARE(told(call("animations.add", R"({"shape":1,"effect":"ooo-entrance-wipe"})")), QStringLiteral("click wipe 1.0, click wipe 1.1, click wipe 1.2"));
        QCOMPARE(told(call("animations.set", R"({"ids":[1],"values":{"group":{"reverse":true,"auto":1}}})")), QStringLiteral("after wipe 1.2, after wipe 1.1, after wipe 1.0"));
        QCOMPARE(told(call("animations.set", R"({"ids":[0],"values":{"group":{"level":0,"reverse":false}}})")), QStringLiteral("after wipe 1.0, with wipe 1.1, with wipe 1.2"));
        const QJsonObject whole = call("animations.set", R"({"ids":[0,2],"values":{"group":{"level":-1,"form":true}}})");
        QCOMPARE(told(whole), QStringLiteral("after wipe 1"));
        QCOMPARE(effect(whole, 0).value(u"group").toObject().value(u"level").toInt(), -1);
    }

    void saved_data()
    {
        QTest::addColumn<QString>("format");
        QTest::newRow("odp") << QStringLiteral("odp");
        QTest::newRow("pptx") << QStringLiteral("pptx");
    }
    void saved()
    {
        QFETCH(QString, format);
        const QTemporaryDir folder;
        call("animations.add", R"({"shape":0,"effect":"ooo-entrance-fly-in","variant":"from-left"})");
        call("animations.add", R"({"shape":1,"effect":"ooo-emphasis-spin","trigger":"after"})");
        call("animations.add", R"({"shape":1,"effect":"ooo-motionpath-right","trigger":"with"})");
        call("animations.set", R"({"ids":[1],"values":{"delay":0.5,"duration":1.5,"repeat":3}})");
        call("transitions.set", R"({"slides":[0],"values":{"variant":"wipe-left","duration":1.5,"after":4}})");
        const QString path = folder.filePath(QStringLiteral("a.") + format);
        m_document->saveAs(QUrl::fromLocalFile(path));
        QTRY_VERIFY(!m_document->saving() && QFile::exists(path));

        OfficeDocument again;
        again.open(QUrl::fromLocalFile(path));
        QTRY_COMPARE_WITH_TIMEOUT(again.status(), OfficeDocument::Ready, 20000);
        const QJsonObject effects = call(again, "animations.effects");
        QCOMPARE(told(effects), QStringLiteral("click fly-in 0, after spin 1, with right 1"));
        QCOMPARE(effect(effects, 0).value(u"variant").toString(), QStringLiteral("from-left"));
        QCOMPARE(effect(effects, 1).value(u"duration").toDouble(), 1.5);
        QCOMPARE(effect(effects, 1).value(u"delay").toDouble(), 0.5);
        QCOMPARE(effect(effects, 1).value(u"repeat").toDouble(), 3.0);
        const QJsonObject transition = call(again, "transitions.transition");
        QCOMPARE(transition.value(u"variant").toString(), QStringLiteral("wipe-left"));
        QCOMPARE(transition.value(u"duration").toDouble(), 1.5);
        QCOMPARE(transition.value(u"after").toDouble(), 4.0);
    }

    void transitions()
    {
        m_document->run(QStringLiteral("DuplicatePage"));
        m_document->run(QStringLiteral("DuplicatePage"));
        QTRY_COMPARE(m_document->parts(), 3);
        const auto variant = [&](const char *slides) { return call("transitions.transition", QByteArray("{\"slides\":[") + slides + "]}").value(u"variant"); };
        call("transitions.set", R"({"slides":[0,1],"values":{"variant":"wipe-left","duration":0.8,"after":3}})");
        QCOMPARE(variant("0,1").toString(), QStringLiteral("wipe-left"));
        QVERIFY(variant("0,1,2").isNull());
        m_document->run(QStringLiteral("Undo"));
        QTRY_COMPARE(variant("0,1").toString(), QString());
        m_document->run(QStringLiteral("Redo"));
        QTRY_COMPARE(variant("0,1").toString(), QStringLiteral("wipe-left"));
        call("transitions.spread", R"({"from":0})");
        QCOMPARE(variant("0,1,2").toString(), QStringLiteral("wipe-left"));
        QCOMPARE(call("transitions.transition", R"({"slides":[2]})").value(u"after").toDouble(), 3.0);
        QVERIFY(m_document->modified());
    }
};

QTEST_MAIN(TestAnimations)
#include "test_animations.moc"

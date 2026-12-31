// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
#include "engine/CommandCatalog.h"
#include "engine/OfficeCommand.h"

#include <QClipboard>
#include <QFile>
#include <QGuiApplication>

class TestDocument : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase() { QStandardPaths::setTestModeEnabled(true); }

    void commandStates()
    {
        const auto document = Bench::document(OfficeDocument::Text);
        QVERIFY(document);
        OfficeCommand bold;
        bold.setDocument(document.get());
        bold.setName(QStringLiteral("Bold"));
        QVERIFY(Bench::until([&] { return bold.enabled(); }));
        QVERIFY(!bold.checked());
        bold.trigger();
        QVERIFY(Bench::until([&] { return bold.checked(); }));
    }

    // What can be run by its name: nothing LibreOffice would not take.
    void knowsItsCommands()
    {
        const auto document = Bench::document(OfficeDocument::Text);
        QVERIFY(document);
        CommandCatalog catalog;
        QTRY_VERIFY(catalog.ready());
        const auto has = [&catalog](const QString &id) {
            const QVariantList all = catalog.all(OfficeDocument::Text);
            return std::any_of(all.begin(), all.end(), [&id](const QVariant &command) { return command.toMap()[QStringLiteral("id")] == id; });
        };
        QVERIFY(has(QStringLiteral(".uno:SaveBasicAs")));
        catalog.check(document.get());
        QTRY_VERIFY(!has(QStringLiteral(".uno:SaveBasicAs")));
        QVERIFY(has(QStringLiteral(".uno:Bold")));
        const QJsonArray states = Bench::script(*document, "settings.commandStates", {{QStringLiteral("names"), QJsonArray{QStringLiteral(".uno:Bold"), QStringLiteral(".uno:FillColor")}}}).toArray();
        QCOMPARE(states.at(0).toString(), QStringLiteral("enabled"));
        QCOMPARE(states.at(1).toString(), QStringLiteral("disabled"));
    }

    void savesWhatIsTyped()
    {
        const QTemporaryDir folder;
        const auto document = Bench::document(OfficeDocument::Text);
        QVERIFY(document);
        QVERIFY(!document->modified());
        Bench::type(*document, QStringLiteral("Northgate"));
        QVERIFY(Bench::until([&] { return document->modified(); }));
        const QString path = folder.filePath(QStringLiteral("a.txt"));
        document->saveAs(QUrl::fromLocalFile(path));
        QVERIFY(Bench::until([&] { return !document->saving() && QFile::exists(path); }));
        QFile file(path);
        QVERIFY(file.open(QIODevice::ReadOnly));
        QVERIFY(file.readAll().contains("Northgate"));
        QVERIFY(Bench::until([&] { return !document->modified(); }));
    }

    // Out to the desktop's clipboard and back, with its looks and without.
    void copiesAndPastes()
    {
        const auto document = Bench::document(OfficeDocument::Text);
        QVERIFY(document);
        document->run(QStringLiteral("Bold"));
        Bench::type(*document, QStringLiteral("Northgate"));
        document->run(QStringLiteral("SelectAll"));
        QGuiApplication::clipboard()->clear();
        document->run(QStringLiteral("Copy"));
        QTRY_COMPARE(QGuiApplication::clipboard()->text().trimmed(), QStringLiteral("Northgate"));
        const auto other = Bench::document(OfficeDocument::Text);
        QVERIFY(other);
        const auto portions = [&other] { return Bench::script(*other, "find.count", {{QStringLiteral("text"), QStringLiteral("Northgate")}}).toObject()[QLatin1String("count")].toInt(); };
        other->run(QStringLiteral("Paste"));
        QCOMPARE(portions(), 1);
        QVERIFY(Bench::until([&] { return other->state(QStringLiteral("Bold")).toString() == QLatin1String("true"); }));
        Bench::press(*other, QStringLiteral("Return"));
        other->run(QStringLiteral("ResetAttributes"));
        other->run(QStringLiteral("PasteUnformatted"));
        QCOMPARE(portions(), 2);
        QVERIFY(Bench::until([&] { return other->state(QStringLiteral("Bold")).toString() == QLatin1String("false"); }));
        other->run(QStringLiteral("SelectAll"));
        other->run(QStringLiteral("Cut"));
        QCOMPARE(portions(), 0);
        QCOMPARE(QGuiApplication::clipboard()->text().simplified(), QStringLiteral("Northgate Northgate"));
    }

    void countsAndReplaces()
    {
        const auto document = Bench::document(OfficeDocument::Text);
        QVERIFY(document);
        Bench::type(*document, QStringLiteral("one two One twofold"));
        const auto count = [&](QJsonObject look) { return Bench::script(*document, "find.count", look).toObject()[QLatin1String("count")].toInt(); };
        const QString text = QStringLiteral("text");
        QCOMPARE(count({{text, QStringLiteral("one")}}), 2);
        QCOMPARE(count({{text, QStringLiteral("one")}, {QStringLiteral("matchCase"), true}}), 1);
        QCOMPARE(count({{text, QStringLiteral("two")}, {QStringLiteral("words"), true}}), 1);
        QCOMPARE(count({{text, QStringLiteral("t.o")}, {QStringLiteral("expression"), true}}), 2);
        QCOMPARE(Bench::script(*document, "find.replaceAll", {{text, QStringLiteral("one")}, {QStringLiteral("with"), QStringLiteral("three")}, {QStringLiteral("title"), QStringLiteral("Replace")}}).toInt(), 2);
        QCOMPARE(count({{text, QStringLiteral("three")}}), 2);
        document->run(QStringLiteral("Undo"));
        QCOMPARE(count({{text, QStringLiteral("one")}}), 2);
    }

    void commandNames()
    {
        CommandCatalog catalog;
        QVERIFY(Bench::until([&] { return catalog.ready(); }));
        QCOMPARE(catalog.label(QStringLiteral("Bold"), OfficeDocument::Text), QStringLiteral("Bold"));
        QCOMPARE(catalog.key(QStringLiteral("Bold"), OfficeDocument::Text), QStringLiteral("Ctrl+B"));
        QVERIFY(catalog.all(OfficeDocument::Spreadsheet).size() > 300);
    }
};

QTEST_MAIN(TestDocument)
#include "test_document.moc"

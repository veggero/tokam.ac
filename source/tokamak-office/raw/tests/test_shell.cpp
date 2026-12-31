// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
#include "app/DocumentSession.h"

#include <KUser>
#include <QFile>
#include <QProcess>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>

#include <csignal>

using namespace Qt::StringLiterals;

// What a window does around its documents: their files, what is kept of them, their properties.
class TestShell : public QObject
{
    Q_OBJECT

private:
    struct Desk {
        OfficeDocument document;
        DocumentSession session;
        Desk() { session.setDocument(&document); session.setProperty("asksFormat", false); }
        bool ready() { return Bench::until([this] { return document.status() == OfficeDocument::Ready; }); }
        bool settled() { return Bench::until([this] { return !document.saving() && !document.modified(); }); }
        void write(const QString &text)
        {
            Bench::type(document, text);
            Bench::until([this] { return document.modified(); });
        }
    };
    static QString textOf(const QUrl &file)
    {
        Desk desk;
        desk.session.open(file);
        if (!desk.ready()) return {};
        QTemporaryDir folder;
        const QString path = folder.filePath(u"t.txt"_s);
        desk.session.exportTo(QUrl::fromLocalFile(path), u"txt"_s, {});
        Bench::until([&] { return QFileInfo(path).size() > 0; });
        QFile read(path);
        return read.open(QIODevice::ReadOnly) ? QString::fromUtf8(read.readAll()) : QString();
    }

private Q_SLOTS:
    void initTestCase() { QStandardPaths::setTestModeEnabled(true); }

    // A password is asked again in every format that takes one, after a second save too.
    void keepsThePassword_data()
    {
        QTest::addColumn<OfficeDocument::Kind>("kind");
        QTest::newRow("odt") << OfficeDocument::Text;
        QTest::newRow("docx") << OfficeDocument::Text;
        QTest::newRow("doc") << OfficeDocument::Text;
        QTest::newRow("xlsx") << OfficeDocument::Spreadsheet;
        QTest::newRow("xls") << OfficeDocument::Spreadsheet;
        QTest::newRow("pptx") << OfficeDocument::Presentation;
    }
    void keepsThePassword()
    {
        QFETCH(OfficeDocument::Kind, kind);
        const QTemporaryDir folder;
        const QUrl file = QUrl::fromLocalFile(folder.filePath(u"a."_s + QLatin1String(QTest::currentDataTag())));
        const auto asks = [&file](const QString &password) {
            Desk desk;
            QSignalSpy asked(&desk.document, &OfficeDocument::passwordAsked);
            desk.session.open(file);
            if (!Bench::until([&] { return !asked.isEmpty() || desk.document.status() == OfficeDocument::Ready; }) || asked.isEmpty()) return false;
            desk.document.givePassword(password);
            return desk.ready();
        };
        Desk desk;
        desk.session.create(kind);
        QVERIFY(desk.ready());
        desk.document.setPassword(u"abc"_s);
        desk.session.saveTo(file);
        QVERIFY(desk.settled());
        QVERIFY(asks(u"abc"_s));
        desk.document.markModified();
        desk.session.save();
        QVERIFY(desk.settled());
        QVERIFY(asks(u"abc"_s));
    }

    // Values are written as the sheet shows them, or as they are.
    void valuesAsTheyLook()
    {
        const QTemporaryDir folder;
        Desk desk;
        desk.session.create(OfficeDocument::Spreadsheet);
        QVERIFY(desk.ready());
        for (const auto &[cell, value] : {std::pair{u"A1"_s, u"a"_s}, {u"B1"_s, u"50%"_s}}) {
            desk.document.run(u"GoToCell"_s, {{u"ToPoint"_s, cell}});
            desk.document.run(u"EnterString"_s, {{u"StringName"_s, value}});
        }
        QVERIFY(Bench::until([&] { return desk.document.modified(); }));
        const auto lines = [&](const QString &options) {
            const QString out = folder.filePath(u"out.csv"_s);
            QFile::remove(out);
            desk.session.exportTo(QUrl::fromLocalFile(out), u"csv"_s, options);
            Bench::until([&] { return QFileInfo(out).size() > 0; });
            QFile read(out);
            return read.open(QIODevice::ReadOnly) ? QString::fromUtf8(read.readAll()).trimmed() : QString();
        };
        QCOMPARE(lines(u"59,34,UTF-8,1,,0,false,true,true,false,false,0"_s), u"a;50.00%"_s);
        QCOMPARE(lines(u"59,34,UTF-8,1,,0,true,true,false,false,false,0"_s), u"\"a\";50%"_s);
    }

    // Somebody else wrote the file meanwhile: saving asks, and replaces it only when told.
    void asksBeforeWritingOverAnother()
    {
        const QTemporaryDir folder;
        const QString path = folder.filePath(u"a.odt"_s);
        const QUrl file = QUrl::fromLocalFile(path);
        Desk desk;
        desk.session.create(OfficeDocument::Text);
        QVERIFY(desk.ready());
        desk.write(u"Mine"_s);
        desk.session.saveTo(file);
        QVERIFY(desk.settled());

        QFile other(path);
        QVERIFY(other.open(QIODevice::Append));
        other.write("x");
        other.close();
        QSignalSpy asked(&desk.session, &DocumentSession::replaceAsked);
        desk.write(u" again"_s);
        desk.session.save();
        QCOMPARE(asked.size(), 1);
        QCOMPARE(asked.at(0).at(1).toBool(), true);
        desk.session.cancel();
        QVERIFY(desk.document.modified());
        desk.session.save();
        desk.session.replace();
        QVERIFY(desk.settled());
        QVERIFY(textOf(file).contains(u"Mine again"));
    }

    void aFileOnlyToReadIsSavedElsewhere()
    {
        const QTemporaryDir folder;
        const QString path = folder.filePath(u"a.odt"_s), other = folder.filePath(u"b.odt"_s);
        {
            Desk desk;
            desk.session.create(OfficeDocument::Text);
            QVERIFY(desk.ready());
            desk.write(u"Theirs "_s);
            desk.session.saveTo(QUrl::fromLocalFile(path));
            QVERIFY(desk.settled());
        }
        QVERIFY(QFile::setPermissions(path, QFile::ReadOwner));
        Desk desk;
        desk.session.open(QUrl::fromLocalFile(path));
        QVERIFY(desk.ready());
        QVERIFY(desk.session.readOnly());
        desk.write(u"and mine"_s);
        QSignalSpy asked(&desk.session, &DocumentSession::saveLocationAsked);
        desk.session.save();
        QCOMPARE(asked.size(), 1);
        desk.session.saveTo(QUrl::fromLocalFile(other));
        QVERIFY(desk.settled());
        QVERIFY(!desk.session.readOnly());
        const QString kept = textOf(QUrl::fromLocalFile(other));
        QVERIFY2(kept.contains(u"Theirs and mine"), qPrintable(kept));
        QVERIFY(textOf(QUrl::fromLocalFile(path)).startsWith(u"﻿Theirs") || textOf(QUrl::fromLocalFile(path)).startsWith(u"Theirs"));
    }

    // LibreOffice killed: what was written since the last save is there again.
    void comesBackAfterACrash()
    {
        Desk desk;
        desk.session.create(OfficeDocument::Text);
        QVERIFY(desk.ready());
        desk.session.setAutosaveInterval(1);
        desk.write(u"Kept"_s);
        QVERIFY(Bench::until([&] { return desk.session.autosaved().isValid(); }));
        QProcess children;
        children.start(u"pgrep"_s, {u"-P"_s, QString::number(QCoreApplication::applicationPid()), u"-f"_s, u"tokamak-office-engine"_s});
        children.waitForFinished();
        for (const QByteArray &pid : children.readAllStandardOutput().split('\n')) if (pid.toInt() > 0) ::kill(pid.toInt(), SIGKILL);
        QVERIFY(Bench::until([&] { return desk.document.status() == OfficeDocument::Crashed; }));
        desk.session.reopen();
        QVERIFY(desk.ready());
        QVERIFY(desk.document.modified());
        const QTemporaryDir folder;
        const QUrl file = QUrl::fromLocalFile(folder.filePath(u"a.odt"_s));
        desk.session.saveTo(file);
        QVERIFY(desk.settled());
        QVERIFY(!desk.session.autosaved().isValid());
        QVERIFY(textOf(file).contains(u"Kept"));
    }

    // The lock file of an engine that was killed is no reason to wait, and somebody else's is one not to write.
    void savesPastTheLocksOfACrash()
    {
        const QTemporaryDir folder;
        const QUrl file = QUrl::fromLocalFile(folder.filePath(u"a.odt"_s));
        const QString lock = folder.filePath(u".~lock.a.odt#"_s);
        const auto held = [](const QString &lock, const QString &host) {
            QFile write(lock);
            QVERIFY(write.open(QIODevice::WriteOnly));
            write.write(u"Somebody,%1,%2,31.12.2026 19:26,file:///gone/engine-abc;"_s.arg(KUser().loginName(), host).toUtf8());
        };
        Desk desk;
        desk.session.create(OfficeDocument::Text);
        QVERIFY(desk.ready());
        desk.write(u"Kept"_s);
        held(lock, u"elsewhere"_s);
        QSignalSpy declined(&desk.session, &DocumentSession::closeDeclined);
        QVERIFY(!desk.session.mayClose());
        desk.session.saveTo(file);
        QCOMPARE(declined.size(), 1);
        QVERIFY(desk.document.modified());
        QVERIFY(!QFile::exists(file.toLocalFile()));
        held(lock, QSysInfo::machineHostName());
        desk.session.saveTo(file);
        QVERIFY(desk.settled());
        QVERIFY(textOf(file).contains(u"Kept"));
        const QString copy = folder.filePath(u"b.odt"_s), another = folder.filePath(u".~lock.b.odt#"_s);
        held(another, u"elsewhere"_s);
        desk.session.saveCopyTo(QUrl::fromLocalFile(copy));
        QTest::qWait(500);
        QVERIFY(!QFile::exists(copy));
        QFile::remove(another);
        desk.session.saveCopyTo(QUrl::fromLocalFile(copy));
        QVERIFY(Bench::until([&] { return QFileInfo(copy).size() > 0; }));
    }

    void propertiesAreKeptInTheFile()
    {
        const QTemporaryDir folder;
        const QUrl file = QUrl::fromLocalFile(folder.filePath(u"a.odt"_s));
        const QJsonArray custom{QJsonObject{{u"name"_s, u"Case"_s}, {u"kind"_s, u"number"_s}, {u"value"_s, 12.5}}, QJsonObject{{u"name"_s, u"Due"_s}, {u"kind"_s, u"date"_s}, {u"value"_s, u"2027-02-28"_s}},
                                QJsonObject{{u"name"_s, u"Paid"_s}, {u"kind"_s, u"yesno"_s}, {u"value"_s, true}}};
        {
            Desk desk;
            desk.session.create(OfficeDocument::Text);
            QVERIFY(desk.ready());
            Bench::script(desk.document, "properties.set", {{u"texts"_s, QJsonObject{{u"Title"_s, u"The report"_s}, {u"Publisher"_s, u"The library"_s}}}, {u"keywords"_s, u"one,two"_s}, {u"custom"_s, custom}, {u"fonts"_s, true}});
            QVERIFY(Bench::until([&] { return desk.document.modified(); }));
            desk.session.saveTo(file);
            QVERIFY(desk.settled());
        }
        // The fonts it uses are in it, not every one its styles name.
        QVERIFY(QFileInfo(file.toLocalFile()).size() < 5'000'000);
        Desk desk;
        desk.session.open(file);
        QVERIFY(desk.ready());
        const QJsonObject said = Bench::script(desk.document, "properties.get").toObject();
        QCOMPARE(said[u"texts"_s][u"Title"_s].toString(), u"The report"_s);
        QCOMPARE(said[u"texts"_s][u"Publisher"_s].toString(), u"The library"_s);
        QCOMPARE(said[u"keywords"_s].toString(), u"one, two"_s);
        QCOMPARE(said[u"custom"_s].toArray(), custom);
        QVERIFY(said[u"fonts"_s].toBool());
    }

    // Pictures are lower beside a scroll bar, and once did without it, and with it again, for ever.
    void aScrollBarComesToRest()
    {
        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData("import QtQuick\nimport Office as Office\nWindow { width: 300; height: 700; visible: true\n"
                          "Office.SteadyScrollView { id: page; objectName: \"page\"; anchors.fill: parent; contentWidth: availableWidth\n"
                          "Item { width: page.availableWidth; implicitHeight: width * 2 } } }", QUrl());
        const std::unique_ptr<QObject> made(component.create());
        QVERIFY2(made, qPrintable(component.errorString()));
        auto *window = qobject_cast<QQuickWindow *>(made.get());
        auto *page = window->findChild<QQuickItem *>(u"page"_s);
        for (int height = 640; height > 540; height -= 4) {
            window->setHeight(height);
            QTest::qWait(20);
            QSignalSpy turns(page, SIGNAL(contentHeightChanged()));
            QTest::qWait(20);
            QVERIFY(turns.size() < 3);
        }
        QVERIFY(page->property("barred").toBool());
    }
};

QTEST_MAIN(TestShell)
#include "test_shell.moc"

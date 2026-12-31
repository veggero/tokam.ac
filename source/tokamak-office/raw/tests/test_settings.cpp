// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
#include "engine/Profile.h"
#include "settings/EngineSettings.h"
#include "settings/Replacements.h"

#include <QSettings>

class TestSettings : public QObject
{
    Q_OBJECT

    // What the text says once `typed` was typed in it, key by key.
    static QString typing(const QString &typed)
    {
        const QTemporaryDir folder;
        const auto document = Bench::document(OfficeDocument::Text);
        if (!document) return {};
        document->type(typed);
        const QString path = folder.filePath(QStringLiteral("a.txt"));
        document->saveAs(QUrl::fromLocalFile(path));
        Bench::until([&] { return !document->saving() && QFile::exists(path); });
        QFile file(path);
        return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()).remove(QChar(0xfeff)).remove(QLatin1Char('\n')) : QString();
    }

private Q_SLOTS:
    void initTestCase() { QStandardPaths::setTestModeEnabled(true); }

    void replacesWhatItIsTold()
    {
        Replacements list;
        list.setLanguage(QStringLiteral("en-US"));
        list.reset();
        const int before = list.rowCount();
        QVERIFY(before > 1000);
        QVERIFY(!list.changed());
        QCOMPARE(list.of(QStringLiteral("teh")), QStringLiteral("the"));
        list.put(QStringLiteral("pof"), QStringLiteral("Plasma <Office>"));
        list.remove(QStringLiteral("teh"));
        QVERIFY(list.changed());
        QCOMPARE(list.rowCount(), before);

        Replacements again;
        again.setLanguage(QStringLiteral("en-US"));
        QCOMPARE(again.of(QStringLiteral("pof")), QStringLiteral("Plasma <Office>"));
        QCOMPARE(again.of(QStringLiteral("teh")), QString());

        // For any language, there being nothing of LibreOffice's.
        again.setLanguage(QStringLiteral("und"));
        again.put(QStringLiteral("zq"), QStringLiteral("Zürich"));

        QCOMPARE(typing(QStringLiteral("a teh pof zq 1st recieve ")), QStringLiteral("A teh Plasma <Office> Zürich 1st receive "));

        again.reset();
        list.reset();
        QCOMPARE(list.of(QStringLiteral("teh")), QStringLiteral("the"));
        QVERIFY(!again.changed());
    }

    void correctsOnlyWhatIsWanted()
    {
        QSettings().setValue(QStringLiteral("Editing/corrected"), QStringLiteral("UseReplacementTable"));
        const QString text = typing(QStringLiteral("a teh WOrd \"b\" "));
        QSettings().remove(QStringLiteral("Editing/corrected"));
        QCOMPARE(text, QStringLiteral("a the WOrd \"b\" "));
    }

    // What a person adds outlives the engine it was added in.
    void keepsWhatIsAdded()
    {
        const QString data = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        QVERIFY(QDir(data).removeRecursively());
        const auto all = [](const QString &path) { QFile file(path); return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray(); };
        const QString styles = QStringLiteral("/user/config/autotbl.fmt"), texts = QStringLiteral("/user/autotext/mytexts.bau"), registry = QStringLiteral("/user/registrymodifications.xcu");
        const QByteArray color("<item oor:path=\"/org.openoffice.Office.Common/UserColors\"><prop oor:name=\"CustomColor\" oor:op=\"fuse\"><value><it>255</it></value></prop></item>\n");
        {
            const QTemporaryDir first;
            Profile::prepare(first.path());
            // LibreOffice's own, the first time.
            QVERIFY(all(first.path() + styles).size() > 10000);
            QVERIFY(!all(first.path() + texts).isEmpty());
            for (const QString &name : {styles, texts}) {
                QFile file(first.path() + name);
                QVERIFY(file.open(QIODevice::WriteOnly));
                file.write("mine");
            }
            QFile file(first.path() + registry);
            QVERIFY(file.open(QIODevice::Append));
            file.write(color);
            file.close();
            EngineSettings::keepColors(first.path());
        }
        const QTemporaryDir second, third;
        Profile::prepare(second.path());
        Profile::prepare(third.path());
        QCOMPARE(all(second.path() + styles), QByteArray("mine"));
        QCOMPARE(all(second.path() + texts), QByteArray("mine"));
        QVERIFY(all(second.path() + registry).contains(color));
        // An engine that changed no color does not undo another's.
        QFile file(second.path() + registry);
        QVERIFY(file.open(QIODevice::Append));
        file.write(QByteArray(color).replace("255", "1"));
        file.close();
        EngineSettings::keepColors(second.path());
        EngineSettings::keepColors(third.path());
        QVERIFY(all(data + QStringLiteral("/colors.xcu")).contains("<it>1</it>"));
        QCOMPARE(QDir(data).entryList({QStringLiteral("new-*")}, QDir::Dirs).size(), 0);
        QVERIFY(QDir(data).removeRecursively());
    }
};

QTEST_MAIN(TestSettings)
#include "test_settings.moc"

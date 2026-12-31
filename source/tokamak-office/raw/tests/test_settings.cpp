// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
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
};

QTEST_MAIN(TestSettings)
#include "test_settings.moc"

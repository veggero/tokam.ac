// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What LibreOffice answers, for whoever writes the application:
//   ask writer|calc|impress|FILE  WHAT…
// where WHAT is "?.uno:Name" for a command's values, "=.uno:Name" for its state,
// "@file.function {JSON}" for an answer of engine/scripts/, ".uno:Name" or ".uno:Name {JSON}" to run it, "'words" to type them, and "^Ctrl+Tab" to press keys.
// "#part 2", "#mode 1", "#pick 0,2" and "#move 3" go to a slide, to the notes, select slides and move them; "#paint 3" paints one, "#click 1000,2000,2" clicks on a place in twips, twice; "#info" tells what they are.
// A dialog that opens is told by its title; with HEARD=1 in the environment, everything else LibreOffice says too, by its LibreOfficeKitCallbackType.
#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>

#include "Bench.h"

#include <QFileInfo>
#include <QGuiApplication>
#include <QTemporaryDir>

int main(int argc, char *argv[])
{
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);
    QStandardPaths::setTestModeEnabled(true);
    const QStringList given = app.arguments().mid(1);
    if (given.isEmpty()) return 1;
    static const QHash<QString, OfficeDocument::Kind> kinds{{QStringLiteral("writer"), OfficeDocument::Text}, {QStringLiteral("calc"), OfficeDocument::Spreadsheet}, {QStringLiteral("impress"), OfficeDocument::Presentation}};
    QTemporaryDir folder;
    OfficeDocument document;
    if (kinds.contains(given.first())) document.create(kinds.value(given.first()));
    else {
        // A copy: what is tried changes nothing, and leaves no lock behind.
        const QString copy = folder.filePath(QFileInfo(given.first()).fileName());
        QFile::copy(given.first(), copy);
        document.open(QUrl::fromLocalFile(copy));
    }
    if (!Bench::until([&] { return document.status() == OfficeDocument::Ready; })) return 2;
    QTest::qWait(500);
    QObject::connect(&document, &OfficeDocument::dialogMessage, &app, [](const QVariantMap &message) {
        if (message.value(QStringLiteral("type")) == QLatin1String("dialog") || message.value(QStringLiteral("jsontype")) == QLatin1String("dialog"))
            if (!message.contains(QStringLiteral("action")) && message.contains(QStringLiteral("title"))) printf("dialog: %s\n", qPrintable(message.value(QStringLiteral("title")).toString()));
    });
    QObject::connect(&document, &OfficeDocument::windowMessage, &app, [](const QVariantMap &message) {
        if (message.value(QStringLiteral("action")) == QLatin1String("created")) printf("window: %s %s\n", qPrintable(message.value(QStringLiteral("type")).toString()), qPrintable(message.value(QStringLiteral("title")).toString()));
    });
    if (qEnvironmentVariableIsSet("HEARD"))
        QObject::connect(&document, &OfficeDocument::callback, &app, [](int type, const QString &payload) { printf("heard %d: %s\n", type, qPrintable(payload)); });
    for (const QString &what : given.mid(1)) {
        if (what.startsWith(u'?')) {
            const QCborValue answer = Bench::ask(document, {Protocol::CommandValues, what.mid(1)});
            printf("%s\n%s\n", qPrintable(what), qPrintable(answer.toString()));
        } else if (what.startsWith(u'=')) {
            printf("%s %s\n", qPrintable(what), QJsonDocument(QJsonObject{{QStringLiteral("is"), QJsonValue::fromVariant(document.state(what.mid(1)))}}).toJson(QJsonDocument::Compact).constData());
        } else if (what.startsWith(u'@')) {
            const QCborArray answer = Bench::ask(document, {Protocol::CallScript, what.mid(1).section(u' ', 0, 0), what.section(u' ', 1)}).toArray();
            printf("%s\n%s%s\n", qPrintable(what), qPrintable(answer.at(0).toString()), qPrintable(answer.at(1).toString()));
        } else if (what.startsWith(u'#')) {
            const QString said = what.section(u' ', 1);
            QList<int> parts;
            for (const QString &part : said.split(u',', Qt::SkipEmptyParts)) parts << part.toInt();
            if (what.startsWith(QLatin1String("#part"))) document.setPart(said.toInt());
            else if (what.startsWith(QLatin1String("#mode"))) document.setPartMode(said.toInt());
            else if (what.startsWith(QLatin1String("#pick"))) document.pickParts(parts);
            else if (what.startsWith(QLatin1String("#paint"))) Bench::ask(document, {Protocol::PaintPart, said.toInt(), 0, 320, 180});
            else if (what.startsWith(QLatin1String("#click"))) {
                for (const int event : {LOK_MOUSEEVENT_MOUSEBUTTONDOWN, LOK_MOUSEEVENT_MOUSEBUTTONUP}) document.send({Protocol::Mouse, 0, event, parts.value(0), parts.value(1), parts.value(2, 1), 1, 0});
            } else if (what.startsWith(QLatin1String("#move"))) document.send({Protocol::MoveParts, parts.value(0), parts.value(1) > 0});
            else printf("%s, %d of %d, mode %d, %dx%d: %s | %s\n", qPrintable(document.context()), document.part(), document.parts(), document.partMode(), document.size().width(), document.size().height(), qPrintable(document.partNames().join(u',')), qPrintable(document.partHashes().join(u',')));
        } else if (what.startsWith(u'\'')) {
            Bench::type(document, what.mid(1));
        } else if (what.startsWith(u'^')) {
            Bench::press(document, what.mid(1));
        } else {
            const int space = int(what.indexOf(u' '));
            document.run(what.left(space), space < 0 ? QVariantMap() : QJsonDocument::fromJson(what.mid(space + 1).toUtf8()).object().toVariantMap());
        }
        QTest::qWait(what.startsWith(u'?') ? 0 : 400);
    }
    return 0;
}

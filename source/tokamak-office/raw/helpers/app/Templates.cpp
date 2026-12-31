// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Templates.h"
#include "engine/EngineProcess.h"
#include "engine/FileFormats.h"

#include <KLazyLocalizedString>
#include <KLocalizedString>
#include <QCoreApplication>
#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QLocale>
#include <QStandardPaths>

namespace
{
// Made by packaging/templates/make.py.
struct Shipped {
    const char *id;
    KLazyLocalizedString name;
    KLazyLocalizedString group;
};
const QList<Shipped> &shipped()
{
    static const QList<Shipped> list{
        {"letter.ott", kli18n("Letter"), kli18n("Letters")},
        {"formal-letter.ott", kli18n("Formal Letter"), kli18n("Letters")},
        {"cv.ott", kli18n("CV"), kli18n("Work")},
        {"report.ott", kli18n("Report"), kli18n("Work")},
        {"meeting-notes.ott", kli18n("Meeting Notes"), kli18n("Work")},
        {"essay.ott", kli18n("Essay"), kli18n("School")},
        {"flyer.ott", kli18n("Flyer"), kli18n("Home")},
        {"invoice.ots", kli18n("Invoice"), kli18n("Work")},
        {"project-plan.ots", kli18n("Project Plan"), kli18n("Work")},
        {"budget.ots", kli18n("Monthly Budget"), kli18n("Home")},
        {"calendar.ots", kli18n("Year Calendar"), kli18n("Home")},
        {"timetable.ots", kli18n("Timetable"), kli18n("School")},
        {"gradebook.ots", kli18n("Gradebook"), kli18n("School")},
        {"plain-slides.otp", kli18n("Plain Slides"), kli18n("Slides")},
        {"dark-slides.otp", kli18n("Dark Slides"), kli18n("Slides")},
        {"color-slides.otp", kli18n("Color Slides"), kli18n("Slides")},
        {"photo-slides.otp", kli18n("Photo Slides"), kli18n("Slides")},
    };
    return list;
}

// Beside the application, wherever it was installed to, or among the system's.
QString shippedFolder()
{
    const QString beside = QCoreApplication::applicationDirPath() + QStringLiteral("/../share/tokamakoffice/templates");
    return QFileInfo::exists(beside) ? QDir::cleanPath(beside)
                                     : QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("tokamakoffice/templates"), QStandardPaths::LocateDirectory);
}
QString ownFolder() { return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/templates"); }

const QStringList endings{QStringLiteral("*.ott"), QStringLiteral("*.ots"), QStringLiteral("*.otp"), QStringLiteral("*.odt"), QStringLiteral("*.ods"), QStringLiteral("*.odp"),
                          QStringLiteral("*.dotx"), QStringLiteral("*.xltx"), QStringLiteral("*.potx")};

// "l10n/en-US/styles/modern.ott" and "presnt/Metropolis.otp" as "Modern", "Metropolis".
QString titled(QString name)
{
    name.replace(QLatin1Char('_'), QLatin1Char(' '));
    if (!name.isEmpty()) name[0] = name[0].toUpper();
    return name;
}
}

Templates::Templates(QObject *parent)
    : QObject(parent)
{
    lookAgain();
}

void Templates::lookAgain()
{
    QVariantList all;
    const auto add = [&all](const QString &path, const QString &name, const QString &group, bool own, const char *id = "") {
        const QUrl file = QUrl::fromLocalFile(path);
        all << QVariantMap{{QStringLiteral("id"), QLatin1String(id)}, {QStringLiteral("name"), name}, {QStringLiteral("kind"), FileFormats::kindOf(file)},
                           {QStringLiteral("group"), group}, {QStringLiteral("file"), file}, {QStringLiteral("own"), own}};
    };
    for (const QFileInfo &file : QDir(ownFolder()).entryInfoList(endings, QDir::Files, QDir::Name | QDir::IgnoreCase | QDir::LocaleAware))
        add(file.filePath(), file.completeBaseName(), i18nc("@title:group templates", "Yours"), true);
    const QString folder = shippedFolder();
    for (const Shipped &one : shipped())
        if (const QString path = folder + QLatin1Char('/') + QLatin1String(one.id); QFileInfo::exists(path)) add(path, one.name.toString(), one.group.toString(), false, one.id);
    // LibreOffice's, and those made in LibreOffice.
    const QString theirs = EngineProcess::libreOfficePath() + QStringLiteral("/../share/template/common");
    const QString made = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/libreoffice/4/user/template");
    for (const QString &place : {made, theirs}) {
        QStringList found;
        QDirIterator files(place, endings, QDir::Files, QDirIterator::Subdirectories);
        while (files.hasNext()) {
            const QString path = QDir::cleanPath(files.next()), inside = path.mid(QDir::cleanPath(place).size());
            // What its wizards use, and what is only for another language.
            if (inside.startsWith(QLatin1String("/internal/")) || inside.startsWith(QLatin1String("/wizard/"))) continue;
            if (inside.startsWith(QLatin1String("/l10n/")) && !QFileInfo(path).fileName().startsWith(QLocale().name().section(QLatin1Char('_'), 0, 0) + QLatin1Char('_'))) continue;
            found << path;
        }
        found.sort(Qt::CaseInsensitive);
        for (const QString &path : std::as_const(found)) add(path, titled(QFileInfo(path).completeBaseName()), i18nc("@title:group templates", "From LibreOffice"), false);
    }
    m_all = all;
    Q_EMIT changed();
}

QString Templates::nameFor(const QString &typed)
{
    QString name = typed.simplified();
    name.replace(QLatin1Char('/'), QStringLiteral("∕"));
    while (name.startsWith(QLatin1Char('.'))) name.remove(0, 1);
    return name.left(80);
}

QUrl Templates::fileFor(const QString &name, OfficeDocument::Kind kind)
{
    static const char *const extensions[] = {"ott", "ots", "otp", "otp"};
    QDir().mkpath(ownFolder());
    return QUrl::fromLocalFile(QStringLiteral("%1/%2.%3").arg(ownFolder(), nameFor(name), QLatin1String(extensions[qBound(0, int(kind), 3)])));
}

bool Templates::contains(const QString &typed) const
{
    const QString name = nameFor(typed);
    return std::any_of(m_all.begin(), m_all.end(), [&](const QVariant &one) {
        const QVariantMap map = one.toMap();
        return map.value(QStringLiteral("own")).toBool() && map.value(QStringLiteral("name")).toString().compare(name, Qt::CaseInsensitive) == 0;
    });
}

void Templates::remove(const QUrl &file)
{
    if (QFileInfo(file.toLocalFile()).path() == ownFolder()) QFile::remove(file.toLocalFile());
    lookAgain();
}

void Templates::rename(const QUrl &file, const QString &name)
{
    const QFileInfo info(file.toLocalFile());
    if (info.path() == ownFolder() && !nameFor(name).isEmpty() && !contains(name)) QFile::rename(info.filePath(), info.path() + QLatin1Char('/') + nameFor(name) + QLatin1Char('.') + info.suffix());
    lookAgain();
}

// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SystemInfo.h"
#include "Instance.h"
#include "engine/EngineProcess.h"

#include <KUser>
#include <QClipboard>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QLocale>
#include <QProcess>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QSysInfo>

namespace
{
bool s_restarting = false;

// Run as QCoreApplication goes, after the engine and its Settings, which
// write down the documents open for --reopen to read, are gone.
void startAgain()
{
    if (!s_restarting) return;
    Instance::leave();
    // By its own name, unless an update has put another in its place.
    const QString running = QStringLiteral("/proc/self/exe"), self = QFile::symLinkTarget(running);
    QProcess::startDetached(QFile::exists(self) ? self : running, {QStringLiteral("--reopen")});
}
}

SystemInfo *SystemInfo::instance()
{
    static SystemInfo one;
    return &one;
}

QVariantList SystemInfo::colorSchemes()
{
    QVariantList list;
    QStringList seen;
    for (const QString &folder : QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, QStringLiteral("color-schemes"), QStandardPaths::LocateDirectory)) {
        for (const QFileInfo &info : QDir(folder).entryInfoList({QStringLiteral("*.colors")}, QDir::Files, QDir::Name)) {
            // The id is the file's name as main.cpp looks it up, dots and all.
            const QString id = info.completeBaseName();
            if (seen.contains(id)) continue;
            seen << id;
            // QSettings reads [General] as the file's top level: its Name is "Name", in the person's
            // language first. A name with a comma comes back as a list.
            QSettings scheme(info.absoluteFilePath(), QSettings::IniFormat);
            const auto read = [&scheme](const QString &key) { return scheme.value(key).toStringList().join(QStringLiteral(", ")); };
            QString name;
            for (const QString &language : QLocale().uiLanguages(QLocale::TagSeparator::Underscore)) {
                name = read(QStringLiteral("Name[%1]").arg(language));
                if (name.isEmpty()) name = read(QStringLiteral("Name[%1]").arg(language.section(QLatin1Char('_'), 0, 0)));
                if (!name.isEmpty() || language.startsWith(QLatin1String("en"))) break;
            }
            if (name.isEmpty()) name = read(QStringLiteral("Name"));
            list << QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("name"), name.isEmpty() ? id : name}};
        }
    }
    return list;
}

QString SystemInfo::libreOffice()
{
    // What its own About shows; the versionrc beside its libraries does not say it on every system.
    static const QString version = [] {
        QFile registry(EngineProcess::libreOfficePath() + QStringLiteral("/../share/registry/main.xcd"));
        if (!registry.open(QIODevice::ReadOnly)) return QString();
        const QByteArray all = registry.readAll();
        static const QRegularExpression value(QStringLiteral("<value>([^<]*)</value>"));
        const qsizetype at = all.indexOf("ooSetupVersionAboutBox\">");
        return at < 0 ? QString() : value.match(QString::fromUtf8(all.mid(at, 300))).captured(1);
    }();
    return QStringLiteral("LibreOffice %1").arg(version).trimmed();
}

QString SystemInfo::userName()
{
    const KUser user;
    const QString name = user.property(KUser::FullName).toString();
    return name.isEmpty() ? user.loginName() : name;
}

QString SystemInfo::initialsOf(const QString &name)
{
    QString initials;
    for (const QString &word : name.split(QLatin1Char(' '), Qt::SkipEmptyParts)) initials += word.at(0).toUpper();
    return initials;
}

QString SystemInfo::copyReport()
{
    const QStringList lines{
        QStringLiteral("Tokamak Office %1").arg(QCoreApplication::applicationVersion()),
        libreOffice(),
        QStringLiteral("Qt %1 (built against %2)").arg(QString::fromLatin1(qVersion()), QStringLiteral(QT_VERSION_STR)),
        QStringLiteral("%1, kernel %2 %3").arg(QSysInfo::prettyProductName(), QSysInfo::kernelVersion(), QSysInfo::currentCpuArchitecture()),
        QStringLiteral("Window system: %1").arg(QGuiApplication::platformName()),
        QStringLiteral("Language: %1").arg(QLocale().name()),
    };
    const QString text = lines.join(QLatin1Char('\n'));
    QGuiApplication::clipboard()->setText(text);
    return text;
}

bool SystemInfo::restarting()
{
    return s_restarting;
}

void SystemInfo::setRestarting(bool restart)
{
    if (s_restarting == restart) return;
    [[maybe_unused]] static const bool added = (qAddPostRoutine(startAgain), true);
    s_restarting = restart;
    Q_EMIT instance()->restartingChanged();
}

bool SystemInfo::shares() const
{
    const QStringList places = qmlEngine(this)->importPathList();
    return std::any_of(places.begin(), places.end(), [](const QString &place) { return QFileInfo::exists(place + QStringLiteral("/org/kde/purpose/qmldir")); });
}

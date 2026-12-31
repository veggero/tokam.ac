// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Instance.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QUrl>

namespace
{
const QString service = QStringLiteral("love.nicco.tokamakoffice");
const QString path = QStringLiteral("/love/nicco/tokamakoffice");
const QString interface = QStringLiteral("org.freedesktop.Application");
const QStringList actions{QStringLiteral("new-text"), QStringLiteral("new-spreadsheet"), QStringLiteral("new-presentation")};

// The leave to come to the front goes along with what is asked: the window's next activation spends it.
void take(const QVariantMap &platform)
{
    const QByteArray token = platform.value(QStringLiteral("activation-token")).toString().toUtf8();
    if (!token.isEmpty()) qputenv("XDG_ACTIVATION_TOKEN", token);
}
}

Instance *Instance::instance()
{
    static Instance one;
    return &one;
}

bool Instance::handOver(const QVariantMap &request)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) return false;
    bus.registerObject(path, this, QDBusConnection::ExportScriptableSlots);
    if (bus.registerService(service)) return false;

    const QVariantMap platform{{QStringLiteral("activation-token"), qEnvironmentVariable("XDG_ACTIVATION_TOKEN")}};
    const auto say = [&](const QString &method, const QVariantList &arguments) {
        QDBusMessage message = QDBusMessage::createMethodCall(service, path, interface, method);
        message.setArguments(arguments + QVariantList{platform});
        return bus.call(message, QDBus::Block, 5000).type() == QDBusMessage::ReplyMessage;
    };
    const QStringList files = QUrl::toStringList(request.value(QStringLiteral("files")).value<QList<QUrl>>());
    const QUrl from = request.value(QStringLiteral("template")).toUrl();
    const int kind = request.value(QStringLiteral("kind"), -1).toInt();
    // One that hangs answers nothing: this one goes on by itself then.
    if (files.isEmpty() && from.isEmpty() && kind < 0) return say(QStringLiteral("Activate"), {});
    bool said = true;
    if (!files.isEmpty()) said = say(QStringLiteral("Open"), {files});
    if (said && !from.isEmpty()) said = say(QStringLiteral("ActivateAction"), {QStringLiteral("new-from"), QVariant(QVariantList{from.toString()})});
    if (said && kind >= 0) said = say(QStringLiteral("ActivateAction"), {actions.value(kind), QVariant(QVariantList())});
    return said;
}

void Instance::leave()
{
    QDBusConnection::sessionBus().unregisterService(service);
}

void Instance::Activate(const QVariantMap &platform)
{
    take(platform);
    Q_EMIT asked({});
}

void Instance::Open(const QStringList &files, const QVariantMap &platform)
{
    take(platform);
    Q_EMIT asked({{QStringLiteral("files"), QVariant::fromValue(QUrl::fromStringList(files))}, {QStringLiteral("kind"), -1}});
}

void Instance::ActivateAction(const QString &action, const QVariantList &parameters, const QVariantMap &platform)
{
    take(platform);
    if (action == QLatin1String("new-from")) Q_EMIT asked({{QStringLiteral("template"), QUrl(parameters.value(0).toString())}, {QStringLiteral("kind"), -1}});
    else Q_EMIT asked({{QStringLiteral("kind"), actions.indexOf(action)}});
}

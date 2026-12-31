// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "AppNotifier.h"
#include "FileManager.h"

#include <KLocalizedString>
#include <KShell>
#include <QDesktopServices>
#include <QFileInfo>
#include <QTimer>

namespace
{
const QString showInFolder = QStringLiteral("showInFolder"), openFile = QStringLiteral("openFile");
int idOf(const QVariantMap &message) { return message.value(QStringLiteral("id")).toInt(); }
}

AppNotifier *AppNotifier::instance()
{
    return appSingleton([] { return new AppNotifier; });
}

QVariantList AppNotifier::messages() const
{
    QVariantList shown;
    for (const QVariant &message : m_messages) {
        const QObject *owner = m_owners.value(idOf(message.toMap()));
        if (!owner || owner == m_shownDocument) shown << message;
    }
    return shown;
}

void AppNotifier::setShownDocument(QObject *document)
{
    if (m_shownDocument == document) return;
    m_shownDocument = document;
    Q_EMIT messagesChanged();
}

QVariantMap AppNotifier::action(const QString &text, const QString &icon, const QString &key, const QString &arg, bool keeps)
{
    return {{QStringLiteral("text"), text}, {QStringLiteral("icon"), icon}, {QStringLiteral("key"), key}, {QStringLiteral("arg"), arg}, {QStringLiteral("keeps"), keeps}};
}

int AppNotifier::post(Severity severity, const QString &title, const QString &detail, const QVariantList &actions, QObject *document)
{
    const QString logged = detail.isEmpty() ? title : title + QStringLiteral(": ") + detail;
    if (severity == Info) qInfo("%s", qPrintable(logged));
    else qWarning("%s", qPrintable(logged));

    const int id = m_nextId++;
    if (document) {
        m_owners.insert(id, document);
        connect(document, &QObject::destroyed, this, [this, id] { dismiss(id); });
    }
    m_messages << QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("severity"), severity}, {QStringLiteral("title"), title},
                              {QStringLiteral("detail"), detail}, {QStringLiteral("transient"), severity == Info}, {QStringLiteral("actions"), actions}};
    if (severity == Info) QTimer::singleShot(actions.isEmpty() ? infoTimeout() : actionTimeout(), this, [this, id] { dismiss(id); });
    Q_EMIT messagesChanged();
    Q_EMIT posted(id);
    return id;
}

int AppNotifier::written(const QString &title, const QString &path, QObject *document, bool opens)
{
    QVariantList actions{action(i18n("Show in Folder"), QStringLiteral("document-open-folder"), showInFolder, path)};
    if (opens) actions.prepend(action(i18n("Open"), QStringLiteral("document-open"), openFile, path));
    return post(Info, title, i18n("Written in %1.", KShell::tildeCollapse(QFileInfo(path).absolutePath())), actions, document);
}

void AppNotifier::invokeAction(int id, int at)
{
    for (const QVariant &entry : std::as_const(m_messages)) {
        const QVariantMap message = entry.toMap();
        if (idOf(message) != id) continue;
        const QVariantMap action = message.value(QStringLiteral("actions")).toList().value(at).toMap();
        const QString key = action.value(QStringLiteral("key")).toString(), arg = action.value(QStringLiteral("arg")).toString();
        QObject *document = m_owners.value(id);
        // Gone before the signal: whoever hears it may post messages of its own.
        if (!action.value(QStringLiteral("keeps")).toBool()) dismiss(id);
        if (key == showInFolder) FileManager::show(arg);
        else if (key == openFile) QDesktopServices::openUrl(QUrl::fromLocalFile(arg));
        else if (!key.isEmpty()) Q_EMIT actionInvoked(key, arg, document);
        return;
    }
}

bool AppNotifier::shows(int id) const
{
    return std::any_of(m_messages.begin(), m_messages.end(), [id](const QVariant &message) { return idOf(message.toMap()) == id; });
}

void AppNotifier::dismiss(int id)
{
    m_owners.remove(id);
    if (m_messages.removeIf([id](const QVariant &message) { return idOf(message.toMap()) == id; })) Q_EMIT messagesChanged();
}

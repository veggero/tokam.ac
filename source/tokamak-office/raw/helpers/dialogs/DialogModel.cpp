// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DialogModel.h"

#include <QRegularExpression>
#include <QTimer>

static QString str(const QVariantMap &map, QLatin1StringView key) { return map.value(key).toString(); }

DialogModel::DialogModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

QVariant DialogModel::data(const QModelIndex &index, int role) const
{
    DialogWindow *window = m_windows.value(index.row());
    if (!window) return {};
    return role == Qt::UserRole ? QVariant::fromValue(window) : role == Qt::UserRole + 1 ? QVariant(int(window->kind())) : QVariant();
}

void DialogModel::setDocument(OfficeDocument *document)
{
    if (document == m_document) return;
    if (m_document) m_document->disconnect(this);
    clear();
    m_document = document;
    if (document) {
        connect(document, &OfficeDocument::dialogMessage, this, &DialogModel::readDialog);
        connect(document, &OfficeDocument::windowMessage, this, &DialogModel::readWindow);
        // Its engine has ended, and its dialogs with it.
        connect(document, &OfficeDocument::statusChanged, this, [this] {
            if (m_document->status() != OfficeDocument::Ready) clear();
        });
    }
    Q_EMIT documentChanged();
}

DialogWindow *DialogModel::window(const QString &id) const
{
    for (DialogWindow *window : m_windows)
        if (window->id() == id) return window;
    return nullptr;
}

DialogWindow *DialogModel::under(DialogWindow *window) const
{
    for (qsizetype i = m_windows.indexOf(window) - 1; i >= 0; --i)
        if (m_windows.at(i)->kind() == DialogWindow::Dialog || m_windows.at(i)->kind() == DialogWindow::Picture) return m_windows.at(i);
    return nullptr;
}

void DialogModel::add(DialogWindow *window)
{
    beginInsertRows({}, count(), count());
    m_windows.append(window);
    endInsertRows();
    Q_EMIT countChanged();
}

void DialogModel::remove(const QString &id)
{
    const auto at = m_windows.indexOf(window(id));
    if (at < 0) return;
    beginRemoveRows({}, int(at), int(at));
    DialogWindow *gone = m_windows.takeAt(at);
    endRemoveRows();
    gone->deleteLater();
    Q_EMIT countChanged();
}

void DialogModel::clear()
{
    while (!m_windows.isEmpty()) remove(m_windows.last()->id());
}

void DialogModel::readDialog(const QVariantMap &message)
{
    const QString sort = str(message, QLatin1String("jsontype"));
    // The bars, side panels and lines of LibreOffice's own window are not shown: the application has its own.
    if (sort != QLatin1String("dialog") && sort != QLatin1String("popup") && sort != QLatin1String("menu")) return;
    const QString id = str(message, QLatin1String("id")), action = str(message, QLatin1String("action"));
    DialogWindow *open = window(id);
    if (action == QLatin1String("close")) {
        if (id == m_answered) m_answered.clear();
        return remove(id);
    }
    if (action == QLatin1String("update")) {
        const QVariantMap control = message.value(QStringLiteral("control")).toMap();
        if (open) open->update(control);
        // LibreOffice's window that picks a colour comes up without a word of what is in it, and holds the others until it
        // is answered. All it tells is what changes, this among them.
        else if (str(control, QLatin1String("id")) == QLatin1String("hexEntry")) {
            const QColor color(QLatin1Char('#') + str(control, QLatin1String("text")));
            m_shown = color;
            if (id != m_answered) Q_EMIT colorAsked(id, color);
            else if (color == m_picked) endColor(true);
        }
        return;
    }
    if (action == QLatin1String("action")) {
        if (open) open->act(message.value(QStringLiteral("data")).toMap());
        return;
    }
    if (open) return open->read(message);
    const QString type = str(message, QLatin1String("type"));
    // Parts of a popup come before it, without being one.
    if (type == QLatin1String("container") || !message.contains(QStringLiteral("children"))) return;
    const auto kind = type == QLatin1String("dropdown") ? DialogWindow::Menu
        : type == QLatin1String("modalpopup")           ? DialogWindow::Popup
        : type.endsWith(QLatin1String("box"))           ? DialogWindow::Question
                                                        : DialogWindow::Dialog;
    auto *window = new DialogWindow(this, id, kind);
    window->read(message);
    add(window);
}

void DialogModel::readWindow(const QVariantMap &message)
{
    const QString id = str(message, QLatin1String("id")), action = str(message, QLatin1String("action"));
    const auto numbers = [&message](QLatin1StringView key) {
        QList<int> out;
        const QStringList parts = str(message, key).split(QLatin1Char(','));
        for (const QString &part : parts) out.append(part.trimmed().toInt());
        return out;
    };
    // The others are the side panel and what popups are drawn in, which come described.
    if (action == QLatin1String("created") && str(message, QLatin1String("type")) == QLatin1String("dialog") && !window(id)) {
        auto *window = new DialogWindow(this, id, DialogWindow::Picture);
        window->setTitle(str(message, QLatin1String("title")));
        const QList<int> size = numbers(QLatin1String("size"));
        if (size.size() == 2) window->setSize(QSize(size.at(0), size.at(1)));
        return add(window);
    }
    DialogWindow *open = window(id);
    if (!open || open->kind() != DialogWindow::Picture) return;
    if (action == QLatin1String("close")) {
        remove(id);
    } else if (action == QLatin1String("title_changed")) {
        open->setTitle(str(message, QLatin1String("title")));
    } else if (action == QLatin1String("size_changed")) {
        const QList<int> size = numbers(QLatin1String("size"));
        if (size.size() == 2) open->setSize(QSize(size.at(0), size.at(1)));
    } else if (action == QLatin1String("invalidate")) {
        const QList<int> r = numbers(QLatin1String("rectangle"));
        Q_EMIT open->invalidated(r.size() == 4 ? QRect(r.at(0), r.at(1), r.at(2), r.at(3)) : QRect(QPoint(), open->size()));
    }
}

DialogControl *DialogModel::findControl(const QString &name) const
{
    for (auto window = m_windows.crbegin(); window != m_windows.crend(); ++window)
        if (DialogControl *control = (*window)->find(name)) return control;
    return nullptr;
}

void DialogModel::send(const QString &window, const QVariantMap &event)
{
    Q_EMIT sent(window, event);
    if (m_document) m_document->dialogEvent(window, event);
}

void DialogModel::answerColor(const QString &window, const QColor &color)
{
    m_answered = window;
    m_picked = color;
    if (color.isValid() && color != m_shown) sayColor(3);
    else endColor(color.isValid());
}

// It may be busy with itself still, and not hear: OK follows once it says the colour back.
void DialogModel::sayColor(int times)
{
    if (times == 0) return endColor(true);
    send(m_answered, {{QStringLiteral("id"), QStringLiteral("hexEntry")}, {QStringLiteral("cmd"), QStringLiteral("change")}, {QStringLiteral("data"), m_picked.name().mid(1)}, {QStringLiteral("type"), QStringLiteral("edit")}});
    QTimer::singleShot(400, this, [this, times, window = m_answered, color = m_picked] { if (window == m_answered && color == m_picked) sayColor(times - 1); });
}

void DialogModel::endColor(bool taken)
{
    m_picked = QColor();
    send(m_answered, {{QStringLiteral("id"), taken ? QStringLiteral("ok") : QStringLiteral("cancel")}, {QStringLiteral("cmd"), QStringLiteral("click")}, {QStringLiteral("data"), taken ? QStringLiteral("1") : QStringLiteral("0")}, {QStringLiteral("type"), QStringLiteral("responsebutton")}});
}

void DialogModel::closePicture(const QString &window)
{
    if (m_document) m_document->closeWindow(window);
}

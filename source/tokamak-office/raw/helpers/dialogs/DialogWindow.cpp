// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DialogWindow.h"
#include "DialogModel.h"

namespace
{
// What LibreOffice calls the answers of a dialog.
enum Response { Cancel = 0, Ok = 1, Yes = 2, Close = 7, Help = 10 };
QString str(const QVariantMap &map, QLatin1StringView key) { return map.value(key).toString(); }
}

DialogWindow::DialogWindow(DialogModel *model, const QString &id, Kind kind)
    : QObject(model)
    , m_model(model)
    , m_id(id)
    , m_kind(kind)
{
    QQmlEngine::setObjectOwnership(this, QQmlEngine::CppOwnership);
}

void DialogWindow::setTitle(const QString &title)
{
    if (title == m_title) return;
    m_title = title;
    Q_EMIT titleChanged();
}

void DialogWindow::setSize(QSize size)
{
    if (size == m_size) return;
    m_size = size;
    Q_EMIT sizeChanged();
}

void DialogWindow::read(const QVariantMap &json)
{
    if (!m_content) {
        m_name = str(json, QLatin1String("dialogid"));
        m_modal = str(json, QLatin1String("type")) != QLatin1String("modelessdialog");
        m_ownerName = str(json, QLatin1String("popupParent"));
        // One that a popup opens belongs to its list of commands.
        m_owner = m_model->findControl(m_ownerName == QLatin1String("_POPOVER_") ? QStringLiteral("menu") : m_ownerName);
        m_place = QPoint(json.value(QStringLiteral("posx")).toInt(), json.value(QStringLiteral("posy")).toInt());
    }
    setTitle(str(json, QLatin1String("title")));
    m_responses.clear();
    const QVariantList responses = json.value(QStringLiteral("responses")).toList();
    for (const QVariant &each : responses) m_responses.insert(str(each.toMap(), QLatin1String("id")), each.toMap().value(QStringLiteral("response")));
    m_collapsed = str(json, QLatin1String("collapsed")) == QLatin1String("true");

    // All that is inside, as one box.
    QVariantMap content{{QStringLiteral("id"), QString()}, {QStringLiteral("type"), QStringLiteral("container")}, {QStringLiteral("vertical"), true}};
    QVariantList children;
    const QVariantList inside = json.value(QStringLiteral("children")).toList();
    for (const QVariant &each : inside) {
        const QVariantMap child = DialogControl::tidy(each.toMap());
        if (!child.isEmpty()) children.append(child);
    }
    content[QStringLiteral("children")] = children;
    if (!m_content) m_content = new DialogControl(this, nullptr, QString(), QStringLiteral("container"));
    m_content->read(content, false);
    // It would show a panel of LibreOffice's window.
    if (DialogControl *styles = m_name == QLatin1String("RubyDialog") ? find(QStringLiteral("styles")) : nullptr) styles->act({{QStringLiteral("action_type"), QStringLiteral("hide")}});
    if (!m_wanted) m_wanted = find(str(json, QLatin1String("init_focus_id")));
    arrange();
}

void DialogWindow::update(const QVariantMap &json)
{
    const QVariantMap control = DialogControl::tidy(json);
    const QString name = str(json, QLatin1String("id"));
    if (name.isEmpty() || control.isEmpty()) return;
    // Two pages may call a control the same; the one with more of what is said is meant.
    const QString type = str(control, QLatin1String("type"));
    DialogControl *found = nullptr;
    for (auto it = m_controls.constFind(name); it != m_controls.cend() && it.key() == name; ++it)
        if ((*it)->type() == type) found = *it;
    if (!found) return;
    found->read(control, true);
    arrangeSoon();
}

void DialogWindow::act(const QVariantMap &data)
{
    const QString name = str(data, QLatin1String("control_id"));
    // Two pages may call a control the same: where one is already in sight, it is that one LibreOffice means.
    if (str(data, QLatin1String("action_type")) == QLatin1String("show"))
        for (auto it = m_controls.constFind(name); it != m_controls.cend() && it.key() == name; ++it)
            if ((*it)->visible()) return;
    if (DialogControl *control = find(name)) control->act(data);
    else if (name == QLatin1String("__DIALOG__") && str(data, QLatin1String("action_type")) == QLatin1String("setText")) setTitle(str(data, QLatin1String("text")));
}

DialogControl *DialogWindow::find(const QString &name) const
{
    return name.isEmpty() ? nullptr : m_controls.value(name);
}

void DialogWindow::wantFocus(DialogControl *control)
{
    const auto told = m_told.indexOf(control);
    if (told >= 0) {
        m_told.remove(0, told + 1);
        return;
    }
    m_wanted = control;
    Q_EMIT control->focusWanted();
}

void DialogWindow::forget(DialogControl *control)
{
    m_told.removeAll(control);
    m_controls.remove(control->name(), control);
    m_buttons.removeAll(control);
    const auto children = control->children();
    for (DialogControl *child : children) forget(child);
}

void DialogWindow::arrangeSoon()
{
    if (m_arranging) return;
    m_arranging = true;
    QMetaObject::invokeMethod(this, &DialogWindow::arrange, Qt::QueuedConnection);
}

void DialogWindow::arrange()
{
    m_arranging = false;
    if (!m_content) return;
    // The row of buttons that answer the dialog leaves the content for the bottom of the window.
    DialogControl *row = nullptr;
    const std::function<void(DialogControl *)> look = [&](DialogControl *control) {
        if (control->type() == QLatin1String("buttonbox")) {
            const auto children = control->children();
            static const QStringList names{QStringLiteral("ok"), QStringLiteral("cancel"), QStringLiteral("close"), QStringLiteral("finish")};
            if (std::any_of(children.begin(), children.end(), [this](DialogControl *child) { return names.contains(child->name()) || (!child->name().isEmpty() && m_responses.contains(child->name())); }) || control->name().contains(QLatin1String("action_area"))) row = control;
            return;
        }
        const auto children = control->children();
        for (DialogControl *child : children) look(child);
    };
    look(m_content);
    const bool ends = m_kind == Dialog || m_kind == Question;
    m_buttons = row && ends ? row->children() : QList<DialogControl *>();
    m_default = nullptr;
    for (DialogControl *button : std::as_const(m_buttons))
        if (button->values().value(QStringLiteral("has_default")).toBool() || (!m_default && response(button) == Ok)) m_default = button;
    if (row) row->setEnds(ends);

    m_pages = nullptr;
    QList<DialogControl *> shown;
    DialogControl *at = m_content;
    while (at) {
        shown.clear();
        const auto children = at->children();
        for (DialogControl *child : children)
            if (child->visible() && child != row && !child->isEmpty()) shown.append(child);
        if (shown.size() != 1) break;
        at = shown.first();
        if (at->type() == QLatin1String("tabcontrol")) {
            m_pages = at;
            break;
        }
    }
    m_content->arrange(m_content, m_content, true);
    m_content->settle();
    Q_EMIT contentChanged();
}

int DialogWindow::response(DialogControl *button) const
{
    return button && m_responses.contains(button->name()) ? m_responses.value(button->name()).toInt() : -1;
}

void DialogWindow::send(const QString &name, const QString &command, const QVariant &data, const QString &type)
{
    m_model->send(m_id, {{QStringLiteral("id"), name}, {QStringLiteral("cmd"), command}, {QStringLiteral("data"), data.toString()}, {QStringLiteral("type"), type}});
}

void DialogWindow::click(DialogControl *button)
{
    const int answer = response(button);
    if (answer >= 0) send(button->name(), QStringLiteral("click"), answer, QStringLiteral("responsebutton"));
    else button->send(QStringLiteral("click"));
}

DialogControl *DialogWindow::clearGroup(DialogControl *radio)
{
    DialogControl *before = nullptr;
    const QString group = radio->values().value(QStringLiteral("group")).toString();
    for (DialogControl *other : std::as_const(m_controls))
        if (other != radio && other->type() == radio->type() && other->checked() && other->values().value(QStringLiteral("group")).toString() == group) (before = other)->uncheck();
    return before;
}

void DialogWindow::accept()
{
    if (m_default && m_default->enabled() && m_default->visible()) click(m_default);
}

void DialogWindow::choose(const QString &line)
{
    send(QStringLiteral("__MENU__"), QStringLiteral("select"), line, QStringLiteral("menu"));
}

void DialogWindow::close()
{
    if (m_kind == Popup || m_kind == Menu) return send(QStringLiteral("__POPOVER__"), QStringLiteral("close"), {}, QStringLiteral("popover"));
    if (m_kind == Picture) return m_model->closePicture(m_id);
    // By its own button where there is one, for what it does before; by OK where there is nothing else to answer.
    // One that is hidden may be gone in LibreOffice.
    bool other = false;
    for (const int answer : {Cancel, Close, Ok}) {
        if (answer == Ok && other) break;
        for (DialogControl *button : std::as_const(m_buttons)) {
            if (response(button) != answer) continue;
            if (button->visible() && button->enabled()) return click(button);
            other = true;
        }
    }
    send(QStringLiteral("__DIALOG__"), QStringLiteral("close"), {}, QStringLiteral("dialog"));
}

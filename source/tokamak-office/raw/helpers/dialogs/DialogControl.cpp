// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DialogControl.h"
#include "DialogWindow.h"
#include "LokKeys.h"

#include <QLocale>
#include <QRegularExpression>
#include <QUrl>
#include <cmath>

namespace
{
QString str(const QVariantMap &map, QLatin1StringView key) { return map.value(key).toString(); }
// LibreOffice says some truths as words.
bool yes(const QVariantMap &map, QLatin1StringView key, bool otherwise = false) { return map.contains(key) ? map.value(key).toString() == QLatin1String("true") : otherwise; }
bool isOneOf(const QString &type, std::initializer_list<QLatin1StringView> types) { return std::find(types.begin(), types.end(), type) != types.end(); }
bool isField(const QString &type)
{
    return isOneOf(type, {QLatin1String("edit"), QLatin1String("multilineedit"), QLatin1String("formattedfield"), QLatin1String("spinfield"), QLatin1String("metricfield"), QLatin1String("datefield"), QLatin1String("date"),
                          QLatin1String("time"), QLatin1String("timefield"), QLatin1String("listbox"), QLatin1String("combobox"), QLatin1String("menubutton"), QLatin1String("treelistbox"), QLatin1String("iconview"), QLatin1String("slider")});
}
// "~Name" as "&Name", an "&" of its own that could be one as two, and "< Back" without its arrow.
QString mnemonic(QString text)
{
    static const QRegularExpression own(QStringLiteral("&(?=[\\w&])")), arrow(QStringLiteral("^<+ | >+$")), twice(QStringLiteral("\\b(\\w{3,}) \\1\\b"));
    // It puts "values" and "values equal to" together.
    text.replace(own, QStringLiteral("&&")).remove(arrow).replace(twice, QStringLiteral("\\1"));
    const auto mark = text.indexOf(QLatin1Char('~'));
    if (mark < 0) return text;
    // One before a line of dots or dashes is for nobody.
    if (mark + 1 < text.size() && text.at(mark + 1).isLetterOrNumber()) text[mark] = QLatin1Char('&');
    else text.remove(mark, 1);
    return text;
}
}

QVariant DialogParts::data(const QModelIndex &index, int role) const
{
    return index.isValid() && role == Qt::UserRole ? QVariant::fromValue(m_parts.value(index.row())) : QVariant();
}

void DialogParts::replace(const QList<DialogControl *> &parts)
{
    qsizetype top = 0, bottom = 0;
    while (top < m_parts.size() && top < parts.size() && m_parts.at(top) == parts.at(top)) ++top;
    while (bottom < m_parts.size() - top && bottom < parts.size() - top && m_parts.at(m_parts.size() - 1 - bottom) == parts.at(parts.size() - 1 - bottom)) ++bottom;
    if (m_parts.size() - top - bottom > 0) {
        beginRemoveRows({}, int(top), int(m_parts.size() - bottom - 1));
        m_parts.remove(top, m_parts.size() - top - bottom);
        endRemoveRows();
    }
    if (parts.size() - top - bottom > 0) {
        beginInsertRows({}, int(top), int(parts.size() - bottom - 1));
        m_parts = parts;
        endInsertRows();
    }
}

DialogControl::DialogControl(DialogWindow *window, DialogControl *parent, const QString &name, const QString &type)
    : QObject(parent ? static_cast<QObject *>(parent) : window)
    , m_window(window)
    , m_parent(parent)
    , m_name(name)
    , m_type(type)
{
    m_settle.setSingleShot(true);
    m_settle.setInterval(700);
    connect(&m_settle, &QTimer::timeout, this, [this] {
        if (m_holding && !isNumber()) finish();
    });
    QQmlEngine::setObjectOwnership(this, QQmlEngine::CppOwnership);
    QQmlEngine::setObjectOwnership(&m_rows, QQmlEngine::CppOwnership);
}

QString DialogControl::plainText() const
{
    QString text = m_text;
    if (holdsText()) return text;
    static const QRegularExpression mark(QStringLiteral("&([\\w&])"));
    return text.replace(mark, QStringLiteral("\\1"));
}

QString DialogControl::label() const
{
    const QString own = m_values.value(QStringLiteral("aria")).toMap().value(QStringLiteral("label")).toString();
    if (!own.isEmpty() && !isField(m_type)) return own;
    if (const DialogControl *by = m_window->find(str(m_values, QLatin1String("labelledBy")))) return by->plainText().remove(QRegularExpression(QStringLiteral(":$")));
    return own.isEmpty() && !holdsText() ? plainText() : own;
}

QVariantMap DialogControl::tidy(const QVariantMap &json)
{
    const QString type = str(json, QLatin1String("type"));
    QVariantMap out = json;
    // What draws the edge of a field: the field takes its place.
    if (type == QLatin1String("borderwindow")) {
        const QVariantList inside = json.value(QStringLiteral("children")).toList();
        QVariantMap child = inside.isEmpty() ? QVariantMap() : tidy(inside.first().toMap());
        if (child.isEmpty()) return {};
        for (const char *key : {"left", "top", "width", "height"})
            if (json.contains(QLatin1String(key))) child[QLatin1String(key)] = json.value(QLatin1String(key));
        if (!yes(json, QLatin1String("visible"), true)) child[QStringLiteral("visible")] = false;
        if (!yes(json, QLatin1String("enabled"), true)) child[QStringLiteral("enabled")] = false;
        return child;
    }
    if (isOneOf(type, {QLatin1String("scrollbar"), QLatin1String("scrollbarbox"), QLatin1String("control"), QLatin1String("window"), QLatin1String("headerbar"), QLatin1String("helpbutton"), QLatin1String("splitter")})
        || (type == QLatin1String("pushbutton") && str(json, QLatin1String("id")) == QLatin1String("help")))
        return {};
    // "Pick" of a page of colours, which LibreOfficeKit leaves off for good: the fields above it do the same.
    if (type == QLatin1String("pushbutton") && str(json, QLatin1String("id")) == QLatin1String("edit") && json.contains(QStringLiteral("image")) && !yes(json, QLatin1String("enabled"), true)) return {};
    // A field's own arrows, scroll bars and list.
    if (isField(type)) {
        out.remove(QStringLiteral("children"));
        return out;
    }
    QVariantList children;
    const QVariantList inside = json.value(QStringLiteral("children")).toList();
    for (const QVariant &each : inside) {
        const QVariantMap child = tidy(each.toMap());
        if (!child.isEmpty()) children.append(child);
        // Pages go by their number.
        else if (type == QLatin1String("tabcontrol")) children.append(QVariantMap{{QStringLiteral("id"), QString()}, {QStringLiteral("type"), QStringLiteral("container")}});
    }
    // A box around one thing that nothing can be said about is that thing.
    const bool box = isOneOf(type, {QLatin1String("container"), QLatin1String("grid"), QLatin1String("tabpage")});
    if (box && str(json, QLatin1String("id")).isEmpty() && yes(json, QLatin1String("visible"), true) && children.size() == 1) {
        QVariantMap child = children.first().toMap();
        for (const char *key : {"left", "top", "width", "height", "hidden"}) {
            child.remove(QLatin1String(key));
            if (json.contains(QLatin1String(key))) child[QLatin1String(key)] = json.value(QLatin1String(key));
        }
        return child;
    }
    if (!inside.isEmpty()) out[QStringLiteral("children")] = children;
    return out;
}

void DialogControl::read(const QVariantMap &json, bool update)
{
    static const QStringList apart{QStringLiteral("children"), QStringLiteral("text"), QStringLiteral("enabled"), QStringLiteral("visible"), QStringLiteral("checked"),
                                   QStringLiteral("image"), QStringLiteral("entries"), QStringLiteral("selectedEntries"), QStringLiteral("selectedCount"), QStringLiteral("id"), QStringLiteral("type")};
    QVariantMap values;
    for (auto it = json.cbegin(); it != json.cend(); ++it)
        if (!apart.contains(it.key())) values.insert(it.key(), it.value());
    if (update)
        for (const char *key : {"left", "top", "width", "height", "hidden"})
            if (m_values.contains(QLatin1String(key))) values[QLatin1String(key)] = m_values.value(QLatin1String(key));

    setEnabled(yes(json, QLatin1String("enabled"), true));
    setVisible(yes(json, QLatin1String("visible"), true));
    if (values != m_values) {
        m_values = values;
        Q_EMIT valuesChanged();
    }
    // A list only says which one it is on, further down.
    if (holdsText() && m_type != QLatin1String("listbox")) takeText(str(json, QLatin1String("text")));
    else if (!holdsText()) setText(mnemonic(str(json, QLatin1String("text"))));
    const bool checked = yes(json, QLatin1String("checked"));
    if (checked != m_checked) {
        m_checked = checked;
        Q_EMIT checkedChanged();
    }
    const QString picture = str(json, QLatin1String("image"));
    if (picture != m_drawn) {
        m_drawn = picture;
        m_picture = DialogPictures::ofDesktop(picture, isPreview() || m_name == QLatin1String("errorsentence") ? DialogPictures::Paper : m_type == QLatin1String("drawingarea") ? DialogPictures::Drawing : DialogPictures::Icon);
        Q_EMIT pictureChanged();
    }
    if (json.contains(QStringLiteral("entries"))) {
        QList<int> selected;
        const QVariantList places = json.value(QStringLiteral("selectedEntries")).toList();
        for (const QVariant &place : places) selected.append(place.toInt());
        m_rows.read(json.value(QStringLiteral("entries")).toList(), selected, json.contains(QStringLiteral("selectedEntries")));
        if (m_type == QLatin1String("listbox")) setText(m_rows.textAt(m_rows.current()));
    }
    if (m_type == QLatin1String("tabcontrol")) {
        const QVariantList tabs = json.value(QStringLiteral("tabs")).toList();
        int page = 0;
        for (int i = 0; i < tabs.size(); ++i)
            if (str(tabs.at(i).toMap(), QLatin1String("id")) == str(json, QLatin1String("selected"))) page = i;
        if (page != m_page) {
            m_page = page;
            Q_EMIT pageChanged();
        }
    }
    // A menu's lines go by names.
    if (m_type == QLatin1String("menu")) m_values[QStringLiteral("entries")] = json.value(QStringLiteral("entries"));
    if (!update || json.contains(QStringLiteral("children"))) setChildren(json.value(QStringLiteral("children")).toList());
}

void DialogControl::setChildren(const QVariantList &described)
{
    QList<DialogControl *> children, before = m_parts.all();
    for (const QVariant &each : described) {
        const QVariantMap json = each.toMap();
        const QString name = str(json, QLatin1String("id")), type = str(json, QLatin1String("type"));
        const auto same = std::find_if(before.begin(), before.end(), [&](DialogControl *old) { return old->name() == name && old->type() == type; });
        DialogControl *child = same == before.end() ? new DialogControl(m_window, this, name, type) : *same;
        if (same != before.end()) {
            before.erase(same);
        } else {
            m_window->learn(child);
            child->m_column = json.value(QStringLiteral("left")).toInt();
            child->m_span = std::max(1, json.value(QStringLiteral("width")).toInt());
        }
        child->read(json, false);
        child->m_isPage = m_type == QLatin1String("tabcontrol");
        children.append(child);
    }
    if (children == m_parts.all()) return;
    m_parts.replace(children);
    Q_EMIT childrenChanged();
    for (DialogControl *old : std::as_const(before)) {
        m_window->forget(old);
        old->deleteLater();
    }
}

void DialogControl::act(const QVariantMap &data)
{
    const QString action = str(data, QLatin1String("action_type"));
    if (action == QLatin1String("setText")) {
        const QString text = str(data, QLatin1String("text"));
        bool bare = false;
        const double value = isNumber() && !isDate() ? text.toDouble(&bare) : 0;
        // A number told by itself has lost its unit.
        if (bare) {
            m_values[QStringLiteral("value")] = value;
            Q_EMIT valuesChanged();
        }
        if (holdsText()) takeText(bare ? written(value) : text);
        else setText(mnemonic(text));
        const QStringList ends = str(data, QLatin1String("selection")).split(QLatin1Char(';'));
        if (ends.size() >= 2 && !m_typing) Q_EMIT selectionWanted(ends.at(0).toInt(), ends.at(1).toInt());
    } else if (action == QLatin1String("select")) {
        // LibreOffice has lost count of the row by the time it says it, and says -1: an update comes with it.
        const int position = data.value(QStringLiteral("position")).toInt();
        if (position >= 0 || m_type != QLatin1String("treelistbox")) m_rows.select(position);
        if (m_type == QLatin1String("listbox") || (m_type == QLatin1String("combobox") && position >= 0 && position < m_rows.count())) takeText(m_rows.textAt(position));
    } else if (action == QLatin1String("grab_focus")) {
        m_window->wantFocus(this);
    } else if (action == QLatin1String("enable") || action == QLatin1String("disable")) {
        // Everything in it is turned on or off with it, as LibreOffice does and doesn't say.
        const std::function<void(DialogControl *)> turn = [&](DialogControl *control) {
            control->setEnabled(action == QLatin1String("enable"));
            for (DialogControl *child : control->m_parts.all()) turn(child);
        };
        turn(this);
    } else if (action == QLatin1String("show") || action == QLatin1String("hide")) {
        setVisible(action == QLatin1String("show"));
        m_window->arrangeSoon();
    } else if (data.contains(QStringLiteral("image"))) {
        m_rows.setPicture(data.value(QStringLiteral("pos")).toInt(), DialogPictures::ofDesktop(str(data, QLatin1String("image")), DialogPictures::Icon).url);
    }
}

void DialogControl::setText(const QString &text)
{
    if (text == m_text) return;
    m_text = text;
    Q_EMIT textChanged();
}

void DialogControl::takeText(const QString &text)
{
    if (isNumber() && !text.isEmpty()) {
        m_unit = unitOf(text);
        m_pattern = text;
    }
    if (!m_typing) return setText(text);
    // An echo of what was typed a moment ago.
    const auto heard = m_sent.lastIndexOf(text);
    if (heard >= 0) {
        m_sent.remove(0, heard + 1);
        m_holding = false;
        return;
    }
    m_held = text;
    m_holding = text != m_text;
}

QString DialogControl::written(double value) const
{
    static const QRegularExpression parts(QStringLiteral("^[-+−]?([\\d.,]*)(.*)$"));
    const auto match = parts.match(m_pattern);
    const QString digits = match.captured(1);
    if (digits.isEmpty()) return QString::number(value, 'g', 12);
    const auto point = std::max(digits.lastIndexOf(QLatin1Char('.')), digits.lastIndexOf(QLatin1Char(',')));
    QString number = QString::number(value, 'f', point < 0 ? 0 : int(digits.size() - point - 1));
    if (point >= 0) number.replace(QLatin1Char('.'), digits.at(point));
    return number + match.captured(2);
}

void DialogControl::write(const QString &text)
{
    if (text == m_text && m_typing) return;
    m_typing = true;
    m_holding = false;
    m_text = text;
    m_settle.start();
    if (isNumber()) {
        // Half of one, "-" or nothing, is not one yet.
        const double value = isDate() ? 0 : number(text, m_unit);
        if (std::isnan(value)) return;
        m_sent.append(text);
        send(QStringLiteral("change"), isDate() ? text : QString::number(value, 'g', 12));
    } else {
        m_sent.append(text);
        send(QStringLiteral("change"), text);
    }
}

void DialogControl::finish()
{
    if (!m_typing) return;
    m_typing = false;
    m_sent.clear();
    m_settle.stop();
    if (std::exchange(m_holding, false)) {
        // Told even when it is what it was: the field has other words in it.
        m_text = m_held;
        Q_EMIT textChanged();
    }
}

void DialogControl::step(int by)
{
    finish();
    const double step = m_values.value(QStringLiteral("step")).toDouble();
    double value = m_values.value(QStringLiteral("value")).toDouble() + by * (step > 0 ? step : 1);
    if (m_values.contains(QStringLiteral("max"))) value = std::min(value, m_values.value(QStringLiteral("max")).toDouble());
    if (m_values.contains(QStringLiteral("min"))) value = std::max(value, m_values.value(QStringLiteral("min")).toDouble());
    m_values[QStringLiteral("value")] = value;
    send(QStringLiteral("value"), QString::number(value, 'g', 12));
}

void DialogControl::setVisible(bool visible)
{
    if (visible == m_visible) return;
    m_visible = visible;
    Q_EMIT visibleChanged();
}

void DialogControl::setEnabled(bool enabled)
{
    if (enabled == m_enabled) return;
    m_enabled = enabled;
    Q_EMIT enabledChanged();
}

bool DialogControl::isDate() const
{
    return isOneOf(m_type, {QLatin1String("time"), QLatin1String("timefield"), QLatin1String("date"), QLatin1String("datefield")});
}

bool DialogControl::isNumber() const
{
    return isDate() || isOneOf(m_type, {QLatin1String("formattedfield"), QLatin1String("spinfield"), QLatin1String("metricfield")});
}

bool DialogControl::holdsText() const
{
    return isNumber() || isOneOf(m_type, {QLatin1String("edit"), QLatin1String("multilineedit"), QLatin1String("combobox"), QLatin1String("listbox")});
}

QString DialogControl::typeToSend() const
{
    if (isNumber()) return QStringLiteral("spinfield");
    if (m_type == QLatin1String("listbox")) return QStringLiteral("combobox");
    if (m_type == QLatin1String("multilineedit")) return QStringLiteral("edit");
    if (m_type == QLatin1String("treelistbox")) return QStringLiteral("treeview");
    if (m_type == QLatin1String("tristatebox")) return QStringLiteral("checkbox");
    if (m_type == QLatin1String("scrollwindow")) return QStringLiteral("scrolledwindow");
    if (m_type == QLatin1String("fixedhyperlink")) return QStringLiteral("linkbutton");
    if (m_type.endsWith(QLatin1String("button")) && !isOneOf(m_type, {QLatin1String("menubutton"), QLatin1String("radiobutton"), QLatin1String("linkbutton")})) return QStringLiteral("pushbutton");
    return m_type;
}

void DialogControl::send(const QString &command, const QVariant &data)
{
    m_window->send(m_name, command, data, typeToSend());
}

void DialogControl::click()
{
    m_window->click(this);
}

void DialogControl::setChecked(bool checked)
{
    if (checked == m_checked) return;
    // The other of a set goes off with it, which LibreOffice only says later, and is told so first, as toolkits
    // do: some dialogs have only one of two in hand, and never hear of the other.
    if (const DialogControl *before = m_type == QLatin1String("radiobutton") && checked ? m_window->clearGroup(this) : nullptr) m_window->send(before->name(), QStringLiteral("change"), false, before->typeToSend());
    m_checked = checked;
    Q_EMIT checkedChanged();
    if (typeToSend() == QLatin1String("pushbutton")) send(QStringLiteral("toggle"));
    else send(QStringLiteral("change"), checked);
}

void DialogControl::uncheck()
{
    m_checked = false;
    Q_EMIT checkedChanged();
}

void DialogControl::setEnds(bool ends)
{
    if (ends == m_ends) return;
    m_ends = ends;
    Q_EMIT visibleChanged();
}

void DialogControl::choose(int index)
{
    const int row = m_rows.rowAt(index);
    if (row < 0) return;
    m_rows.select(row);
    if (typeToSend() == QLatin1String("combobox")) {
        finish();
        setText(m_rows.textAt(index));
        send(QStringLiteral("selected"), QStringLiteral("%1;%2").arg(row).arg(m_rows.textAt(index)));
    } else {
        send(QStringLiteral("select"), row);
    }
}

void DialogControl::activate(int index)
{
    const int row = m_rows.rowAt(index);
    if (row < 0) return;
    m_rows.select(row);
    send(QStringLiteral("activate"), row);
}

QString DialogControl::tip() const
{
    // Where to look for more in LibreOffice's own windows helps nobody here.
    static const QRegularExpression elsewhere(QStringLiteral("[^.]*LibreOffice[^.]*\\.?"));
    return m_values.value(QStringLiteral("aria")).toMap().value(QStringLiteral("description")).toString().remove(elsewhere).trimmed();
}

void DialogControl::expand(int index, bool expanded)
{
    const int row = m_rows.rowAt(index);
    if (row >= 0) send(expanded ? QStringLiteral("expand") : QStringLiteral("collapse"), row);
}

void DialogControl::tick(int index, int column, bool on)
{
    const int row = m_rows.rowAt(index);
    if (row < 0) return;
    m_rows.setState(row, column, on);
    // JSON in a link's writing; LibreOffice counts from the first one with a tick.
    const QString cell = QStringLiteral(R"({"row":"%1","column":"%2","value":"%3"})").arg(row).arg(std::max(0, column)).arg(QLatin1String(on ? "true" : "false"));
    send(QStringLiteral("change"), QString::fromLatin1(QUrl::toPercentEncoding(cell)));
}

void DialogControl::contextMenu(int index)
{
    const int row = m_rows.rowAt(index);
    if (row >= 0) send(QStringLiteral("contextmenu"), row);
}

void DialogControl::draw(int index, qreal scale)
{
    const int percent = qRound(scale * 100);
    send(QStringLiteral("render_entry"), QStringLiteral("%1;%2;%2").arg(index).arg(percent));
}

void DialogControl::showPage(int index)
{
    if (index == m_page) return;
    m_page = index;
    Q_EMIT pageChanged();
    send(QStringLiteral("selecttab"), index);
}

bool DialogControl::key(int key, int modifiers, const QString &text)
{
    // LibreOffice takes one number for the key and for what it writes: a key that writes is what it writes.
    const Qt::KeyboardModifiers held(modifiers);
    const bool writes = !text.isEmpty() && text.at(0).isPrint() && !(held & (Qt::ControlModifier | Qt::AltModifier | Qt::MetaModifier));
    const int code = writes ? 0 : LokKeys::key(key);
    const int number = writes ? text.at(0).unicode() : code ? code | LokKeys::modifiers(held) : 0;
    if (number) send(QStringLiteral("keypress"), number);
    return number != 0;
}

void DialogControl::focused()
{
    m_window->tellFocus(this);
    send(QStringLiteral("grab_focus"));
}

bool DialogControl::Widest::take(DialogControl *control, qreal wide)
{
    if (wide > 0) each[control] = wide;
    else each.remove(control);
    const qreal before = std::exchange(width, each.isEmpty() ? 0 : *std::max_element(each.cbegin(), each.cend()));
    return width != before;
}

void DialogControl::measureName(DialogControl *name, qreal width)
{
    if (m_names.take(name, width)) Q_EMIT nameWidthChanged();
}

void DialogControl::measureField(DialogControl *field, qreal width)
{
    if (m_fieldsOf.take(field, width)) Q_EMIT fieldWidthChanged();
}

const DialogControl *DialogControl::first() const
{
    if (!isBox()) return this;
    for (const DialogControl *child : m_parts.all())
        if (child->visible() && !child->isEmpty()) return child->first();
    return this;
}

bool DialogControl::isBox() const { return isOneOf(m_type, {QLatin1String("container"), QLatin1String("grid")}); }
bool DialogControl::isTick() const { return isOneOf(m_type, {QLatin1String("checkbox"), QLatin1String("tristatebox"), QLatin1String("radiobutton")}); }

bool DialogControl::holdsWide() const
{
    if (isOneOf(m_type, {QLatin1String("edit"), QLatin1String("multilineedit"), QLatin1String("treelistbox")})) return visible();
    return std::any_of(m_parts.all().begin(), m_parts.all().end(), [](const DialogControl *child) { return child->visible() && child->holdsWide(); });
}

bool DialogControl::isEmpty() const
{
    return isBox() && std::none_of(m_parts.all().begin(), m_parts.all().end(), [](const DialogControl *child) { return child->visible() && !child->isEmpty(); });
}

bool DialogControl::isPreview() const
{
    static const QRegularExpression words(QStringLiteral("preview|example"), QRegularExpression::CaseInsensitiveOption);
    return m_type == QLatin1String("drawingarea") && (m_name.contains(words) || m_values.value(QLatin1String("aria")).toMap().value(QLatin1String("label")).toString().contains(words));
}

bool DialogControl::holds(const QString &name) const
{
    return m_name == name || std::any_of(m_parts.all().begin(), m_parts.all().end(), [&](const DialogControl *child) { return child->holds(name); });
}

bool DialogControl::names(const DialogControl *what) const
{
    if (m_type != QLatin1String("fixedtext") || !what || yes(m_values, QLatin1String("selectable"))) return false;
    const QString named = str(m_values, QLatin1String("labelFor"));
    return named.isEmpty() ? isField(what->first()->m_type) || m_text.endsWith(QLatin1Char(':')) : what->holds(named);
}

void DialogControl::arrange(DialogControl *form, DialogControl *section, bool left, const DialogControl *right)
{
    m_form = form;
    m_section = section;
    m_ticksLead = false;
    m_choiceLeads = false;
    m_hasNames = false;
    m_isField = false;
    const bool list = m_type == QLatin1String("iconview") && m_rows.count() > 12;
    m_grows = list || isOneOf(m_type, {QLatin1String("edit"), QLatin1String("multilineedit"), QLatin1String("treelistbox"), QLatin1String("tabcontrol"),
                               QLatin1String("progressbar"), QLatin1String("slider"), QLatin1String("frame"), QLatin1String("expander"), QLatin1String("scrollwindow")})
        || (m_type == QLatin1String("separator") && str(m_values, QLatin1String("orientation")) != QLatin1String("vertical"))
        // A choice has the room it needs, and more only to end where wider things over it do.
        || (isOneOf(m_type, {QLatin1String("combobox"), QLatin1String("listbox")}) && ((section && section->m_wide) || (m_atEdge && m_last)))
        // One to type into with nothing to choose from yet.
        || (m_type == QLatin1String("combobox") && value(QLatin1String("entries")).toList().isEmpty())
        || (isPreview() && value(QLatin1String("imagewidth")).toDouble() > 2.5 * value(QLatin1String("imageheight")).toDouble());
    m_growsDown = list || isOneOf(m_type, {QLatin1String("multilineedit"), QLatin1String("treelistbox")});

    QList<DialogControl *> shown;
    for (DialogControl *child : m_parts.all())
        if (child->visible() && !child->isEmpty()) shown.append(child);
    const bool grid = m_type == QLatin1String("grid");
    if (grid) std::stable_sort(shown.begin(), shown.end(), [](const DialogControl *a, const DialogControl *b) { return a->value(QLatin1String("top")).toInt() < b->value(QLatin1String("top")).toInt(); });
    const bool across = isOneOf(m_type, {QLatin1String("container"), QLatin1String("buttonbox")}) && !yes(m_values, QLatin1String("vertical"));
    // Pages and what scrolls are forms of their own.
    const bool apart = isOneOf(m_type, {QLatin1String("tabcontrol"), QLatin1String("scrollwindow")});
    if (apart || isOneOf(m_type, {QLatin1String("frame"), QLatin1String("expander")})) section = this;
    if (section == this) m_wide = holdsWide();
    const auto at = [](const DialogControl *c, QLatin1StringView side, int otherwise = 0) { return c->m_values.contains(side) ? c->m_values.value(side).toInt() : otherwise; };
    const auto end = [&](const DialogControl *c) { return at(c, QLatin1String("left")) + at(c, QLatin1String("width"), 1); };
    // What is on the right of each.
    QHash<DialogControl *, const DialogControl *> beside;
    int start = INT_MAX, last = 0;
    for (DialogControl *child : std::as_const(shown)) {
        const DialogControl *next = nullptr;
        if (grid) {
            start = std::min(start, at(child, QLatin1String("left")));
            last = std::max(last, end(child));
            const int top = at(child, QLatin1String("top")), bottom = top + at(child, QLatin1String("height"), 1);
            for (const DialogControl *other : std::as_const(shown)) {
                const int otherTop = at(other, QLatin1String("top"));
                if (other == child || at(other, QLatin1String("left")) < end(child) || otherTop >= bottom || otherTop + at(other, QLatin1String("height"), 1) <= top) continue;
                if (!next || at(other, QLatin1String("left")) < at(next, QLatin1String("left"))) next = other;
            }
        } else if (across) {
            next = shown.value(shown.indexOf(child) + 1);
        }
        beside[child] = next || (!across && shown.size() > 1) ? next : right;
        child->m_last = !beside.value(child);
    }
    const auto starts = [&](DialogControl *child) { return left && !apart && (grid ? at(child, QLatin1String("left")) == start : !across || child == shown.first()); };

    // The names on the left, and where what they name begins.
    int fields = INT_MAX;
    for (DialogControl *child : std::as_const(shown)) {
        const DialogControl *next = beside.value(child);
        child->m_isName = child->names(next);
        if (!starts(child) || !next) continue;
        if (child->first()->isTick() && (isField(next->first()->m_type) || isOneOf(next->first()->m_type, {QLatin1String("fixedtext"), QLatin1String("pushbutton")}))) section->m_ticksLead = true;
        else if (grid && child->first()->names(next)) fields = std::min(fields, at(next, QLatin1String("left")));
    }
    m_named = fields < INT_MAX || std::any_of(shown.begin(), shown.end(), [](const DialogControl *child) { return child->m_isName; });
    // A text among them is one too, whatever it is beside.
    if (grid && fields < last)
        for (DialogControl *child : std::as_const(shown))
            if (starts(child) && child->m_type == QLatin1String("fixedtext") && beside.value(child)) child->m_isName = true;

    for (DialogControl *child : std::as_const(shown)) {
        const DialogControl *next = beside.value(child);
        const DialogControl *above = m_window->find(str(child->m_values, QLatin1String("labelledBy")));
        child->m_atEdge = starts(child);
        if (child->m_atEdge && child->m_isName) section->m_hasNames = true;
        // Not what comes before the names or has its own over it, nor what is in one of several columns without names.
        const bool radio = child->m_type == QLatin1String("radiobutton");
        child->m_alone = starts(child) && !next && !across && section->m_hasNames && (!right || m_named) && !(radio && section->m_choiceLeads)
            && (child->isTick() || isOneOf(child->m_type, {QLatin1String("pushbutton"), QLatin1String("linkbutton")})
                || (isField(child->m_type) && !(above && above->visible() && above->m_type == QLatin1String("fixedtext") && !above->m_isName)));
        // The others of a choice are where its first is.
        section->m_choiceLeads |= radio && child->m_atEdge && !child->m_alone;
        child->m_column = at(child, QLatin1String("left"));
        child->m_fields = grid && fields < last ? fields : -1;
        if (grid) {
            const DialogControl *after = nullptr;
            for (const DialogControl *other : std::as_const(shown))
                if (other == next) after = other;
            child->m_end = after ? std::min(end(child), at(after, QLatin1String("left"))) : last;
            // Not lines where nothing begins, or it would stand lower than what it is beside.
            const int top = at(child, QLatin1String("top")), bottom = top + at(child, QLatin1String("height"), 1);
            child->m_lines = 1;
            for (const DialogControl *other : std::as_const(shown))
                if (const int begins = at(other, QLatin1String("top")); begins < bottom) child->m_lines = std::max(child->m_lines, begins - top + 1);
        }
        child->arrange(starts(child) ? form : child, section, true, next);
        m_grows |= child->m_grows;
        m_growsDown |= child->m_growsDown;
    }
    for (DialogControl *child : std::as_const(shown))
        if (const DialogControl *next = beside.value(child); child->m_atEdge && child->m_isName && next && shown.contains(next)) const_cast<DialogControl *>(next->first())->m_isField = true;
}

void DialogControl::settle()
{
    // Ticks with a field beside them have all of their group start at the left.
    if (m_alone && isTick() && m_section && m_section->m_ticksLead) m_alone = false;
    // Under what the names name, in its column rather than pushed there from the first.
    if (m_alone && m_fields >= 0) {
        m_column = m_fields;
        m_alone = false;
    } else if (m_alone && m_growsDown) {
        m_alone = false;
    }
    m_span = std::max(1, m_end - m_column);
    for (DialogControl *child : m_parts.all()) child->settle();
    Q_EMIT arranged();
}

QString DialogControl::unitOf(const QString &text)
{
    static const QRegularExpression ending(QStringLiteral("^[-+−\\d.,\\s ]*(.*)$"));
    return ending.match(text).captured(1).trimmed();
}

double DialogControl::number(const QString &text, const QString &unit)
{
    static const QHash<QString, double> millimetres{
        {QStringLiteral("mm"), 1}, {QStringLiteral("cm"), 10}, {QStringLiteral("m"), 1000}, {QStringLiteral("km"), 1e6}, {QStringLiteral("″"), 25.4}, {QStringLiteral("\""), 25.4}, {QStringLiteral("in"), 25.4}, {QStringLiteral("inch"), 25.4},
        {QStringLiteral("'"), 304.8}, {QStringLiteral("′"), 304.8}, {QStringLiteral("ft"), 304.8}, {QStringLiteral("pt"), 25.4 / 72}, {QStringLiteral("pc"), 25.4 / 6}, {QStringLiteral("pi"), 25.4 / 6}, {QStringLiteral("px"), 25.4 / 96}, {QStringLiteral("twip"), 25.4 / 1440}};
    static const QRegularExpression parts(QStringLiteral("^\\s*([-+−]?)([\\d.,\\s ]*\\d[.,]?)\\s*(.*)$"));
    const auto match = parts.match(text);
    if (!match.hasMatch()) return qQNaN();
    QString digits = match.captured(2);
    digits.remove(QRegularExpression(QStringLiteral("[\\s ]")));
    // The last point or comma is the decimal one, unless it is there several times.
    const auto point = std::max(digits.lastIndexOf(QLatin1Char('.')), digits.lastIndexOf(QLatin1Char(',')));
    if (point >= 0) {
        const QChar mark = digits.at(point);
        const bool decimal = digits.count(mark) == 1;
        QString whole = digits.left(point), rest = digits.mid(point + 1);
        whole.remove(QLatin1Char('.')).remove(QLatin1Char(','));
        digits = decimal ? whole + QLatin1Char('.') + rest : whole + rest;
    }
    double value = digits.toDouble();
    if (!match.captured(1).isEmpty() && match.captured(1) != QLatin1String("+")) value = -value;
    const double from = millimetres.value(match.captured(3).trimmed().toLower()), to = millimetres.value(unit.toLower());
    return from > 0 && to > 0 ? value * from / to : value;
}

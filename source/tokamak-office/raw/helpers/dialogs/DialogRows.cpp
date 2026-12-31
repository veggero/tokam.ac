// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DialogPictures.h"
#include "DialogRows.h"

#include <KLocalizedString>
#include <QCollator>
#include <QRegularExpression>

DialogRows::DialogRows(QObject *parent)
    : QAbstractListModel(parent)
{
}

bool DialogRows::Entry::operator==(const Entry &other) const
{
    return sameThing(other) && row == other.row && state == other.state && expandable == other.expandable && expanded == other.expanded && selected == other.selected
        && separator == other.separator && usable == other.usable && tip == other.tip && picture == other.picture && columns == other.columns;
}

QHash<int, QByteArray> DialogRows::roleNames() const
{
    return {{Text, "text"}, {Columns, "columns"}, {Depth, "depth"}, {Expandable, "expandable"}, {Expanded, "expanded"}, {Selected, "selected"},
            {State, "checkState"}, {Row, "row"}, {Tip, "tip"}, {Separator, "separator"}, {Picture, "picture"}, {Usable, "usable"}};
}

QVariant DialogRows::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= count()) return {};
    const Entry &entry = m_rows.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case Text: return entry.text;
    case Columns: return entry.columns;
    case Depth: return entry.depth;
    case Expandable: return entry.expandable;
    case Expanded: return entry.expanded;
    case Selected: return entry.selected;
    case State: return entry.state;
    case Row: return entry.row;
    case Tip: return entry.tip;
    case Separator: return entry.separator;
    case Picture: return entry.picture;
    case Usable: return entry.usable;
    }
    return {};
}

// Its own kinds of things have its name and version before theirs: "LibreOffice 26.2 Chart".
static QString named(const QVariant &text)
{
    static const QRegularExpression maker(QStringLiteral("^LibreOffice \\d+\\.\\d+ (?=\\w)"));
    return text.toString().remove(maker);
}

// LibreOffice has a column for a check box, one for a picture and one for the words after it: here a cell is all of it.
static QVariantList cells(const QVariantList &columns)
{
    QVariantList out;
    QVariantMap waiting;
    for (const QVariant &column : columns) {
        const QVariantMap map = column.toMap();
        if (!map.contains(QStringLiteral("text")) && !map.contains(QStringLiteral("customEntryRenderer"))) {
            for (const QString &key : {QStringLiteral("collapsedimage"), QStringLiteral("collapsed"), QStringLiteral("expanded")})
                if (map.contains(key)) waiting[key == QLatin1String("collapsedimage") ? QStringLiteral("image") : key == QLatin1String("collapsed") ? QStringLiteral("icon") : QStringLiteral("openIcon")] = DialogPictures::ofDesktop(map.value(key).toString(), DialogPictures::Icon).url;
            continue;
        }
        if (map.value(QStringLiteral("text")).toString().isEmpty() && !map.value(QStringLiteral("editable")).toBool() && !map.contains(QStringLiteral("customEntryRenderer")) && out.isEmpty()) continue;
        QVariantMap cell = map;
        cell[QStringLiteral("text")] = named(map.value(QStringLiteral("text")));
        cell.insert(waiting);
        waiting.clear();
        out.append(cell);
    }
    if (!waiting.isEmpty()) out.append(waiting);
    return out;
}

void DialogRows::flatten(const QVariantList &entries, int depth, int &row, QList<Entry> &out) const
{
    for (const QVariant &each : entries) {
        Entry entry;
        entry.depth = depth;
        entry.row = row++;
        if (each.typeId() == QMetaType::QString) {
            entry.text = named(each);
            // A line of dashes is a line.
            entry.separator = entry.text.size() > 8 && entry.text.count(QLatin1Char('-')) == entry.text.size();
            out.append(entry);
            continue;
        }
        const QVariantMap map = each.toMap();
        entry.text = named(map.value(QStringLiteral("text")));
        entry.tip = map.value(QStringLiteral("tooltip")).toString();
        entry.picture = DialogPictures::ofDesktop(map.value(QStringLiteral("image")).toString(), DialogPictures::Icon).url;
        entry.separator = map.value(QStringLiteral("separator")).toBool();
        entry.selected = map.value(QStringLiteral("selected")).toBool();
        entry.usable = map.value(QStringLiteral("enabled"), true).toBool();
        entry.columns = cells(map.value(QStringLiteral("columns")).toList());
        for (const QVariant &cell : std::as_const(entry.columns))
            if (entry.text.isEmpty()) entry.text = cell.toMap().value(QStringLiteral("text")).toString();
        entry.separator |= entry.text.size() > 8 && entry.text.count(QLatin1Char('-')) == entry.text.size();
        // LibreOffice's own word for one, from its translations.
        entry.separator |= entry.text == i18ndc("vcl", "STR_SEPARATOR", "Separator");
        if (map.contains(QStringLiteral("row"))) entry.row = map.value(QStringLiteral("row")).toInt();
        if (map.contains(QStringLiteral("state"))) entry.state = map.value(QStringLiteral("state")).toString() == QLatin1String("true") ? 1 : 0;
        const QVariantList inside = map.value(QStringLiteral("children")).toList();
        const bool closed = map.value(QStringLiteral("collapsed")).toBool() || map.value(QStringLiteral("ondemand")).toBool();
        entry.expandable = !inside.isEmpty() || map.value(QStringLiteral("ondemand")).toBool();
        entry.expanded = entry.expandable && !closed;
        out.append(entry);
        row = entry.row + 1;
        QList<Entry> hidden;
        flatten(inside, depth + 1, row, closed ? hidden : out);
    }
}

void DialogRows::read(const QVariantList &entries, const QList<int> &selected, bool selectionGiven)
{
    QList<Entry> rows;
    int row = 0;
    flatten(entries, 0, row, rows);
    if (selectionGiven)
        for (int i = 0; i < rows.size(); ++i) rows[i].selected = selected.contains(i);
    // A picture asked for one by one is not in what LibreOffice says again.
    if (rows.size() == m_rows.size())
        for (int i = 0; i < rows.size(); ++i)
            if (rows.at(i).picture.isEmpty() && rows.at(i).text == m_rows.at(i).text) rows[i].picture = m_rows.at(i).picture;
    order(rows);
    replace(rows);
}

void DialogRows::replace(const QList<Entry> &rows)
{
    const int before = count(), after = int(rows.size());
    int top = 0;
    while (top < before && top < after && m_rows.at(top).sameThing(rows.at(top))) ++top;
    int bottom = 0;
    while (bottom < before - top && bottom < after - top && m_rows.at(before - 1 - bottom).sameThing(rows.at(after - 1 - bottom))) ++bottom;
    if (before - top - bottom > 0) {
        beginRemoveRows({}, top, before - bottom - 1);
        m_rows.remove(top, before - top - bottom);
        endRemoveRows();
    }
    if (after - top - bottom > 0) {
        beginInsertRows({}, top, after - bottom - 1);
        m_rows = m_rows.mid(0, top) + rows.mid(top, after - top - bottom) + m_rows.mid(top);
        endInsertRows();
    }
    int first = -1, last = -1;
    for (int i = 0; i < after; ++i) {
        if (m_rows.at(i) == rows.at(i)) continue;
        m_rows[i] = rows.at(i);
        if (first < 0) first = i;
        last = i;
    }
    if (first >= 0) Q_EMIT dataChanged(index(first), index(last));

    QStringList widest;
    QList<bool> pictured;
    bool nested = false, ticked = false;
    for (const Entry &entry : std::as_const(m_rows)) {
        nested |= entry.expandable || entry.depth > 0;
        ticked |= entry.state >= 0;
        const int columns = std::max(1, int(entry.columns.size()));
        while (widest.size() < columns) {
            widest.append(QString());
            pictured.append(false);
        }
        for (int i = 0; i < columns; ++i) {
            const QString text = cellText(entry, i);
            if (text.size() > widest.at(i).size()) widest[i] = text;
            const QVariantMap cell = entry.columns.value(i).toMap();
            pictured[i] |= cell.contains(QStringLiteral("icon")) || cell.contains(QStringLiteral("image"));
        }
    }
    m_widest = widest;
    m_pictured = pictured;
    m_nested = nested;
    m_ticked = ticked;
    Q_EMIT changed();
    setCurrent();
}

QString DialogRows::cellText(const Entry &entry, int column)
{
    return column < entry.columns.size() ? entry.columns.at(column).toMap().value(QStringLiteral("text")).toString() : column == 0 ? entry.text : QString();
}

void DialogRows::order(QList<Entry> &rows) const
{
    if (m_sortColumn < 0 || m_nested) return;
    QCollator collator;
    collator.setNumericMode(true);
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    std::stable_sort(rows.begin(), rows.end(), [&](const Entry &a, const Entry &b) {
        const int way = collator.compare(cellText(a, m_sortColumn), cellText(b, m_sortColumn));
        return m_sortOrder == Qt::AscendingOrder ? way < 0 : way > 0;
    });
}

void DialogRows::sort(int column, Qt::SortOrder order)
{
    m_sortColumn = column;
    m_sortOrder = order;
    QList<Entry> rows = m_rows;
    this->order(rows);
    replace(rows);
}

void DialogRows::setCurrent()
{
    int current = -1;
    for (int i = 0; i < count() && current < 0; ++i)
        if (m_rows.at(i).selected) current = i;
    if (current == m_current) return;
    m_current = current;
    Q_EMIT currentChanged();
}

int DialogRows::indexOf(int row) const
{
    for (int i = 0; i < count(); ++i)
        if (m_rows.at(i).row == row) return i;
    return -1;
}

void DialogRows::select(int row)
{
    for (int i = 0; i < count(); ++i) {
        const bool selected = m_rows.at(i).row == row;
        if (m_rows.at(i).selected == selected) continue;
        m_rows[i].selected = selected;
        Q_EMIT dataChanged(index(i), index(i), {Selected});
    }
    setCurrent();
}

void DialogRows::setPicture(int row, const QString &picture)
{
    const int i = indexOf(row);
    if (i < 0 || m_rows.at(i).picture == picture) return;
    m_rows[i].picture = picture;
    Q_EMIT dataChanged(index(i), index(i), {Picture});
}

void DialogRows::setState(int row, int column, bool on)
{
    const int i = indexOf(row);
    if (i < 0) return;
    if (column < 0) {
        m_rows[i].state = on;
    } else if (column < m_rows.at(i).columns.size()) {
        QVariantMap cell = m_rows.at(i).columns.at(column).toMap();
        cell[QStringLiteral("state")] = on;
        m_rows[i].columns[column] = cell;
    }
    Q_EMIT dataChanged(index(i), index(i), {State, Columns});
}

int DialogRows::find(const QString &text, int from) const
{
    for (int step = 0; step < count(); ++step) {
        const int i = (std::max(0, from) + step) % count();
        if (m_rows.at(i).text.startsWith(text, Qt::CaseInsensitive)) return i;
    }
    return -1;
}

int DialogRows::above(int index) const
{
    if (index < 0 || index >= count()) return -1;
    for (int i = index - 1; i >= 0; --i)
        if (m_rows.at(i).depth < m_rows.at(index).depth) return i;
    return -1;
}

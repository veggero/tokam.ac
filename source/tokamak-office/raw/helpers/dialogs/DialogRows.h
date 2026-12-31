// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QAbstractListModel>
#include <QQmlEngine>
#include <QVariantMap>

// The entries of a list, a tree or a set of pictures of one of LibreOffice's dialogs, as a flat list of
// the ones that can be seen. Read again, only the rows that changed do: the view stays where it was scrolled.
class DialogRows : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("Made by the control it is of")
    Q_PROPERTY(int count READ count NOTIFY changed)
    // The first selected one, or -1.
    Q_PROPERTY(int current READ current NOTIFY currentChanged)
    // Any of them opens to others.
    Q_PROPERTY(bool nested READ nested NOTIFY changed)
    // The widest text of each column, for a view to be as wide as it needs.
    Q_PROPERTY(QStringList widest READ widest NOTIFY changed)
    Q_PROPERTY(int columns READ columns NOTIFY changed)
    // Which columns have pictures; and whether there are ticks.
    Q_PROPERTY(QList<bool> pictured READ pictured NOTIFY changed)
    Q_PROPERTY(bool ticked READ ticked NOTIFY changed)
    // The column they are sorted by, or -1 for the way LibreOffice has them.
    Q_PROPERTY(int sortColumn READ sortColumn NOTIFY changed)
    Q_PROPERTY(Qt::SortOrder sortOrder READ sortOrder NOTIFY changed)

public:
    enum Role { Text = Qt::UserRole + 1, Columns, Depth, Expandable, Expanded, Selected, State, Row, Tip, Separator, Picture, Usable };
    explicit DialogRows(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override { return parent.isValid() ? 0 : count(); }
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const { return int(m_rows.size()); }
    int current() const { return m_current; }
    bool nested() const { return m_nested; }
    QStringList widest() const { return m_widest; }
    int columns() const { return int(m_widest.size()); }
    QList<bool> pictured() const { return m_pictured; }
    bool ticked() const { return m_ticked; }
    int sortColumn() const { return m_sortColumn; }
    Qt::SortOrder sortOrder() const { return m_sortOrder; }
    Q_INVOKABLE void sort(int column, Qt::SortOrder order = Qt::AscendingOrder) override;

    // LibreOffice's entries: words, or maps with columns and entries of their own. `selected` are places among words.
    void read(const QVariantList &entries, const QList<int> &selected, bool selectionGiven);
    // By the number LibreOffice has for a row, which counts the ones inside closed ones too.
    void select(int row);
    void setPicture(int row, const QString &picture);
    void setState(int row, int column, bool on);
    int rowAt(int index) const { return index >= 0 && index < count() ? m_rows.at(index).row : -1; }
    int indexOf(int row) const;

    // The next one from `index` whose text starts with `text`, from the top again after the last; -1 for none.
    Q_INVOKABLE int find(const QString &text, int index) const;
    Q_INVOKABLE QString textAt(int index) const { return index >= 0 && index < count() ? m_rows.at(index).text : QString(); }
    // The row it is inside of, or -1.
    Q_INVOKABLE int above(int index) const;

Q_SIGNALS:
    void changed();
    void currentChanged();

private:
    struct Entry {
        QString text, tip, picture;
        QVariantList columns;
        int depth = 0, row = 0;
        // -1 for one without a check box.
        int state = -1;
        bool expandable = false, expanded = false, selected = false, separator = false, usable = true;
        bool operator==(const Entry &other) const;
        bool sameThing(const Entry &other) const { return text == other.text && depth == other.depth && columns.size() == other.columns.size(); }
    };
    void flatten(const QVariantList &entries, int depth, int &row, QList<Entry> &out) const;
    static QString cellText(const Entry &entry, int column);
    void order(QList<Entry> &rows) const;
    void replace(const QList<Entry> &rows);
    void setCurrent();

    QList<Entry> m_rows;
    QStringList m_widest;
    QList<bool> m_pictured;
    int m_current = -1;
    int m_sortColumn = -1;
    Qt::SortOrder m_sortOrder = Qt::AscendingOrder;
    bool m_nested = false;
    bool m_ticked = false;
};

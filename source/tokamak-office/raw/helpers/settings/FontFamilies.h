// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QStringListModel>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

// The installed font families as rows a font picker filters, and the styles each comes in.
class FontFamilies : public QStringListModel
{
    Q_OBJECT
    QML_ELEMENT

    // Rows whose name holds this, ignoring case; every family when empty.
    Q_PROPERTY(QString filter MEMBER m_filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    explicit FontFamilies(QObject *parent = nullptr) : QStringListModel(installed(), parent) {}

    QHash<int, QByteArray> roleNames() const override { return { { Qt::DisplayRole, "name" } }; }
    void setFilter(const QString &filter);
    int count() const { return rowCount(); }

    // The row showing `family`, or -1.
    Q_INVOKABLE int indexOf(const QString &family) const { return int(stringList().indexOf(family, 0, Qt::CaseInsensitive)); }
    Q_INVOKABLE QString familyAt(int row) const { return stringList().value(row); }
    // Whether its letters can write its own name: symbol fonts have pictures in their place.
    Q_INVOKABLE static bool writesItsName(const QString &family);

    // { name, weight, italic } for each style of `family`, lightest and upright first; one plain
    // style for a family not installed.
    Q_INVOKABLE static QVariantList styles(const QString &family);
    // The row of `styles` nearest `weight` and `italic`.
    Q_INVOKABLE static int styleIndex(const QVariantList &styles, int weight, bool italic);
    // The style of `family` nearest `weight`, then with the slant asked for if that weight has it.
    Q_INVOKABLE static QVariantMap nearestStyle(const QString &family, int weight, bool italic);

signals:
    void filterChanged();
    void countChanged();

private:
    static const QStringList &installed();
    QString m_filter;
};

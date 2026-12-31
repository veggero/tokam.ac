// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QtQml/qqml.h>

// Ranks what a search field's words find: each word matches a word of the item,
// in any order, whole, as a prefix, the name's initials or inside a word; a small
// typo or dropped letters count only when nothing else matches. A word no item
// matches, or of one or two letters beside a longer one, may go unmatched.
class FuzzyMatch : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit FuzzyMatch(QObject *parent = nullptr) : QObject(parent) {}

    // The indices of `items` that match `query`, best first. Each item is
    // { id, name, keywords, description }: the name counts most, the keywords
    // and the id next, the description only for whole words and prefixes. An
    // id in `recent`, most recent first, ranks higher.
    Q_INVOKABLE static QList<int> rank(const QString &query, const QVariantList &items, const QStringList &recent = {});
};

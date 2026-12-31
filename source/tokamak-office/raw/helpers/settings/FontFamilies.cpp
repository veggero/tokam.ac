// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "FontFamilies.h"

#include <QFont>
#include <QFontDatabase>
#include <QFontInfo>
#include <QRawFont>

#include <algorithm>
#include <cmath>

using namespace Qt::StringLiterals;

// The font database is read on the first ask and kept: a system with thousands of families scans once.
const QStringList &FontFamilies::installed() {
    static const QStringList families = [] {
        QStringList out;
        for (const QString &family : QFontDatabase::families())
            if (!QFontDatabase::isPrivateFamily(family)) out.append(family);
        out.sort(Qt::CaseInsensitive);
        return out;
    }();
    return families;
}

void FontFamilies::setFilter(const QString &filter) {
    if (filter == m_filter) return;
    m_filter = filter;
    const QString needle = filter.trimmed();
    QStringList rows;
    for (const QString &family : installed())
        if (needle.isEmpty() || family.contains(needle, Qt::CaseInsensitive)) rows.append(family);
    setStringList(rows);
    emit filterChanged();
    emit countChanged();
}

bool FontFamilies::writesItsName(const QString &family) {
    const QList<QFontDatabase::WritingSystem> systems = QFontDatabase::writingSystems(family);
    if (!systems.contains(QFontDatabase::Latin)) return false;
    const QRawFont raw = QRawFont::fromFont(QFont(family));
    return raw.familyName().compare(family, Qt::CaseInsensitive) != 0 || raw.supportsCharacter(family.isEmpty() ? u'A' : family.front());
}

QVariantList FontFamilies::styles(const QString &family) {
    struct Style { QString name; int weight; bool italic; };
    QList<Style> found;
    for (const QString &name : QFontDatabase::styles(family)) {
        const Style s{ name, QFontDatabase::weight(family, name), QFontDatabase::italic(family, name) };
        // One style per weight and slant, the one drawn: condensed faces sharing a weight never are.
        const auto same = std::find_if(found.begin(), found.end(), [&](const Style &f) { return f.weight == s.weight && f.italic == s.italic; });
        if (same == found.end()) { found.append(s); continue; }
        QFont font(family);
        font.setWeight(QFont::Weight(s.weight));
        font.setItalic(s.italic);
        const QString drawn = QFontInfo(font).styleName();
        if (name == drawn || (same->name != drawn && name.size() < same->name.size())) same->name = name;
    }
    if (found.isEmpty()) found.append({ u"Regular"_s, QFont::Normal, false });
    std::stable_sort(found.begin(), found.end(), [](const Style &a, const Style &b) {
        return a.weight != b.weight ? a.weight < b.weight : !a.italic && b.italic;
    });
    QVariantList out;
    for (const Style &s : std::as_const(found))
        out.append(QVariantMap{ { u"name"_s, s.name }, { u"weight"_s, s.weight }, { u"italic"_s, s.italic } });
    return out;
}

int FontFamilies::styleIndex(const QVariantList &styles, int weight, bool italic) {
    int best = -1;
    int bestCost = 0;
    for (int i = 0; i < styles.size(); ++i) {
        const QVariantMap s = styles.at(i).toMap();
        // A slant that differs costs more than any difference in weight.
        const int cost = std::abs(s.value(u"weight"_s).toInt() - weight) + (s.value(u"italic"_s).toBool() != italic ? 10000 : 0);
        if (best < 0 || cost < bestCost) { best = i; bestCost = cost; }
    }
    return best;
}

QVariantMap FontFamilies::nearestStyle(const QString &family, int weight, bool italic) {
    QVariantMap best;
    int bestCost = 0;
    for (const QVariant &style : styles(family)) {
        const QVariantMap s = style.toMap();
        const int cost = 2 * std::abs(s.value(u"weight"_s).toInt() - weight) + (s.value(u"italic"_s).toBool() != italic ? 1 : 0);
        if (best.isEmpty() || cost < bestCost) { best = s; bestCost = cost; }
    }
    return best;
}

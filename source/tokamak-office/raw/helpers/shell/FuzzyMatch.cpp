// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "FuzzyMatch.h"

#include <QVariantMap>

#include <algorithm>
#include <numeric>

using namespace Qt::StringLiterals;

namespace {

// The edit distance with swapped neighbours as one edit, or limit + 1 once past it.
int distance(const QString &a, const QString &b, int limit) {
    const qsizetype n = a.size(), m = b.size();
    if (std::abs(n - m) > limit) return limit + 1;
    QList<int> before(m + 1), previous(m + 1), row(m + 1);
    std::iota(previous.begin(), previous.end(), 0);
    for (qsizetype i = 1; i <= n; ++i) {
        row[0] = int(i);
        int least = row[0];
        for (qsizetype j = 1; j <= m; ++j) {
            row[j] = std::min({ previous[j] + 1, row[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1) });
            if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) row[j] = std::min(row[j], before[j - 2] + 1);
            least = std::min(least, row[j]);
        }
        if (least > limit) return limit + 1;
        std::swap(before, previous);
        std::swap(previous, row);
    }
    return previous[m];
}

// How many letters a word this long may have wrong.
int typoLimit(qsizetype length) { return length >= 8 ? 2 : length >= 4 ? 1 : 0; }

// Whether `term` is `word`'s first letter and then some of its letters in order,
// with at most two skipped: "blr" in "blur", "shrp" in "sharpen".
bool abbreviates(const QString &term, const QString &word) {
    if (term.size() < 3 || !word.startsWith(term.at(0))) return false;
    qsizetype at = 0;
    for (const QChar c : term) {
        at = word.indexOf(c, at);
        if (at < 0) return false;
        ++at;
    }
    return at - term.size() <= 2;
}

// A field's words, how much they count, and whether looser matches count in it.
struct Field {
    QStringList words;
    qreal weight;
    bool loose;
};

// A query word's best match without a typo, and with one.
struct Match {
    qreal exact = 0;
    qreal typo = 0;
};

void matchIn(const QString &term, const Field &field, Match &best) {
    const auto exact = [&](qreal score) { best.exact = std::max(best.exact, score * field.weight); };
    for (const QString &word : field.words) {
        if (word == term) exact(100);
        else if (word.startsWith(term)) exact(70 + 20.0 * term.size() / word.size());
        else if (!field.loose) continue;
        else if (term.size() >= 2 && word.contains(term)) exact(45);
        else {
            const int limit = typoLimit(term.size());
            const int d = limit > 0 ? std::min(distance(term, word, limit), distance(term, word.left(term.size()), limit)) : 1;
            if (limit > 0 && d <= limit) best.typo = std::max(best.typo, (35.0 - 10 * d) * field.weight);
            else if (abbreviates(term, word)) best.typo = std::max(best.typo, 30 * field.weight);
        }
    }
}

// Lower case, accents dropped, split into words at spaces, punctuation and camelCase.
QStringList words(const QString &text) {
    QString plain;
    for (const QChar c : text.normalized(QString::NormalizationForm_D))
        if (c.category() != QChar::Mark_NonSpacing) plain.append(c);
    QStringList out;
    QString word;
    const auto flush = [&] { if (!word.isEmpty()) out.append(std::exchange(word, {}).toLower()); };
    for (qsizetype i = 0; i < plain.size(); ++i) {
        const QChar c = plain.at(i);
        if (!c.isLetterOrNumber()) { flush(); continue; }
        // "LocalContrast", "RGBCurves", "Cube3D": a capital after a small letter, or before one, and a digit after a letter start a word.
        const QChar prev = i > 0 ? plain.at(i - 1) : QChar(), next = i + 1 < plain.size() ? plain.at(i + 1) : QChar();
        if ((c.isUpper() && (prev.isLower() || (prev.isUpper() && next.isLower()))) || (c.isDigit() && prev.isLetter())) flush();
        word.append(c);
    }
    flush();
    return out;
}

} // namespace

QList<int> FuzzyMatch::rank(const QString &query, const QVariantList &items, const QStringList &recent) {
    const QStringList terms = words(query);
    if (terms.isEmpty()) return {};
    const QString whole = terms.join(u' ');
    const qsizetype count = terms.size();
    struct Scored {
        int index;
        qreal score;
        bool typo;
    };
    // Each item's best match for each word, an item's row after another's.
    QList<Match> best(items.size() * count);
    QList<QStringList> names(items.size());
    QList<bool> known(count, false);
    for (int i = 0; i < items.size(); ++i) {
        const QVariantMap item = items.at(i).toMap();
        names[i] = words(item.value(u"name"_s).toString());
        const QStringList &nameWords = names.at(i);
        const Field fields[] = { { nameWords, 1.0, true }, { words(item.value(u"keywords"_s).toString()), 0.85, true },
                                 { words(item.value(u"id"_s).toString()), 0.75, true }, { words(item.value(u"description"_s).toString()), 0.35, false } };
        QString initials;
        if (nameWords.size() > 1) for (const QString &w : nameWords) initials.append(w.at(0));
        for (qsizetype t = 0; t < count; ++t) {
            Match &m = best[i * count + t];
            const QString &term = terms.at(t);
            for (const Field &field : fields) matchIn(term, field, m);
            if (term.size() >= 2 && initials.startsWith(term)) m.exact = std::max(m.exact, term.size() == initials.size() ? 85.0 : 60.0);
            known[t] = known[t] || m.exact > 0 || m.typo > 0;
        }
    }
    // A word nothing matches is left out, and a one or two letter one ("in", "of") need not match beside a longer word.
    bool longWord = false;
    for (qsizetype t = 0; t < count; ++t) longWord = longWord || (known.at(t) && terms.at(t).size() > 2);
    QList<Scored> found;
    for (int i = 0; i < items.size(); ++i) {
        qreal total = 0;
        int matched = 0;
        bool typo = false, all = true;
        for (qsizetype t = 0; t < count && all; ++t) {
            const Match &m = best.at(i * count + t);
            if (!known.at(t)) continue;
            if (m.exact <= 0 && m.typo <= 0) {
                all = longWord && terms.at(t).size() <= 2;
                continue;
            }
            typo = typo || m.exact <= 0;
            total += m.exact > 0 ? m.exact : m.typo;
            ++matched;
        }
        if (!all || matched == 0) continue;
        const QString name = items.at(i).toMap().value(u"name"_s).toString(), id = items.at(i).toMap().value(u"id"_s).toString();
        const QString full = names.at(i).join(u' ');
        qreal score = total / matched - 0.2 * name.size();
        if (full == whole) score += 60;
        else if (full.startsWith(whole)) score += 25;
        if (!names.at(i).isEmpty() && names.at(i).first().startsWith(terms.first())) score += 10;
        if (const qsizetype at = recent.indexOf(id); at >= 0) score += 15.0 * (recent.size() - at) / recent.size();
        found.append({ i, score, typo });
    }
    // A typo is forgiven only when nothing matches as typed.
    if (std::any_of(found.cbegin(), found.cend(), [](const Scored &s) { return !s.typo; }))
        found.removeIf([](const Scored &s) { return s.typo; });
    std::stable_sort(found.begin(), found.end(), [](const Scored &a, const Scored &b) { return a.score > b.score; });
    QList<int> out;
    for (const Scored &s : std::as_const(found)) out.append(s.index);
    return out;
}

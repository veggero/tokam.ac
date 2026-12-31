// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Letters.h"

#include <QRegularExpression>

#include <algorithm>
#include <functional>

namespace
{
struct Span {
    int from, to;
    int length() const { return to - from; }
};

// Where there is something, of `count` rows or columns.
QList<Span> inked(int count, const std::function<bool(int)> &ink)
{
    QList<Span> made;
    bool before = false;
    for (int i = 0; i < count; ++i) {
        const bool now = ink(i);
        if (now && !before) made.append({i, i + 1});
        else if (now) made.last().to = i + 1;
        before = now;
    }
    return made;
}

// The dots of a row of "i" are no line of their own.
void joinDots(QList<Span> &lines)
{
    const int tallest = std::max_element(lines.cbegin(), lines.cend(), [](const Span &a, const Span &b) { return a.length() < b.length(); })->length();
    for (qsizetype i = 0; i < lines.size() && lines.size() > 1;) {
        if (lines[i].length() * 3 > tallest) {
            ++i;
            continue;
        }
        const bool up = i > 0 && (i + 1 == lines.size() || lines[i].from - lines[i - 1].to < lines[i + 1].from - lines[i].to);
        const qsizetype to = up ? i - 1 : i + 1;
        lines[to] = {qMin(lines[to].from, lines[i].from), qMax(lines[to].to, lines[i].to)};
        lines.removeAt(i);
    }
}

// Each span up to the middle of the gap beside it, the first and the last to the ends.
QList<Span> widened(QList<Span> spans, int end)
{
    for (qsizetype i = 0; i < spans.size(); ++i) {
        spans[i].from = i ? spans[i - 1].to : 0;
        spans[i].to = i + 1 < spans.size() ? (spans[i].to + spans[i + 1].from) / 2 : end;
    }
    return spans;
}
}

QList<QRect> lettersOf(const QImage &picture, const QString &text, bool words)
{
    static const QRegularExpression blank(QStringLiteral("\\s+"));
    const QStringList written = text.split(blank, Qt::SkipEmptyParts);
    const int wanted = words ? int(written.size()) : int(written.join(QString()).size());
    if (picture.isNull() || wanted < 1) return {};
    constexpr int faint = 40;
    const auto there = [&picture](int x, int y) { return picture.constScanLine(y)[x * 4 + 3] > faint; };
    QList<Span> lines = inked(picture.height(), [&](int y) {
        for (int x = 0; x < picture.width(); ++x) if (there(x, y)) return true;
        return false;
    });
    if (lines.isEmpty()) return {};
    joinDots(lines);

    QList<QList<Span>> found;
    int letters = 0, across = 0;
    for (const Span &line : std::as_const(lines)) {
        found.append(inked(picture.width(), [&](int x) {
            for (int y = line.from; y < line.to; ++y) if (there(x, y)) return true;
            return false;
        }));
        letters += int(found.last().size());
        across += found.last().last().to - found.last().first().from;
    }
    if (words) {
        // The widest gaps are those between words; a line's end is one too.
        QList<int> gaps;
        for (const auto &line : std::as_const(found)) for (qsizetype i = 1; i < line.size(); ++i) gaps.append(line[i].from - line[i - 1].to);
        std::sort(gaps.begin(), gaps.end(), std::greater<int>());
        const qsizetype between = qBound<qsizetype>(0, wanted - lines.size(), gaps.size());
        const int least = between ? gaps[between - 1] : picture.width();
        for (auto &line : found) for (qsizetype i = line.size() - 1; i > 0; --i) {
            if (line[i].from - line[i - 1].to >= least) continue;
            line[i - 1].to = line[i].to;
            line.removeAt(i);
        }
    } else if (letters * 2 < wanted) {
        // Letters that hold on to each other, or a line under them all.
        for (auto &line : found) {
            const Span all{line.first().from, line.last().to};
            const int count = qMax(1, qRound(double(wanted) * all.length() / across));
            line.clear();
            for (int i = 0; i < count; ++i) line.append({all.from + all.length() * i / count, all.from + all.length() * (i + 1) / count});
        }
    }

    QList<QRect> made;
    const QList<Span> rows = widened(lines, picture.height());
    for (qsizetype i = 0; i < rows.size(); ++i) {
        QList<Span> columns = widened(found[i], picture.width());
        if (text.isRightToLeft()) std::reverse(columns.begin(), columns.end());
        for (const Span &column : std::as_const(columns)) made.append(QRect(column.from, rows[i].from, column.length(), rows[i].length()));
    }
    return made;
}

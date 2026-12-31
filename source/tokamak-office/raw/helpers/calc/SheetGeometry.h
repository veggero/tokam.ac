// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

#include <QBasicTimer>

// The columns of a sheet, or its rows: how large each is, which are hidden, how
// they are grouped. Their places are in pixels of the screen, for a number of
// pixels a twip: LibreOffice draws each in a whole number of them.
class SheetAxis
{
public:
    struct Group {
        int first, last;
        bool folded;
        // Among the level's, the ones not seen counted too.
        int number;
    };

    void read(const QVariantMap &said);
    int count() const { return m_spans.isEmpty() ? 0 : m_spans.last().last + 1; }
    // Where it begins; count() is the end of the sheet.
    double start(int index, double factor) const;
    double size(int index, double factor) const { return start(index + 1, factor) - start(index, factor); }
    // The one at this pixel, never a hidden one.
    int at(double pixel, double factor) const;
    int twips(int index) const;
    bool hidden(int index) const;
    // By level, the outermost first.
    const QList<QList<Group>> &groups() const { return m_groups; }

private:
    struct Span {
        int last;
        int size; // twips
        bool hidden;
    };
    static double pixels(const Span &span, double factor);
    qsizetype spanOf(int index) const;
    void measure(double factor) const;

    QList<Span> m_spans;
    QList<QList<Group>> m_groups;
    // Where each span ends, for the factor last asked for.
    mutable QList<double> m_ends;
    mutable double m_factor = 0;
};

// The sheet a document shows, kept as LibreOffice has it.
class SheetGeometry : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("A DocumentView has one")
    // The columns go from right to left.
    // From right to left. LibreOffice only says so when it changes, not when another sheet is: set by who asks.
    Q_PROPERTY(bool mirrored READ mirrored WRITE setMirrored NOTIFY changed)
    // How many stay in place.
    Q_PROPERTY(int frozenColumns READ frozenColumns NOTIFY changed)
    Q_PROPERTY(int frozenRows READ frozenRows NOTIFY changed)

public:
    explicit SheetGeometry(QObject *parent = nullptr);

    void setDocument(OfficeDocument *document);
    const SheetAxis &columns() const { return m_columns; }
    const SheetAxis &rows() const { return m_rows; }
    const SheetAxis &axis(bool vertical) const { return vertical ? m_rows : m_columns; }
    bool mirrored() const { return m_mirrored; }
    void setMirrored(bool mirrored);
    int frozenColumns() const { return m_frozenColumns; }
    int frozenRows() const { return m_frozenRows; }
    int frozen(bool vertical) const { return vertical ? m_frozenRows : m_frozenColumns; }

    // "A", "AB" for 27, and "AB12" for a cell.
    Q_INVOKABLE static QString columnName(int column);
    Q_INVOKABLE static QString rangeName(const QRect &cells);

Q_SIGNALS:
    void changed();

protected:
    void timerEvent(QTimerEvent *event) override;

private:
    void ask();

    QPointer<OfficeDocument> m_document;
    SheetAxis m_columns;
    SheetAxis m_rows;
    int m_frozenColumns = 0;
    int m_frozenRows = 0;
    bool m_mirrored = false;
    QBasicTimer m_due;
};

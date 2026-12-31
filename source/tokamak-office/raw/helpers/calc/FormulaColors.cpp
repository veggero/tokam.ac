// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "FormulaColors.h"

#include <QRegularExpression>

FormulaColors::FormulaColors(QObject *parent)
    : QSyntaxHighlighter(parent)
{
}

void FormulaColors::setTarget(QQuickTextDocument *target)
{
    if (m_target == target) return;
    m_target = target;
    setDocument(target ? target->textDocument() : nullptr);
    Q_EMIT changed();
}

void FormulaColors::setReferences(const QVariantList &references)
{
    if (m_references == references) return;
    m_references = references;
    rehighlight();
    Q_EMIT changed();
}

void FormulaColors::highlightBlock(const QString &text)
{
    if (currentBlock().blockNumber() == 0 && !text.startsWith(QLatin1Char('='))) return;
    static const QRegularExpression parts(QStringLiteral("\"[^\"]*\"?|(?:\\$?(?:'[^']+'|[\\p{L}\\p{N}_]+)\\.)?\\$?[A-Za-z]{1,3}\\$?[0-9]{1,7}(?::\\$?[A-Za-z]{1,3}\\$?[0-9]{1,7})?(?![\\p{L}\\p{N}_(])"));
    for (auto it = parts.globalMatch(text); it.hasNext();) {
        const QRegularExpressionMatch match = it.next();
        QTextCharFormat format;
        if (match.captured().startsWith(QLatin1Char('"'))) {
            format.setForeground(m_quoted);
        } else {
            QString name = match.captured().toUpper().remove(QLatin1Char('$'));
            name = name.mid(name.lastIndexOf(QLatin1Char('.')) + 1);
            for (const QVariant &one : std::as_const(m_references)) {
                const QVariantMap reference = one.toMap();
                if (reference.value(QStringLiteral("range")).toString() == name) format.setForeground(reference.value(QStringLiteral("color")).value<QColor>());
            }
        }
        setFormat(int(match.capturedStart()), int(match.capturedLength()), format);
    }
}

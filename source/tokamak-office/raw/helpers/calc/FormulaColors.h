// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QColor>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>
#include <QVariantList>

// The colours of a formula as it is written: each reference has the one of its
// frame on the sheet, words between quotes are set apart.
class FormulaColors : public QSyntaxHighlighter
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *target READ target WRITE setTarget NOTIFY changed)
    // [{ range: "D6:D8", color }], as DocumentView gives them.
    Q_PROPERTY(QVariantList references MEMBER m_references WRITE setReferences NOTIFY changed)
    Q_PROPERTY(QColor quoted MEMBER m_quoted NOTIFY changed)

public:
    explicit FormulaColors(QObject *parent = nullptr);
    QQuickTextDocument *target() const { return m_target; }
    void setTarget(QQuickTextDocument *target);
    void setReferences(const QVariantList &references);

Q_SIGNALS:
    void changed();

protected:
    void highlightBlock(const QString &text) override;

private:
    QQuickTextDocument *m_target = nullptr;
    QVariantList m_references;
    QColor m_quoted;
};

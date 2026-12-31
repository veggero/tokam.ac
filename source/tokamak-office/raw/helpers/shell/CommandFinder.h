// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

// The commands typing a few words finds: LibreOffice's for the document, and
// the application's own actions. What was run last comes first.
class CommandFinder : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument::Kind kind MEMBER m_kind WRITE setKind NOTIFY changed)
    // [{ id, name, keywords, key, icon }], whose ids no command of LibreOffice's has.
    Q_PROPERTY(QVariantList own MEMBER m_own WRITE setOwn NOTIFY changed)

public:
    explicit CommandFinder(QObject *parent = nullptr);

    void setKind(OfficeDocument::Kind kind);
    void setOwn(const QVariantList &own);

    // The entries `query` finds, the best first, each `enabled` or not; with none typed those run last, `recent` in them, then all by name.
    Q_INVOKABLE QVariantList find(const QString &query) const;
    // Asks which can be used where the caret is, all but `always`, which the window does by itself; `changed` follows if they differ.
    Q_INVOKABLE void look(OfficeDocument *document, const QStringList &always);
    // Notes that one was run.
    Q_INVOKABLE void ran(const QString &id);

Q_SIGNALS:
    void changed();

private:
    void forget();
    const QVariantList &items() const;
    OfficeDocument::Kind m_kind = OfficeDocument::None;
    QVariantList m_own;
    QStringList m_always;
    QSet<QString> m_disabled;
    // Put together when first looked in.
    mutable QVariantList m_items;
    QStringList m_recent;
};

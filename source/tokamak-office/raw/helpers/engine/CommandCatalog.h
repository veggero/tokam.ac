// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "OfficeDocument.h"

// Every command LibreOffice has, by the words and the keys it gives it. Read once,
// aside, from its own lists: until then (`ready`) a command has neither.
class CommandCatalog : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    // The keys the window takes before a document of each kind sees them, as this system spells them: [[text], [text], [text]].
    Q_PROPERTY(QVariantList taken MEMBER m_taken NOTIFY readyChanged)

public:
    explicit CommandCatalog(QObject *parent = nullptr);

    bool ready() const { return !m_commands.isEmpty(); }
    // What a button or a menu says: "Bold", "Paragraph…".
    Q_INVOKABLE QString label(const QString &command, OfficeDocument::Kind kind) const;
    // The same with more words where there are more, and its key after: "Insert Comment (Ctrl+Alt+C)".
    Q_INVOKABLE QString tip(const QString &command, OfficeDocument::Kind kind) const;
    // The key LibreOffice runs it with, as this system spells it, or empty.
    Q_INVOKABLE QString key(const QString &command, OfficeDocument::Kind kind) const;
    // [{ id, name, keywords, description, key }] of all there are for a document of this kind, as FuzzyMatch wants them.
    Q_INVOKABLE QVariantList all(OfficeDocument::Kind kind) const;
    // Leaves out of all() what the document's LibreOffice has no answer for; asked once for each kind.
    void check(OfficeDocument *document);
    // Those of all() a key runs in LibreOffice, or whose keys were changed: [{ id, name, keys }], as KeyTable wants them, `keys` portable.
    Q_INVOKABLE QVariantList withKeys(OfficeDocument::Kind kind, const QStringList &others) const;
    // The keys chosen in the settings for commands of a kind, { command: [portable] }, over LibreOffice's own.
    Q_INVOKABLE void setChosen(OfficeDocument::Kind kind, const QVariantMap &chosen);
    // What an engine is told to have those chosen: [{ command, keys: [code], gone: [code] }], a code being { KeyCode, Modifiers }.
    QVariantList keyChanges(OfficeDocument::Kind kind) const;

Q_SIGNALS:
    void readyChanged();

private:
    struct Command {
        QString label, context, popup, tooltip;
    };
    struct Lists {
        // By module: "WriterCommands", "GenericCommands"…
        QHash<QString, QHash<QString, Command>> commands;
        // By module: "Global", "com.sun.star.text.TextDocument"…; portable ones, the shortest first.
        QHash<QString, QHash<QString, QStringList>> keys;
    };
    static Lists read(const QString &folder);
    const Command *find(const QString &command, OfficeDocument::Kind kind) const;
    // LibreOffice's own for the command, those the window takes left out.
    QStringList ownKeys(const QString &command, OfficeDocument::Kind kind) const;

    QHash<QString, QHash<QString, Command>> m_commands;
    QHash<QString, QHash<QString, QStringList>> m_keys;
    QVariantList m_taken;
    QHash<int, QVariantMap> m_chosen;
    QHash<int, QSet<QString>> m_unknown;
};

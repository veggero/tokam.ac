// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/EngineProcess.h"
#include "engine/OfficeDocument.h"

#include <QFileSystemWatcher>
#include <QHash>
#include <QPointer>

// What the Settings window says, in LibreOffice's own words: written into the
// profile an engine starts with, and told to the ones already running.
class EngineSettings : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Whether anything was changed in LibreOffice's own options.
    Q_PROPERTY(bool adopted READ adopted NOTIFY adoptedChanged)

public:
    explicit EngineSettings(QObject *parent = nullptr);

    // One of LibreOffice's: its path and name in the registry, its value as written there, and its type ("string", "boolean", "short", "int").
    struct Value {
        QString path, name, value;
        const char *type;
    };
    static QList<Value> values();
    // The registry an engine starts with: these values, then what was changed in LibreOffice's own options.
    static void write(const QString &profile);
    // The colors a person added in an engine that ends, for the next ones.
    static void keepColors(const QString &profile);

    // The document's engine brought in step with the settings and the keys chosen for its commands.
    Q_INVOKABLE void apply(OfficeDocument *document);
    // The engine that waits for the next document, started again with the settings as they are now.
    Q_INVOKABLE static void renew() { EngineProcess::renewSpare(); }
    // LibreOffice's own options over `document`; what is changed in them is kept for every document opened from then on.
    Q_INVOKABLE void openOptions(OfficeDocument *document);
    bool adopted() const;
    Q_INVOKABLE void forgetAdopted();

    // What is corrected while typing unless chosen otherwise, by LibreOffice's names.
    Q_INVOKABLE static QString corrections();
    // [{ id, text }] of the languages there is a spelling dictionary for, by name.
    Q_INVOKABLE static QVariantList languages();
    // The words the user added to the dictionary.
    Q_INVOKABLE static QStringList ownWords();
    Q_INVOKABLE static void setOwnWords(const QStringList &words);

Q_SIGNALS:
    void adoptedChanged();

private:
    void adopt();

    // The registry of the engine whose options are open, and its items as it was before them.
    QFileSystemWatcher m_watcher;
    QString m_registry;
    QHash<QString, QByteArray> m_before;
};

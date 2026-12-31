// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

#include <QLockFile>
#include <memory>

// The copy of one document's unsaved work, kept aside in the application's own
// folder while it is open. What a session that ended badly left there is
// offered back: a copy whose lock nobody holds any more.
class Autosave
{
public:
    Autosave();
    // Takes over a copy left behind.
    explicit Autosave(const QString &file);

    // Where the document is to be written for `write()` to keep.
    QString file(OfficeDocument::Kind kind);
    bool exists() const { return !m_when.isNull(); }
    QString path() const { return m_path; }
    QDateTime when() const { return m_when; }
    // Notes what was just written is of `document`, "" for one never saved, under that name.
    void written(const QUrl &document, const QString &name, OfficeDocument::Kind kind);
    void remove();

    // [{ recovery, document, name, kind, when }], the newest first.
    static QVariantList leftBehind();
    static void discard(const QUrl &recovery);

private:
    void lock();
    QString m_base;
    QString m_path;
    QDateTime m_when;
    std::unique_ptr<QLockFile> m_lock;
};

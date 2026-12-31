// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "Autosave.h"

#include <QDateTime>
#include <QFileSystemWatcher>
#include <QTemporaryDir>
#include <functional>

class KJob;

// A document's life between its file and the window: opened from wherever it
// is, saved back, autosaved, watched for changes by others, and asked about
// before it closes. The document does what LibreOffice does; this decides when.
//
// A save that must ask first is held while the window asks: where to write it
// (saveLocationAsked: saveTo() or cancel()), whether to keep a format that may
// lose something (formatAsked: keepFormat() or cancel()), whether to write over
// what somebody else wrote (replaceAsked: replace() or cancel()). So is a close,
// for unsaved changes (unsavedChangesAsked: saveFirst(), discard() or cancel()).
class DocumentSession : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY documentChanged REQUIRED)
    // Whether Save asks for another place: a file only to be read, or open somewhere else.
    Q_PROPERTY(bool readOnly READ readOnly NOTIFY changed)
    // Why there is no document: with its status Failed, or with a file that could not even be fetched.
    Q_PROPERTY(QString problem READ problem NOTIFY changed)
    // What is on its way to or from another computer ("Downloading…"), and how far it is; empty when nothing is.
    Q_PROPERTY(QString transfer READ transfer NOTIFY transferChanged)
    Q_PROPERTY(qreal transferred READ transferred NOTIFY transferChanged)
    // When its work was last kept aside; invalid when there is nothing kept.
    Q_PROPERTY(QDateTime autosaved READ autosaved NOTIFY autosavedChanged)
    // In seconds; 0 for never.
    Q_PROPERTY(int autosaveInterval READ autosaveInterval WRITE setAutosaveInterval NOTIFY changed)
    // Whether saving in a format of others is asked about at all.
    Q_PROPERTY(bool asksFormat MEMBER m_asksFormat NOTIFY changed)

public:
    explicit DocumentSession(QObject *parent = nullptr);
    ~DocumentSession() override;

    OfficeDocument *document() const { return m_document; }
    void setDocument(OfficeDocument *document);
    bool readOnly() const { return m_readOnly; }
    QString problem() const { return m_problem; }
    QString transfer() const { return m_transfer; }
    qreal transferred() const { return m_transferred; }
    QDateTime autosaved() const { return m_autosave->when(); }
    int autosaveInterval() const { return m_autosaveDue.interval() / 1000; }
    void setAutosaveInterval(int seconds);

    Q_INVOKABLE void create(OfficeDocument::Kind kind);
    Q_INVOKABLE void open(const QUrl &file, bool macros = false);
    // A new document that starts as the file is: a template, an earlier version, a copy.
    Q_INVOKABLE void openNew(const QUrl &file, const QString &name);
    // One of Autosave's `leftBehind`.
    Q_INVOKABLE void restore(const QVariantMap &recovery);
    // The version put in the document's place, unsaved.
    Q_INVOKABLE void restoreVersion(const QUrl &version);
    // Again, after the engine stopped: from its autosave when there is one, as is what is not saved.
    Q_INVOKABLE void reopen();
    // Again from its file, what is not saved going; or, `macros`, as it is now but with its macros running.
    Q_INVOKABLE void reload();
    Q_INVOKABLE void allowMacros();

    Q_INVOKABLE void save();
    // `asked`: whether the one who chose it knows it writes over a file there.
    Q_INVOKABLE void saveTo(const QUrl &file, bool asked = true);
    Q_INVOKABLE void saveCopyTo(const QUrl &file) { exportTo(file, {}, {}); }
    // The document as it is, in `format` (an extension) with LibreOffice's options for it; the document stays where it was.
    Q_INVOKABLE void exportTo(const QUrl &file, const QString &format, const QString &options);
    Q_INVOKABLE void saveTemplate(const QString &name);
    Q_INVOKABLE void keepFormat();
    Q_INVOKABLE void replace();
    // The file under another name or in another folder.
    Q_INVOKABLE void moveTo(const QUrl &file);

    // Whether it may close now; otherwise it asks, and closeApproved() or closeDeclined() follows.
    Q_INVOKABLE bool mayClose();
    Q_INVOKABLE void saveFirst();
    Q_INVOKABLE void discard();
    Q_INVOKABLE void cancel();

Q_SIGNALS:
    void documentChanged();
    void changed();
    void transferChanged();
    void autosavedChanged();
    void saveLocationAsked();
    // `format` is the extension it would keep.
    void formatAsked(const QString &format);
    // Over `file`, the document's own when somebody else changed it since.
    void replaceAsked(const QUrl &file, bool changed);
    void unsavedChangesAsked();
    void closeApproved();
    void closeDeclined();
    void saved();

private:
    void reset();
    void openLocal(const QUrl &file, const QUrl &as, bool macros);
    void fail(const QString &problem);
    void proceed(const QUrl &to);
    void write();
    void finish(const QString &error);
    bool held(const QString &path) const;
    void upload(const QString &from, const QUrl &to, std::function<void(const QString &)> done);
    void follow(KJob *job, const QString &what);
    void onStatus();
    void onDiskChange();
    void watch();
    void autosaveNow();
    void withCopy(std::function<void(const QString &)> then);
    // A path in the document's own folder of this session's, for a file called `name`.
    QString aside(const QString &name);
    struct Stamp {
        QDateTime modified;
        qint64 size = -1;
        bool operator==(const Stamp &other) const { return modified == other.modified && size == other.size; }
    };
    static Stamp stampOf(const QUrl &file);
    int say(int severity, const QString &title, const QString &detail = {}, const QVariantList &actions = {});

    QPointer<OfficeDocument> m_document;
    bool m_readOnly = false;
    QString m_problem;
    QString m_transfer;
    qreal m_transferred = 0;
    QPointer<KJob> m_job;
    std::unique_ptr<Autosave> m_autosave;
    std::unique_ptr<QTemporaryDir> m_aside;
    QTimer m_autosaveDue;
    // The last time the document was drawn anew, and the last autosave: nothing to keep when it was not since.
    QDateTime m_touched;
    bool m_autosaving = false;
    QFileSystemWatcher m_watcher;
    QTimer m_lookDue;
    Stamp m_stamp;
    int m_diskNotice = 0;
    // The save held or under way.
    QUrl m_to;
    bool m_replaces = false;
    bool m_savesAgain = false;
    bool m_asksFormat = true;
    QStringList m_formatsKept;
    bool m_closing = false;
};

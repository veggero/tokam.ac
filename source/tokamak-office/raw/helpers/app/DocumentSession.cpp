// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DocumentSession.h"
#include "AppNotifier.h"
#include "AsideFolder.h"
#include "DocumentPictures.h"
#include "DocumentVersions.h"
#include "Places.h"
#include "RecentFiles.h"
#include "Templates.h"
#include "engine/FileFormats.h"

#include <KIO/CopyJob>
#include <KIO/FileCopyJob>
#include <KIO/StatJob>
#include <KLocalizedString>
#include <QDir>
#include <QFileInfo>

namespace
{
constexpr KIO::JobFlags quietly = KIO::HideProgressInfo;
QString nameOf(const QUrl &file) { return QFileInfo(file.fileName()).completeBaseName(); }
}

DocumentSession::DocumentSession(QObject *parent)
    : QObject(parent)
    , m_autosave(std::make_unique<Autosave>())
{
    m_autosaveDue.setInterval(60000);
    connect(&m_autosaveDue, &QTimer::timeout, this, &DocumentSession::autosaveNow);
    m_autosaveDue.start();
    // A program that saves writes more than once, or a new file in the old one's place.
    m_lookDue.setSingleShot(true);
    m_lookDue.setInterval(500);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_lookDue, QOverload<>::of(&QTimer::start));
    connect(&m_lookDue, &QTimer::timeout, this, &DocumentSession::onDiskChange);
}

DocumentSession::~DocumentSession()
{
    if (m_job) m_job->kill();
}

void DocumentSession::setDocument(OfficeDocument *document)
{
    if (m_document || !document) return;
    m_document = document;
    connect(document, &OfficeDocument::statusChanged, this, &DocumentSession::onStatus);
    connect(document, &OfficeDocument::modifiedChanged, this, [this] { if (AppNotifier::instance()->shows(m_diskNotice)) onDiskChange(); });
    connect(document, &OfficeDocument::contentChanged, this, [this] { m_touched = QDateTime::currentDateTime(); });
    Q_EMIT documentChanged();
}

int DocumentSession::say(int severity, const QString &title, const QString &detail, const QVariantList &actions)
{
    return AppNotifier::instance()->post(AppNotifier::Severity(severity), title, detail, actions, m_document);
}

void DocumentSession::setAutosaveInterval(int seconds)
{
    if (seconds == autosaveInterval() && (seconds > 0) == m_autosaveDue.isActive()) return;
    m_autosaveDue.setInterval(seconds * 1000);
    if (seconds > 0) m_autosaveDue.start();
    else m_autosaveDue.stop();
    Q_EMIT changed();
}

QString DocumentSession::aside(const QString &name)
{
    if (!m_aside) m_aside = asideFolder();
    return m_aside->filePath(name);
}

// ---- opening

void DocumentSession::reset()
{
    if (m_job) m_job->kill();
    if (!m_watcher.files().isEmpty()) m_watcher.removePaths(m_watcher.files());
    AppNotifier::instance()->dismiss(m_diskNotice);
    m_readOnly = false;
    m_problem.clear();
    m_formatsKept.clear();
    m_touched = {};
    Q_EMIT changed();
}

void DocumentSession::fail(const QString &problem)
{
    m_problem = problem;
    Q_EMIT changed();
}

void DocumentSession::create(OfficeDocument::Kind kind)
{
    reset();
    m_document->create(kind);
}

void DocumentSession::open(const QUrl &file, bool macros)
{
    reset();
    m_document->setName(nameOf(file));
    if (file.isLocalFile()) return openLocal(file, file, macros);

    // A place of the desktop's may be a folder of this computer after all.
    KIO::StatJob *look = KIO::mostLocalUrl(file, quietly);
    follow(look, i18n("Connecting to %1…", file.host().isEmpty() ? file.scheme() : file.host()));
    connect(look, &KJob::result, this, [this, look, file, macros] {
        if (look->mostLocalUrl().isLocalFile()) return openLocal(look->mostLocalUrl(), look->mostLocalUrl(), macros);
        const QUrl copy = QUrl::fromLocalFile(aside(file.fileName()));
        auto *job = KIO::file_copy(file, copy, -1, quietly | KIO::Overwrite);
        follow(job, i18n("Downloading…"));
        connect(job, &KJob::result, this, [this, job, file, copy, macros] {
            if (job->error()) return fail(job->errorString());
            openLocal(copy, file, macros);
        });
    });
}

void DocumentSession::openLocal(const QUrl &file, const QUrl &as, bool macros)
{
    const QString path = file.toLocalFile();
    const QFileInfo info(path);
    if (!info.isFile() || !info.isReadable() || info.size() == 0) {
        m_document->setName(nameOf(as));
        return fail(Places::whyNotOpened(file, {}));
    }
    QUrl opened = file;
    if (as.isLocalFile()) {
        const QString holder = Places::heldBy(path, m_document->profile());
        m_readOnly = !info.isWritable() || !holder.isEmpty();
        // LibreOffice would take no typing in it: a copy of it does, and is saved elsewhere.
        if (m_readOnly) {
            const QString copy = aside(info.fileName());
            QFile::remove(copy);
            QFile::copy(path, copy);
            QFile::setPermissions(copy, QFile::ReadOwner | QFile::WriteOwner);
            opened = QUrl::fromLocalFile(copy);
            say(AppNotifier::Info, !info.isWritable() ? i18n("“%1” is read-only", nameOf(as)) : i18n("“%1” is open in %2", nameOf(as), holder),
                i18n("Saving it asks for another place."));
        }
    }
    m_stamp = stampOf(as);
    m_document->openAs(opened, as, false, macros);
    if (!macros && Places::hasMacros(path))
        say(AppNotifier::Warning, i18n("The macros in “%1” are off", nameOf(as)),
            i18n("Macros are small programs inside a document. They can do whatever you can on this computer, so they only run when you allow them."),
            {AppNotifier::action(i18n("Allow Macros…"), QStringLiteral("system-run"), QStringLiteral("allowMacros"), {}, true)});
    watch();
    Q_EMIT changed();
}

void DocumentSession::openNew(const QUrl &file, const QString &name)
{
    reset();
    // The document is saved elsewhere, and the file itself may not be writable.
    const QString copy = aside(QFileInfo(file.toLocalFile()).fileName());
    QFile::remove(copy);
    if (!QFile::copy(file.toLocalFile(), copy)) {
        m_document->setName(name);
        return fail(Places::whyNotOpened(file, {}));
    }
    QFile::setPermissions(copy, QFile::ReadOwner | QFile::WriteOwner);
    m_document->openAs(QUrl::fromLocalFile(copy), {}, false);
    m_document->setName(name);
}

void DocumentSession::restore(const QVariantMap &recovery)
{
    reset();
    const QUrl file = recovery.value(QStringLiteral("recovery")).toUrl(), document = recovery.value(QStringLiteral("document")).toUrl();
    m_autosave = std::make_unique<Autosave>(file.toLocalFile());
    const QString copy = aside(QStringLiteral("recovered-") + QFileInfo(file.toLocalFile()).fileName());
    QFile::remove(copy);
    QFile::copy(file.toLocalFile(), copy);
    m_stamp = stampOf(document);
    m_document->openAs(QUrl::fromLocalFile(copy), document, true);
    if (document.isEmpty()) m_document->setName(recovery.value(QStringLiteral("name")).toString());
    watch();
    Q_EMIT autosavedChanged();
}

void DocumentSession::restoreVersion(const QUrl &version)
{
    const QUrl file = m_document->file();
    const QString copy = aside(QStringLiteral("version-") + QFileInfo(version.toLocalFile()).fileName());
    QFile::remove(copy);
    QFile::copy(version.toLocalFile(), copy);
    m_document->openAs(QUrl::fromLocalFile(copy), file, true);
}

void DocumentSession::reopen()
{
    const QUrl file = m_document->file();
    if (m_autosave->exists()) {
        const QString name = m_document->name();
        restore({{QStringLiteral("recovery"), QUrl::fromLocalFile(m_autosave->path())}, {QStringLiteral("document"), file}, {QStringLiteral("name"), name}});
    } else if (!file.isEmpty()) {
        open(file, m_document->macros());
    } else {
        create(m_document->kind());
    }
}

void DocumentSession::reload()
{
    m_autosave->remove();
    Q_EMIT autosavedChanged();
    open(m_document->file(), m_document->macros());
}

void DocumentSession::allowMacros()
{
    if (!m_document->modified()) return open(m_document->file(), true);
    withCopy([this](const QString &copy) { m_document->openAs(QUrl::fromLocalFile(copy), m_document->file(), true, true); });
}

// The document as it is now, in a file aside.
void DocumentSession::withCopy(std::function<void(const QString &)> then)
{
    const QString format = FileFormats::ownExtension(m_document->kind()), copy = aside(QStringLiteral("now.") + format);
    m_document->writeCopy(QUrl::fromLocalFile(copy), format, {}, [this, copy, then = std::move(then)](const QString &error) {
        if (error.isEmpty()) then(copy);
        else say(AppNotifier::Error, i18n("Could not open “%1” again", m_document->name()), Places::whyNotSaved(copy, error));
    });
}

void DocumentSession::onStatus()
{
    switch (m_document->status()) {
    case OfficeDocument::Ready:
        if (!m_document->file().isEmpty()) {
            RecentFiles::instance()->record(m_document->file(), m_document->kind());
            if (!m_document->modified()) DocumentPictures::take(m_document, Places::real(m_document->file()));
        }
        break;
    case OfficeDocument::Failed: fail(Places::whyNotOpened(m_document->file(), m_document->error())); break;
    case OfficeDocument::Crashed:
        // Whatever was held asks nothing of a document that is not there.
        if (m_closing) cancel();
        break;
    default: break;
    }
}

// ---- what others do to the file

DocumentSession::Stamp DocumentSession::stampOf(const QUrl &file)
{
    const QFileInfo info(file.toLocalFile());
    return file.isLocalFile() && info.exists() ? Stamp{info.lastModified(), info.size()} : Stamp{};
}

void DocumentSession::watch()
{
    const QString path = m_document->file().toLocalFile();
    const QStringList watched = m_watcher.files();
    if (watched == QStringList{path}) return;
    if (!watched.isEmpty()) m_watcher.removePaths(watched);
    if (QFileInfo::exists(path)) m_watcher.addPath(path);
}

void DocumentSession::onDiskChange()
{
    if (m_document->saving()) return;
    watch();
    const Stamp now = stampOf(m_document->file());
    // Gone for now: a save, or a file put back later, writes it again.
    if (now.size < 0 || now == m_stamp) return;
    AppNotifier::instance()->dismiss(m_diskNotice);
    m_diskNotice = say(AppNotifier::Warning, i18n("“%1” was changed by another program", m_document->name()),
                       m_document->modified() ? i18n("Reloading it loses the changes you have not saved. Keeping yours, saving asks before writing over the other ones.")
                                              : i18n("Reload it to see what changed."),
                       {AppNotifier::action(i18n("Reload"), QStringLiteral("view-refresh"), QStringLiteral("reload")),
                        AppNotifier::action(m_document->modified() ? i18n("Keep Mine") : i18n("Keep"), QString(), QStringLiteral("keep"))});
}

// ---- saving

void DocumentSession::save()
{
    if (m_document->status() != OfficeDocument::Ready) return;
    if (m_document->saving() || !m_transfer.isEmpty()) {
        m_savesAgain = true;
        return;
    }
    if (m_document->file().isEmpty() || m_readOnly) Q_EMIT saveLocationAsked();
    else proceed(m_document->file());
}

void DocumentSession::saveTo(const QUrl &file, bool asked)
{
    m_replaces = asked;
    proceed(file);
}

void DocumentSession::proceed(const QUrl &to)
{
    m_to = to;
    const QString format = FileFormats::formatFor(to, m_document->kind());
    if (m_asksFormat && FileFormats::isForeign(to) && !m_formatsKept.contains(format)) {
        Q_EMIT formatAsked(format);
        return;
    }
    const bool own = to == m_document->file();
    if (!m_replaces && stampOf(to).size >= 0 && !(own && stampOf(to) == m_stamp)) {
        Q_EMIT replaceAsked(to, own);
        return;
    }
    write();
}

void DocumentSession::keepFormat()
{
    m_formatsKept << FileFormats::formatFor(m_to, m_document->kind());
    proceed(m_to);
}

void DocumentSession::replace()
{
    m_replaces = true;
    proceed(m_to);
}

void DocumentSession::write()
{
    AppNotifier::instance()->dismiss(m_diskNotice);
    const QUrl to = m_to;
    if (to.isLocalFile()) {
        const QString path = to.toLocalFile();
        if (held(path)) return finish(QStringLiteral("locked"));
        if (QFileInfo::exists(path)) DocumentVersions::keepBefore(to, path);
        // The version kept is ours, not a change of somebody else's.
        m_document->store(to, to, [this](const QString &error) { finish(error); });
        return;
    }
    // LibreOffice writes on this computer, and the file goes from there to its place.
    const QString copy = aside(to.fileName());
    m_document->store(QUrl::fromLocalFile(copy), to, [this, copy, to](const QString &error) {
        if (!error.isEmpty()) return finish(error);
        upload(copy, to, [this](const QString &problem) {
            // Known as saved by now, it is not.
            if (!problem.isEmpty()) m_document->markModified();
            finish(problem);
        });
    });
}

// Whether somebody else has a file open: LibreOffice would wait for them for ever.
// The lock of one that crashed goes with the question.
bool DocumentSession::held(const QString &path) const { return !Places::heldBy(path, m_document->profile()).isEmpty(); }

void DocumentSession::upload(const QString &from, const QUrl &to, std::function<void(const QString &)> done)
{
    auto *job = KIO::file_copy(QUrl::fromLocalFile(from), to, -1, quietly | KIO::Overwrite);
    follow(job, i18n("Uploading…"));
    connect(job, &KJob::result, this, [job, done = std::move(done)] { done(job->error() ? job->errorString() : QString()); });
}

void DocumentSession::follow(KJob *job, const QString &what)
{
    m_job = job;
    m_transfer = what;
    m_transferred = 0;
    Q_EMIT transferChanged();
    connect(job, &KJob::percentChanged, this, [this](KJob *, unsigned long percent) { m_transferred = percent / 100.0; Q_EMIT transferChanged(); });
    connect(job, &KJob::result, this, [this] { m_transfer.clear(); Q_EMIT transferChanged(); });
}

void DocumentSession::finish(const QString &error)
{
    m_replaces = false;
    const bool closing = std::exchange(m_closing, false);
    if (!error.isEmpty()) {
        m_savesAgain = false;
        const QString why = m_to.isLocalFile() ? Places::whyNotSaved(m_to.toLocalFile(), error) : error;
        say(AppNotifier::Error, i18n("Could not save “%1”", m_document->name()), why,
            {AppNotifier::action(i18n("Try Again"), QStringLiteral("document-save"), QStringLiteral("save")),
             AppNotifier::action(i18n("Save As…"), QStringLiteral("document-save-as"), QStringLiteral("saveAs"))});
        if (closing) Q_EMIT closeDeclined();
        return;
    }
    m_readOnly = false;
    m_stamp = stampOf(m_to);
    watch();
    m_autosave->remove();
    m_touched = {};
    RecentFiles::instance()->record(m_to, m_document->kind());
    DocumentPictures::take(m_document, Places::real(m_to));
    Q_EMIT changed();
    Q_EMIT autosavedChanged();
    Q_EMIT saved();
    if (std::exchange(m_savesAgain, false) && m_document->modified()) save();
    if (closing) Q_EMIT closeApproved();
}

void DocumentSession::exportTo(const QUrl &file, const QString &format, const QString &options)
{
    const bool copy = format.isEmpty();
    const QString path = file.isLocalFile() ? file.toLocalFile() : aside(file.fileName());
    const auto told = [this, file, path, copy](const QString &error) {
        const QString done = copy ? i18n("Saved a copy as “%1”", file.fileName()) : i18n("Exported “%1”", file.fileName());
        if (error.isEmpty() && file.isLocalFile()) AppNotifier::instance()->written(done, path, m_document, !copy && QFileInfo::exists(path));
        else if (error.isEmpty()) say(AppNotifier::Info, done, Places::folderOf(file));
        else say(AppNotifier::Error, copy ? i18n("Could not save the copy “%1”", file.fileName()) : i18n("Could not export “%1”", file.fileName()),
                 file.isLocalFile() ? Places::whyNotSaved(path, error) : error);
    };
    if (held(path)) return told(QStringLiteral("locked"));
    m_document->writeCopy(QUrl::fromLocalFile(path), copy ? FileFormats::formatFor(file, m_document->kind()) : format, options, [this, file, path, told](const QString &error) {
        if (error.isEmpty() && !file.isLocalFile()) upload(path, file, told);
        else told(error);
    });
}

void DocumentSession::saveTemplate(const QString &name)
{
    const QUrl file = Templates::fileFor(name, m_document->kind());
    m_document->writeCopy(file, QFileInfo(file.fileName()).suffix(), {}, [this, name, file](const QString &error) {
        if (error.isEmpty()) say(AppNotifier::Info, i18n("Saved the template “%1”", name), i18n("New documents can start from it, on the Templates page."));
        else say(AppNotifier::Error, i18n("Could not save the template “%1”", name), Places::whyNotSaved(file.toLocalFile(), error));
    });
}

void DocumentSession::moveTo(const QUrl &file)
{
    const QUrl from = m_document->file();
    if (file == from) return;
    // LibreOffice has it open where it is: it writes it there, and the old one goes once the new one is whole.
    m_to = file;
    if (file.isLocalFile() && held(file.toLocalFile())) return finish(QStringLiteral("locked"));
    m_document->store(file.isLocalFile() ? file : QUrl::fromLocalFile(aside(file.fileName())), file, [this, from, file](const QString &error) {
        const auto moved = [this, from, file](const QString &problem) {
            if (problem.isEmpty()) {
                KIO::file_delete(from, quietly);
                RecentFiles::instance()->moved(from, file);
                DocumentVersions::moved(from, file);
                DocumentPictures::forget(Places::real(from));
            } else if (!file.isLocalFile()) {
                m_document->markModified();
            }
            finish(problem);
        };
        if (error.isEmpty() && !file.isLocalFile()) upload(aside(file.fileName()), file, moved);
        else moved(error);
    });
}

// ---- keeping the work aside

void DocumentSession::autosaveNow()
{
    if (m_autosaving || !m_document || m_document->status() != OfficeDocument::Ready || !m_document->modified() || m_document->saving()) return;
    if (m_autosave->exists() && m_touched <= m_autosave->when()) return;
    // Not in the middle of a word: writing a long document takes LibreOffice a moment,
    // and puts what is typed in a cell into it as it is.
    if ((m_touched.msecsTo(QDateTime::currentDateTime()) < 2000 && m_touched.isValid()) || m_document->context() == QLatin1String("EditCell")) {
        QTimer::singleShot(2000, this, &DocumentSession::autosaveNow);
        return;
    }
    m_autosaving = true;
    const auto kind = m_document->kind();
    m_document->writeCopy(QUrl::fromLocalFile(m_autosave->file(kind)), FileFormats::ownExtension(kind), {}, [this, kind](const QString &error) {
        m_autosaving = false;
        // Saved meanwhile, there is nothing to keep.
        if (!m_document->modified()) QFile::remove(m_autosave->file(kind));
        else if (error.isEmpty()) m_autosave->written(m_document->file(), m_document->name(), kind);
        else qWarning("Could not autosave %s: %s", qPrintable(m_document->name()), qPrintable(error));
        Q_EMIT autosavedChanged();
    });
}

// ---- closing

bool DocumentSession::mayClose()
{
    if (m_document->status() == OfficeDocument::Ready && (m_document->saving() || !m_transfer.isEmpty())) {
        // The save under way closes it.
        m_closing = true;
        return false;
    }
    // One whose engine stopped stays among the recovered work.
    if (m_document->status() != OfficeDocument::Ready || !m_document->modified()) return true;
    m_closing = true;
    Q_EMIT unsavedChangesAsked();
    return false;
}

void DocumentSession::saveFirst()
{
    save();
}

void DocumentSession::discard()
{
    m_autosave->remove();
    m_closing = false;
    Q_EMIT closeApproved();
}

void DocumentSession::cancel()
{
    m_replaces = false;
    if (std::exchange(m_closing, false)) Q_EMIT closeDeclined();
}

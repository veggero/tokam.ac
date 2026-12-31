// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "EngineProcess.h"
#include "Protocol.h"
#include "Profile.h"
#include "settings/EngineSettings.h"

#include <KLocalizedString>
#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QLocalSocket>
#include <QPointer>
#include <QStandardPaths>
#include <QTimer>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <unistd.h>

static QPointer<EngineProcess> s_spare;

QString EngineProcess::libreOfficePath()
{
    static const QString path = [] {
        QStringList places{qEnvironmentVariable("TOKAMAKOFFICE_LIBREOFFICE"), QStringLiteral(BUILT_WITH_LIBREOFFICE), QStringLiteral("/app/libreoffice/program"),
                           QStringLiteral("/usr/lib/libreoffice/program"), QStringLiteral("/usr/lib64/libreoffice/program")};
        const QDir opt(QStringLiteral("/opt"));
        for (const QString &entry : opt.entryList({QStringLiteral("libreoffice*")}, QDir::Dirs, QDir::Name | QDir::Reversed))
            places << opt.filePath(entry + QStringLiteral("/program"));
        for (const QString &place : std::as_const(places)) {
            if (place.isEmpty()) continue;
            for (const char *library : {"libsofficeapp.so", "libmergedlo.so"})
                if (QFileInfo::exists(place + QLatin1Char('/') + QLatin1String(library))) {
                    // Its words in this language, to know them again in what it says.
                    KLocalizedString::addDomainLocaleDir("vcl", place + QStringLiteral("/resource"));
                    return place;
                }
        }
        return QString();
    }();
    return path;
}

static QString enginePath()
{
    // Beside the application, as built and as a package may put it, or where it is installed.
    const QString beside = QCoreApplication::applicationDirPath() + QStringLiteral("/tokamak-office-engine");
    return QFileInfo::exists(beside) ? beside : QStringLiteral(ENGINE_INSTALL_PATH);
}

static QString profilesFolder()
{
    const QString folder = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    QDir().mkpath(folder);
    return folder;
}

bool EngineProcess::runs(const QString &profile)
{
    QFile pid(profile + QStringLiteral("/pid"));
    if (!pid.open(QIODevice::ReadOnly)) return false;
    QFile process(QStringLiteral("/proc/%1/cmdline").arg(QString::fromLatin1(pid.readAll())));
    return process.open(QIODevice::ReadOnly) && process.readAll().contains(profile.toUtf8());
}

// The profiles an application that ended badly left behind.
static void sweepProfiles()
{
    static bool swept = false;
    if (std::exchange(swept, true)) return;
    const QDateTime old = QDateTime::currentDateTime().addSecs(-60);
    for (const QFileInfo &profile : QDir(profilesFolder()).entryInfoList({QStringLiteral("engine-*")}, QDir::Dirs))
        if (profile.lastModified() < old && !EngineProcess::runs(profile.filePath())) QDir(profile.filePath()).removeRecursively();
}

EngineProcess::EngineProcess(QObject *parent)
    : QObject(parent)
    , m_profile(profilesFolder() + QStringLiteral("/engine-XXXXXX"))
{
    start();
}

EngineProcess::~EngineProcess()
{
    m_process.disconnect(this);
    if (m_socket) {
        m_socket->disconnect(this);
        send({Protocol::Quit});
        m_socket->flush();
    }
    if (!m_process.waitForFinished(300)) {
        m_process.kill();
        m_process.waitForFinished(1000);
    }
    EngineSettings::keepColors(m_profile.path());
    if (m_tiles) munmap(m_tiles, size_t(Protocol::tileBytes * Protocol::tileSlots));
}

EngineProcess *EngineProcess::take(QObject *parent)
{
    EngineProcess *engine = s_spare ? s_spare.data() : new EngineProcess;
    s_spare = nullptr;
    engine->setParent(parent);
    // Not while this one opens its document.
    QTimer::singleShot(3000, qApp, &EngineProcess::prepare);
    return engine;
}

void EngineProcess::prepare()
{
    if (s_spare || libreOfficePath().isEmpty()) return;
    sweepProfiles();
    s_spare = new EngineProcess(qApp);
    // One that cannot even start is not kept for a document to find.
    connect(s_spare, &EngineProcess::died, s_spare, &QObject::deleteLater);
}

void EngineProcess::renewSpare()
{
    // Several settings changed one after the other start one.
    static QTimer *soon = [] {
        auto *timer = new QTimer(qApp);
        timer->setSingleShot(true);
        timer->setInterval(1500);
        QObject::connect(timer, &QTimer::timeout, [] { delete s_spare; prepare(); });
        return timer;
    }();
    soon->start();
}

void EngineProcess::start()
{
    int ends[2];
    const int tiles = memfd_create("tokamak-office-tiles", MFD_CLOEXEC);
    const auto size = Protocol::tileBytes * Protocol::tileSlots;
    if (tiles < 0 || ftruncate(tiles, size) != 0 || socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, ends) != 0) {
        QTimer::singleShot(0, this, [this] { Q_EMIT died(QString::fromLocal8Bit(strerror(errno))); });
        return;
    }
    void *memory = mmap(nullptr, size_t(size), PROT_READ, MAP_SHARED, tiles, 0);
    if (memory != MAP_FAILED) m_tiles = static_cast<uchar *>(memory);

    m_socket = new QLocalSocket(this);
    m_socket->setSocketDescriptor(ends[0]);
    connect(m_socket, &QLocalSocket::readyRead, this, &EngineProcess::read);

    Profile::prepare(m_profile.path());
    m_process.setProgram(enginePath());
    m_process.setArguments({QString::number(ends[1]), QString::number(tiles), QUrl::fromLocalFile(m_profile.path()).toString(), libreOfficePath()});
    QProcessEnvironment environment = QProcessEnvironment::systemEnvironment();
    // LibreOffice loads a spelling dictionary in a language only where it is allowed to.
    environment.insert(QStringLiteral("LOK_ALLOWLIST_LANGUAGES"), Profile::spellingLanguages().join(QLatin1Char(' ')));
    // It ends without tidying up, and what it writes for a while can be large: beside its profile it goes with it,
    // and is on the disk, where /tmp can be memory.
    const QString temporary = m_profile.filePath(QStringLiteral("tmp"));
    if (QDir().mkpath(temporary)) environment.insert(QStringLiteral("TMPDIR"), temporary);
    m_process.setProcessEnvironment(environment);
    m_process.setProcessChannelMode(QProcess::MergedChannels);
    connect(&m_process, &QProcess::readyRead, this, [this] {
        const QByteArray said = m_process.readAll();
        if (qEnvironmentVariableIsSet("TOKAMAKOFFICE_ENGINE_LOG")) fputs(said.constData(), stderr);
        m_output = (m_output + said).right(8192);
    });
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) Q_EMIT died(m_process.errorString());
    });
    connect(&m_process, &QProcess::finished, this, [this](int, QProcess::ExitStatus) {
        // What it said last is read before its end is told.
        read();
        Q_EMIT died(i18n("LibreOffice's engine stopped."));
    });
    m_process.setChildProcessModifier([socket = ends[1], tiles] {
        // Everything else the window has open stays with the window.
        ::fcntl(socket, F_SETFD, 0);
        ::fcntl(tiles, F_SETFD, 0);
    });
    m_process.start();
    if (QFile pid(m_profile.filePath(QStringLiteral("pid"))); pid.open(QIODevice::WriteOnly)) pid.write(QByteArray::number(m_process.processId()));
    ::close(ends[1]);
    ::close(tiles);
}

const uchar *EngineProcess::tile(int slot) const
{
    return m_tiles ? m_tiles + slot * Protocol::tileBytes : nullptr;
}

void EngineProcess::send(const QCborArray &message)
{
    if (m_socket) m_socket->write(Protocol::frame(message));
}

void EngineProcess::ask(QCborArray message, Answer answer)
{
    const qint64 id = m_nextId++;
    message.insert(1, id);
    m_answers.insert(id, std::move(answer));
    send(message);
}

void EngineProcess::read()
{
    if (!m_socket) return;
    m_incoming += m_socket->readAll();
    QCborArray message;
    QPointer<EngineProcess> alive(this);
    while (Protocol::take(m_incoming, message)) {
        if (message.at(0).toInteger() == Protocol::Reply) {
            if (const Answer answer = m_answers.take(message.at(1).toInteger())) answer(message.at(2));
        } else {
            Q_EMIT event(message);
        }
        // What it said may have closed the document.
        if (!alive) return;
    }
}

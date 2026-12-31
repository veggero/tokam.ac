// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QCborArray>
#include <QHash>
#include <QObject>
#include <QProcess>
#include <QTemporaryDir>
#include <functional>

class QLocalSocket;

// A LibreOffice in a process of its own, holding one document. Requests go out
// through send() and ask(); what it says comes in through the signals.
class EngineProcess : public QObject
{
    Q_OBJECT
public:
    using Answer = std::function<void(const QCborValue &)>;

    explicit EngineProcess(QObject *parent = nullptr);
    ~EngineProcess() override;

    // One already started, when there is; another is started for next time.
    static EngineProcess *take(QObject *parent);
    // Starts the spare one, so that the first document finds it ready.
    static void prepare();
    // Another spare one in its place, for settings it was started without.
    static void renewSpare();
    // LibreOffice's program folder, or empty when there is none.
    static QString libreOfficePath();

    void send(const QCborArray &message);
    // `message` with a number after its first element, by which its answer comes to `answer`.
    void ask(QCborArray message, Answer answer);
    const uchar *tile(int slot) const;
    // Its LibreOffice profile, which names it in the lock file beside a document it has open.
    QString profile() const { return m_profile.path(); }
    // Whether the engine a profile was made for still runs.
    static bool runs(const QString &profile);
    // What it printed last, for a crash report.
    QString output() const { return QString::fromLocal8Bit(m_output); }

Q_SIGNALS:
    void event(const QCborArray &message);
    // It ended without being asked to.
    void died(const QString &why);

private:
    void start();
    void read();

    QProcess m_process;
    QLocalSocket *m_socket = nullptr;
    QTemporaryDir m_profile;
    QByteArray m_incoming;
    QByteArray m_output;
    uchar *m_tiles = nullptr;
    qint64 m_nextId = 1;
    QHash<qint64, Answer> m_answers;
};

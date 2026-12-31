// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "Protocol.h"

#include <QCborMap>
#include <QHash>
#include <QMutex>
#include <QWaitCondition>
#include <atomic>
#include <deque>
#include <memory>
#include <vector>

namespace lok
{
class Document;
class Office;
}

class Script;

// One document in LibreOffice: takes what the window asks off the socket and
// runs it, and sends back what LibreOffice says. A thread only reads, so an
// answer LibreOffice waits for (a password) still gets in while it loads.
class Engine
{
public:
    Engine(int socket, int tiles);
    ~Engine();

    int run(const QByteArray &profile, const QByteArray &install);

private:
    static void officeCallback(int type, const char *payload, void *engine);
    static void documentCallback(int type, const char *payload, void *engine);

    void read();
    void work(int worker);
    // LibreOffice opened a dialog, maybe one it runs to its end inside the request being handled.
    void dialogOpened();
    void handle(const QCborArray &message);
    void open(const QByteArray &url, const QByteArray &options, const QByteArray &rendering);
    void paintTile(const QCborArray &message);
    QByteArray callScript(const QString &name, const QByteArray &arguments, QString *error);
    QCborValue paintPart(const QCborArray &message);
    QCborValue paintWindow(const QCborArray &message);
    QCborValue renderSlide(const QCborArray &message);
    QCborValue renderFont(const QCborArray &message);
    QCborValue thumbnail(const QCborArray &message);
    // Waits for what LibreOffice's own thread still has to do.
    void settle();
    QCborValue copy(const QCborArray &types);
    void setClipboard(const QCborArray &items);
    void sendInfo(bool ifNew = false);
    // Whether there is something to take back, or to do again.
    void sendSteps();
    void send(const QCborArray &message);
    void reply(const QCborValue &id, const QCborValue &value) { send({Protocol::Reply, id, value}); }

    const int m_socket;
    uchar *m_tiles = nullptr;
    std::vector<uchar> m_wide;
    QByteArray m_rendering;
    // The views of a presentation: the one edited, and the one its other slides are painted in.
    int m_edited = 0;
    int m_pictures = -1;
    // Something is being written: only the view it is written in has it already.
    std::atomic<bool> m_writing = false;
    // Never destroyed: LibreOffice's own shutdown is slow, and the process ends with it.
    lok::Office *m_office = nullptr;
    lok::Document *m_document = nullptr;
    QByteArray m_url;
    QByteArray m_install;
    Script *m_script = nullptr;

    QMutex m_queueLock;
    QWaitCondition m_queued;
    std::deque<QCborArray> m_requests;
    std::deque<QCborArray> m_tileRequests;
    std::atomic<bool> m_infoDue = false;
    std::atomic<bool> m_infoMaybe = false;
    QCborMap m_info;
    // The thread that handles the requests, by its number: the first one, or another
    // while a dialog holds it. And whether it is in the middle of one.
    int m_inCharge = 0;
    int m_workers = 0;
    bool m_handling = false;
    // The sheet the window knows of; -1 for what has none.
    std::atomic<int> m_sheet = -1;
    enum Aside { Nothing, Typed, Command };
    // What the last request left to LibreOffice's own thread.
    std::atomic<Aside> m_aside = Nothing;
    // When something was last done to the document, in milliseconds.
    std::atomic<qint64> m_touched = 0;
    // Of a text without pages: see isEcho().
    bool isEcho(const char *payload);
    void painted(const QCborArray &tile, const uchar *pixels);
    QMutex m_echoLock;
    QHash<QList<qint64>, size_t> m_tilePictures;
    int m_paintedSince = 0;
    bool m_fresh = true;
    std::atomic<qint64> m_echoDue = 0;
    qint64 m_echoWait = 0;
    std::atomic<bool> m_loading = false;

    QMutex m_sendLock;
};

// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Engine.h"
#include "FilePicker.h"
#include "OfficeLibrary.h"
#include "Script.h"

#include <QDirIterator>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRect>
#include <QSet>

#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <sys/mman.h>
#include <thread>
#include <unistd.h>
#include <vector>

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKit.hxx>
#include <LibreOfficeKit/LibreOfficeKitEnums.h>
#include <LibreOfficeKit/LibreOfficeKitInit.h>

namespace
{
// A string LibreOffice made for us.
QString take(char *text)
{
    const QString result = QString::fromUtf8(text ? text : "");
    std::free(text);
    return result;
}
int integer(const QCborArray &message, int at) { return int(message.at(at).toInteger()); }
qint64 now() { return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
QByteArray utf8(const QCborArray &message, int at) { return message.at(at).toString().toUtf8(); }
// The files LibreOffice's dialogs and their pages are made from, as it names them. It describes to us only
// some, those Collabora Online has tried, and draws the others itself; naming one here has it described too.
QByteArray dialogFiles(const QString &install)
{
    const QString folder = install + QStringLiteral("/../share/config/soffice.cfg/");
    QByteArrayList names;
    QDirIterator each(folder, {QStringLiteral("*.ui")}, QDir::Files, QDirIterator::Subdirectories);
    while (each.hasNext()) {
        const QString path = each.next();
        const QString name = path.mid(folder.size());
        if (!name.contains(QLatin1String("/ui/")) || name.contains(QLatin1String("notebookbar")) || name.contains(QLatin1String("sidebar"))) continue;
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly)) continue;
        const QByteArray text = file.readAll();
        const bool dialog = text.contains("class=\"GtkDialog\"") || text.contains("class=\"GtkMessageDialog\"") || text.contains("class=\"GtkAssistant\"");
        if (dialog || !(text.contains("class=\"GtkPopover\"") || text.contains("class=\"GtkMenu\""))) names.append(name.toUtf8());
    }
    return names.join(':');
}
const char *orNull(const QByteArray &text) { return text.isEmpty() ? nullptr : text.constData(); }
QCborValue pixels(const std::vector<uchar> &buffer)
{
    return QByteArray(reinterpret_cast<const char *>(buffer.data()), qsizetype(buffer.size()));
}
}

Engine::Engine(int socket, int tiles)
    : m_socket(socket)
{
    void *memory = mmap(nullptr, size_t(Protocol::tileBytes * Protocol::tileSlots), PROT_READ | PROT_WRITE, MAP_SHARED, tiles, 0);
    if (memory != MAP_FAILED) m_tiles = static_cast<uchar *>(memory);
    close(tiles);
}

Engine::~Engine() = default;

int Engine::run(const QByteArray &profile, const QByteArray &install)
{
    if (!m_tiles) return 1;
    std::thread(&Engine::read, this).detach();

    // Drawn into memory, never on a screen.
    qputenv("SAL_USE_VCLPLUGIN", "svp");
    // Nor a video on a slide, which GStreamer would open a window for.
    qunsetenv("WAYLAND_DISPLAY");
    qunsetenv("DISPLAY");
    qputenv("GST_PLUGIN_FEATURE_RANK", "fakevideosink:MAX");
    qputenv("SAL_JSDIALOG_ENABLE", dialogFiles(QString::fromUtf8(install)));
    m_install = install;
    m_office = lok::lok_cpp_init(install.constData(), profile.constData());
    if (!m_office) {
        send({Protocol::LoadFailed, QStringLiteral("LibreOffice could not start from %1.").arg(QString::fromUtf8(install))});
        return 1;
    }
    m_office->setOptionalFeatures(LOK_FEATURE_DOCUMENT_PASSWORD | LOK_FEATURE_DOCUMENT_PASSWORD_TO_MODIFY | LOK_FEATURE_PART_IN_INVALIDATION_CALLBACK
                                  | LOK_FEATURE_RANGE_HEADERS | LOK_FEATURE_VIEWID_IN_VISCURSOR_INVALIDATION_CALLBACK);
    m_office->registerCallback(officeCallback, this);
    send({Protocol::Ready, take(m_office->getVersionInfo())});

    work(0);
    return 0;
}

// Some dialogs LibreOffice runs to their end inside the request that opened them, and their answers are
// requests too: another thread takes over then, until this one is back.
void Engine::work(int worker)
{
    while (true) {
        QCborArray message;
        {
            QMutexLocker lock(&m_queueLock);
            if (worker == m_inCharge) m_handling = false;
            // Back from a dialog: once what the other one is at is done, for requests keep their order.
            while (worker < m_inCharge && m_handling) m_queued.wait(&m_queueLock);
            m_inCharge = std::min(m_inCharge, worker);
            m_queued.wakeAll();
            while (m_inCharge == worker && m_requests.empty() && m_tileRequests.empty() && !m_infoDue && !m_infoMaybe) {
                const qint64 due = m_echoDue;
                if (due && now() >= due) break;
                m_queued.wait(&m_queueLock, due ? QDeadlineTimer(due - now()) : QDeadlineTimer(QDeadlineTimer::Forever));
            }
            if (m_inCharge != worker) return;
            m_handling = true;
            // What was typed or clicked goes before what is drawn: the picture is then of what it did.
            auto &queue = m_requests.empty() ? m_tileRequests : m_requests;
            if (!queue.empty()) {
                message = queue.front();
                queue.pop_front();
            }
        }
        const bool maybe = m_infoMaybe.exchange(false);
        if (const bool due = m_infoDue.exchange(false); due || maybe) sendInfo(!due);
        if (const qint64 due = m_echoDue; due && now() >= due) {
            {
                QMutexLocker lock(&m_echoLock);
                m_echoDue = 0;
                m_fresh = false;
                m_paintedSince = 0;
            }
            send({Protocol::Callback, LOK_CALLBACK_INVALIDATE_TILES, QStringLiteral("EMPTY")});
        }
        if (!message.isEmpty()) handle(message);
    }
}

void Engine::dialogOpened()
{
    QMutexLocker lock(&m_queueLock);
    if (!m_handling) return;
    m_handling = false;
    m_inCharge = ++m_workers;
    std::thread(&Engine::work, this, m_inCharge).detach();
}

void Engine::read()
{
    QByteArray buffer;
    char chunk[65536];
    while (true) {
        const ssize_t got = ::read(m_socket, chunk, sizeof chunk);
        if (got < 0 && errno == EINTR) continue;
        // The window is gone, and the document with it.
        if (got <= 0) _exit(0);
        buffer.append(chunk, got);
        QCborArray message;
        while (Protocol::take(buffer, message)) {
            const int request = integer(message, 0);
            if (request == Protocol::Quit) _exit(0);
            // The load is waiting for it, so it cannot wait for the load.
            if (request == Protocol::Password) {
                const QByteArray password = utf8(message, 1);
                m_office->setDocumentPassword(m_url.constData(), message.at(1).isNull() ? nullptr : password.constData());
                continue;
            }
            // As is a question asked while it loads: how to read a CSV file, whether to repair a broken one.
            if (request == Protocol::DialogEvent && m_loading) {
                m_office->sendDialogEvent(quint64(message.at(1).toInteger()), utf8(message, 2).constData());
                continue;
            }
            QMutexLocker lock(&m_queueLock);
            (request == Protocol::PaintTile ? m_tileRequests : m_requests).push_back(message);
            m_queued.wakeAll();
        }
    }
}

void Engine::send(const QCborArray &message)
{
    const QByteArray bytes = Protocol::frame(message);
    QMutexLocker lock(&m_sendLock);
    for (qsizetype sent = 0; sent < bytes.size();) {
        const ssize_t wrote = ::write(m_socket, bytes.constData() + sent, size_t(bytes.size() - sent));
        if (wrote < 0 && errno != EINTR) return;
        if (wrote > 0) sent += wrote;
    }
}

// A text without pages is said to need painting again by painting it, tile after tile without end. That is told from a
// change by the pictures: once all that was painted since the last time is what it was, it waits, longer and longer, and
// is then said all the same, as a change could have been in it.
bool Engine::isEcho(const char *payload)
{
    QMutexLocker lock(&m_echoLock);
    const bool echo = m_paintedSince > 0 && !m_fresh && now() - m_touched > 1500 && !strncmp(payload, "0, 0, ", 6);
    m_paintedSince = 0;
    if (echo) {
        if (m_echoDue) return true;
        m_echoWait = std::clamp<qint64>(m_echoWait * 2, 500, 8000);
        m_echoDue = now() + m_echoWait;
        QMutexLocker queue(&m_queueLock);
        m_queued.wakeAll();
        return true;
    }
    if (m_fresh) m_echoWait = 0;
    m_echoDue = 0;
    m_fresh = false;
    return false;
}

void Engine::painted(const QCborArray &tile, const uchar *pixels)
{
    const size_t picture = qHashBits(pixels, size_t(Protocol::tileBytes));
    QMutexLocker lock(&m_echoLock);
    ++m_paintedSince;
    if (m_tilePictures.size() > 2000) m_tilePictures.clear();
    size_t &known = m_tilePictures[{tile.at(5).toInteger(), tile.at(6).toInteger(), tile.at(7).toInteger()}];
    if (known == picture) return;
    known = picture;
    m_fresh = true;
    // Something did change: at once.
    if (m_echoDue) m_echoDue = 1;
}

void Engine::officeCallback(int type, const char *payload, void *engine)
{
    auto *self = static_cast<Engine *>(engine);
    if (type == LOK_CALLBACK_DOCUMENT_PASSWORD || type == LOK_CALLBACK_DOCUMENT_PASSWORD_TO_MODIFY)
        self->send({Protocol::PasswordAsked, type == LOK_CALLBACK_DOCUMENT_PASSWORD_TO_MODIFY});
    else
        documentCallback(type, payload, engine);
}

void Engine::documentCallback(int type, const char *payload, void *engine)
{
    auto *self = static_cast<Engine *>(engine);
    // A workbook goes to another sheet (to a name, to what was found) without a word, and then tells of places in it.
    if (self->m_sheet >= 0 && (type == LOK_CALLBACK_CELL_CURSOR || type == LOK_CALLBACK_CELL_SELECTION_AREA || type == LOK_CALLBACK_INVALIDATE_HEADER))
        if (const int sheet = self->m_document->getPart(); self->m_sheet.exchange(sheet) != sheet) documentCallback(LOK_CALLBACK_SET_PART, QByteArray::number(sheet).constData(), engine);
    if (type == LOK_CALLBACK_STATE_CHANGED && (QLatin1StringView(payload) == QLatin1String(".uno:Undo=disabled") || QLatin1StringView(payload) == QLatin1String(".uno:Redo=disabled"))) return self->sendSteps();
    if (type == LOK_CALLBACK_CURSOR_VISIBLE) self->m_writing = !strcmp(payload, "true");
    if (type == LOK_CALLBACK_INVALIDATE_TILES && Script::pageless() && self->isEcho(payload)) return;
    self->send({Protocol::Callback, type, QString::fromUtf8(payload ? payload : "")});
    if (type == LOK_CALLBACK_UNO_COMMAND_RESULT && (strstr(payload, ".uno:Undo") || strstr(payload, ".uno:Redo"))) self->sendSteps();
    // Asked of LibreOffice from here, inside its own call, the sizes are the old ones.
    const bool resized = type == LOK_CALLBACK_INVALIDATE_TILES && !strncmp(payload, "EMPTY", 5);
    if (type == LOK_CALLBACK_DOCUMENT_SIZE_CHANGED || type == LOK_CALLBACK_SET_PART || resized) {
        // Nothing but an order to draw all anew says that slides have another size.
        (resized ? self->m_infoMaybe : self->m_infoDue) = true;
        QMutexLocker lock(&self->m_queueLock);
        self->m_queued.wakeAll();
    }
    // Some come up without a word but their title: the one that picks a colour.
    if ((type == LOK_CALLBACK_JSDIALOG && !strstr(payload, "\"action\":")) || (type == LOK_CALLBACK_WINDOW && (strstr(payload, "\"created\"") || strstr(payload, "\"title_changed\"")))) self->dialogOpened();
}

void Engine::open(const QByteArray &url, const QByteArray &options, const QByteArray &rendering)
{
    m_url = url;
    // Not before: it goes on starting up until here.
    FilePicker::install(m_install, [this](const QCborMap &what) {
        send({Protocol::FileAsked, what});
        dialogOpened();
    });
    m_loading = true;
    m_document = m_office->documentLoad(url.constData(), options.constData());
    m_loading = false;
    if (!m_document) {
        send({Protocol::LoadFailed, take(m_office->getError())});
        return;
    }
    // The window has the comments of a text beside it. Of a slide LibreOffice would leave out whatever has a shape on it.
    const int kind = m_document->getDocumentType();
    if (kind != LOK_DOCTYPE_PRESENTATION && kind != LOK_DOCTYPE_DRAWING) m_office->setOptionalFeatures(LOK_FEATURE_NO_TILED_ANNOTATIONS);
    m_rendering = rendering;
    m_document->initializeForRendering(rendering.constData());
    if (m_document->getDocumentType() == LOK_DOCTYPE_SPREADSHEET) m_sheet = m_document->getPart();
    m_document->registerCallback(documentCallback, this);
    // Without a desktop LibreOffice takes a dialog opened from a dialog for one nobody would answer.
    if (const auto refuse = officeFunction<void (*)(int)>(m_install, "libvcllo.so", "_ZN11Application19SetDialogCancelModeE16DialogCancelMode")) refuse(0);
    send({Protocol::Loaded, m_document->getDocumentType()});
    sendInfo();
}

void Engine::sendInfo(bool ifNew)
{
    if (!m_document) return;
    QCborMap info;
    long width = 0, height = 0;
    m_document->getDocumentSize(&width, &height);
    info[QLatin1String("width")] = qint64(width);
    info[QLatin1String("height")] = qint64(height);
    info[QLatin1String("part")] = m_document->getPart();
    info[QLatin1String("mode")] = m_document->getEditMode();
    QCborArray names, hashes;
    if (m_document->getDocumentType() == LOK_DOCTYPE_TEXT) {
        info[QLatin1String("pages")] = take(m_document->getPartPageRectangles());
        info[QLatin1String("parts")] = 1;
    } else {
        const int parts = m_document->getParts();
        for (int i = 0; i < parts; ++i) {
            names.append(take(m_document->getPartName(i)));
            hashes.append(take(m_document->getPartHash(i)));
        }
        info[QLatin1String("parts")] = parts;
    }
    info[QLatin1String("names")] = names;
    info[QLatin1String("hashes")] = hashes;
    if (ifNew && info == m_info) return;
    m_info = info;
    send({Protocol::Info, info});
}

void Engine::sendSteps()
{
    for (const char *command : {".uno:Undo", ".uno:Redo"}) {
        const bool any = take(m_document->getCommandValues(command)).contains(QLatin1String("\"index\""));
        send({Protocol::Callback, LOK_CALLBACK_STATE_CHANGED, QLatin1String(command) + QLatin1String(any ? "=enabled" : "=disabled")});
    }
}

void Engine::handle(const QCborArray &m)
{
    const int request = integer(m, 0);
    if (request == Protocol::Open) return open(utf8(m, 1), utf8(m, 2), utf8(m, 3));
    if (!m_document) return;
    lok::Document &doc = *m_document;
    // A new view makes itself the current one a little after it was made.
    if (m_pictures >= 0 && doc.getView() != m_edited) doc.setView(m_edited);
    const auto number = [&m](int at) { return integer(m, at); };
    const auto window = [&m] { return unsigned(m.at(1).toInteger()); };

    // LibreOffice puts what is typed and most commands aside for its own thread, and does the rest
    // right away: what comes after them waits until they are done, for requests keep their order.
    if (request != Protocol::PaintTile) {
        const Aside aside = request == Protocol::Key || request == Protocol::Mouse || request == Protocol::TextInput ? Typed : request == Protocol::Uno ? Command : Nothing;
        if (const Aside before = m_aside.exchange(aside); before != Nothing && before != aside) settle();
    }

    // What only asks or paints changes nothing; a script does when it leaves a step to undo.
    static const QSet<int> asking{Protocol::PaintTile, Protocol::CallScript, Protocol::CommandValues, Protocol::SelectedText, Protocol::SelectionKind, Protocol::ClientZoom, Protocol::VisibleArea, Protocol::PaintPart, Protocol::Thumbnail, Protocol::TrimMemory};
    if (!asking.contains(request)) m_touched = now();

    switch (request) {
    case Protocol::Key:
        if (window()) doc.postWindowKeyEvent(window(), number(2), number(3), number(4));
        else doc.postKeyEvent(number(2), number(3), number(4));
        break;
    case Protocol::Mouse:
        if (window()) doc.postWindowMouseEvent(window(), number(2), number(3), number(4), number(5), number(6), number(7));
        else doc.postMouseEvent(number(2), number(3), number(4), number(5), number(6), number(7));
        break;
    case Protocol::TextInput: doc.postWindowExtTextInputEvent(window(), number(2), utf8(m, 3).constData()); break;
    case Protocol::RemoveText: doc.removeTextContext(window(), number(2), number(3)); break;
    case Protocol::Uno: {
        const QByteArray command = utf8(m, 1);
        QByteArray arguments = utf8(m, 2);
        // LibreOffice takes what scripts do for the work of another view, which only "repairing" undoes.
        const bool steps = arguments.isEmpty() && (command == ".uno:Undo" || command == ".uno:Redo");
        // In a presentation it has to be told how many.
        if (steps) arguments = "{\"" + command.mid(5) + R"(":{"type":"unsigned short","value":1},"Repair":{"type":"boolean","value":"true"}})";
        doc.postUnoCommand(command.constData(), orNull(arguments), steps || m.at(3).toBool());
        break;
    }
    case Protocol::SelectText: doc.setTextSelection(number(1), number(2), number(3)); break;
    case Protocol::SelectGraphic: doc.setGraphicSelection(number(1), number(2), number(3)); break;
    case Protocol::ResetSelection: doc.resetSelection(); break;
    case Protocol::CommandValues: reply(m.at(1), take(doc.getCommandValues(utf8(m, 2).constData()))); break;
    case Protocol::SelectedText: reply(m.at(1), take(doc.getTextSelection(utf8(m, 2).constData()))); break;
    case Protocol::SelectionKind: reply(m.at(1), doc.getSelectionType()); break;
    case Protocol::CallScript: {
        QString error;
        const QByteArray answer = callScript(m.at(2).toString(), utf8(m, 3), &error);
        reply(m.at(1), QCborArray{QString::fromUtf8(answer), error});
        const bool step = m_script && m_script->leftStep();
        if (step) sendSteps();
        if (step || m.at(2).toString().startsWith(QLatin1String("writer.set"))) m_touched = now();
        // LibreOffice says nothing of a master that comes or goes.
        if (constexpr int masters = 1; doc.getEditMode() == masters) m_infoMaybe = true;
        break;
    }
    case Protocol::FileChosen: FilePicker::answer(number(1), m.at(2).toVariant().toStringList(), number(3)); break;
    case Protocol::Copy: reply(m.at(1), copy(m.at(2).toArray())); break;
    case Protocol::SetClipboard: setClipboard(m.at(1).toArray()); break;
    case Protocol::Paste: {
        const QByteArray data = m.at(2).toByteArray();
        doc.paste(utf8(m, 1).constData(), data.constData(), size_t(data.size()));
        break;
    }
    case Protocol::DialogEvent: {
        // Of a button that stays down LibreOfficeKit only says that it went down, without pressing it.
        const QJsonObject event = QJsonDocument::fromJson(utf8(m, 2)).object();
        const bool pressed = event.value(QLatin1String("cmd")) == QLatin1String("toggle") && event.value(QLatin1String("type")) == QLatin1String("pushbutton");
        if (!pressed || !Script::press(m_install, event.value(QLatin1String("id")).toString())) doc.sendDialogEvent(quint64(m.at(1).toInteger()), utf8(m, 2).constData());
        break;
    }
    case Protocol::CloseWindow: doc.postWindow(window(), LOK_WINDOW_CLOSE); break;
    case Protocol::ResizeWindow: doc.resizeWindow(window(), number(2), number(3)); break;
    case Protocol::PaintWindow: reply(m.at(1), paintWindow(m)); break;
    case Protocol::PaintTile: paintTile(m); break;
    case Protocol::PaintPart: reply(m.at(1), paintPart(m)); break;
    case Protocol::SetPart:
        if (m_sheet >= 0) m_sheet = number(1);
        doc.setPart(number(1));
        break;
    case Protocol::SelectPart: doc.selectPart(number(1), number(2)); break;
    case Protocol::MoveParts: doc.moveSelectedParts(number(1), m.at(2).toBool()); break;
    case Protocol::SetPartMode:
        doc.setPartMode(number(1));
        sendInfo();
        break;
    case Protocol::ClientZoom: doc.setClientZoom(number(1), number(2), number(3), number(4)); break;
    case Protocol::VisibleArea: doc.setClientVisibleArea(number(1), number(2), number(3), number(4)); break;
    case Protocol::SaveAs: {
        const QByteArray format = utf8(m, 3), options = utf8(m, 4);
        QString trouble;
        // Without the script no property was ever set, and a save does not wait for it.
        if (m_script) callScript(QStringLiteral("properties.trimFonts"), "{}", &trouble);
        const bool saved = doc.saveAs(utf8(m, 2).constData(), orNull(format), orNull(options));
        const QString error = saved ? QString() : take(m_office->getError());
        reply(m.at(1), saved ? QString() : error.isEmpty() ? QStringLiteral("LibreOffice gave no reason.") : error);
        break;
    }
    case Protocol::PresentationInfo: reply(m.at(1), take(doc.getPresentationInfo())); break;
    case Protocol::RenderSlide: reply(m.at(1), renderSlide(m)); break;
    case Protocol::EndSlideshow: doc.postSlideshowCleanup(); break;
    case Protocol::CompleteFunction: doc.completeFunction(utf8(m, 1).constData()); break;
    case Protocol::FormEvent: doc.sendFormFieldEvent(utf8(m, 1).constData()); break;
    case Protocol::ContentControlEvent: doc.sendContentControlEvent(utf8(m, 1).constData()); break;
    case Protocol::ViewOption: doc.setViewOption(utf8(m, 1).constData(), utf8(m, 2).constData()); break;
    case Protocol::RenderFont: reply(m.at(1), renderFont(m)); break;
    case Protocol::Thumbnail: reply(m.at(1), thumbnail(m)); break;
    case Protocol::TrimMemory: m_office->trimMemory(number(1)); break;
    }
}

namespace
{
// LibreOffice draws a dark line along the top and the left of a slide, which has the window's own around it: the pixels beside it go over it.
void withoutLine(uchar *pixels, int width, int height, bool top, bool left)
{
    const size_t row = size_t(width) * 4;
    if (top && height > 1) memcpy(pixels, pixels + row, row);
    if (left && width > 1)
        for (int y = 0; y < height; ++y) memcpy(pixels + y * row, pixels + y * row + 4, 4);
}
}

void Engine::paintTile(const QCborArray &m)
{
    const int slot = integer(m, 1);
    if (slot < 0 || slot >= Protocol::tileSlots) return;
    uchar *pixels = m_tiles + slot * Protocol::tileBytes;
    // LibreOffice draws over what is there, and leaves around a page what was.
    memset(pixels, 0, size_t(Protocol::tileBytes));
    if (m_document->getDocumentType() == LOK_DOCTYPE_SPREADSHEET) {
        // The lines between the cells stop a pixel before the end of what is painted: a sixteenth more is, and left out.
        constexpr int more = Protocol::tileSize / 16, side = Protocol::tileSize + more, row = Protocol::tileSize * 4;
        m_wide.assign(size_t(side) * side * 4, 0);
        m_document->paintPartTile(m_wide.data(), integer(m, 3), integer(m, 4), side, side, integer(m, 5), integer(m, 6), integer(m, 7) / 16 * 17, integer(m, 8) / 16 * 17);
        for (int y = 0; y < Protocol::tileSize; ++y) memcpy(pixels + y * row, m_wide.data() + size_t(y) * side * 4, row);
        send({Protocol::TileDone, slot, m.at(2)});
        return;
    }
    // The masters are parts too while they are edited, and only LibreOffice knows.
    const bool slides = m_document->getDocumentType() == LOK_DOCTYPE_PRESENTATION;
    const int mode = slides ? m_document->getEditMode() : integer(m, 4);
    m_document->paintPartTile(pixels, integer(m, 3), mode, Protocol::tileSize, Protocol::tileSize, integer(m, 5), integer(m, 6), integer(m, 7), integer(m, 8));
    if (slides) withoutLine(pixels, Protocol::tileSize, Protocol::tileSize, integer(m, 6) == 0, integer(m, 5) == 0);
    if (Script::pageless()) painted(m, pixels);
    send({Protocol::TileDone, slot, m.at(2)});
}

QByteArray Engine::callScript(const QString &name, const QByteArray &arguments, QString *error)
{
    QByteArray answer;
    const bool ran = Script::within(m_install, [&] {
        if (!m_script) {
            m_script = new Script(m_install);
            m_script->foldGroup = [this](bool columns, int level, int number, bool folded) { m_document->setOutlineState(columns, level, number, folded); };
        }
        answer = m_script->call(name, arguments, error);
    });
    if (!ran) *error = QStringLiteral("LibreOffice's objects are out of reach");
    return answer;
}

QCborValue Engine::paintPart(const QCborArray &m)
{
    const int width = integer(m, 4), height = integer(m, 5);
    long wide = integer(m, 6), high = integer(m, 7);
    if (m.size() < 8) m_document->getDocumentSize(&wide, &high);
    if (width <= 0 || height <= 0) return {};
    std::vector<uchar> buffer(size_t(width) * size_t(height) * 4);
    // To paint one LibreOffice goes to it and back, which lets go of what is selected and ends the text being written;
    // and in the view of the document the grid and such are painted too.
    const bool slides = m_document->getDocumentType() == LOK_DOCTYPE_PRESENTATION, aside = slides && (!m_writing || integer(m, 2) != m_document->getPart() || integer(m, 3) != m_document->getEditMode());
    constexpr int masters = 1;
    const int mode = aside && m_document->getEditMode() == masters ? masters : integer(m, 3);
    if (aside) {
        if (m_pictures < 0) {
            QString error;
            callScript(QStringLiteral("uno.keepView"), {}, &error);
            m_edited = m_document->getView();
            m_pictures = m_document->createView();
            m_document->initializeForRendering(m_rendering.constData());
        }
        m_document->setView(m_pictures);
        // Asked for one of the masters while it shows the slides, LibreOffice paints the master of a slide.
        if ((m_document->getEditMode() == masters) != (mode == masters)) {
            QString error;
            callScript(QStringLiteral("uno.paintMasters"), mode == masters ? "{\"on\":true}" : "{\"on\":false}", &error);
        }
    }
    m_document->paintPartTile(buffer.data(), integer(m, 2), mode, width, height, 0, 0, int(wide), int(high));
    if (aside) m_document->setView(m_edited);
    if (slides) withoutLine(buffer.data(), width, height, true, true);
    return QCborArray{width, height, pixels(buffer)};
}

// The first page, slide, or as much of the first sheet's top as fits at a readable size.
QCborValue Engine::thumbnail(const QCborArray &m)
{
    int width = integer(m, 2), height = integer(m, 3);
    if (width <= 0 || height <= 0) return {};
    long x = 0, y = 0, wide = 0, high = 0;
    m_document->getDocumentSize(&wide, &high);
    if (m_document->getDocumentType() == LOK_DOCTYPE_SPREADSHEET) {
        wide = 12000;
        high = wide * height / width;
    } else {
        if (m_document->getDocumentType() == LOK_DOCTYPE_TEXT) {
            const QStringList page = take(m_document->getPartPageRectangles()).section(QLatin1Char(';'), 0, 0).split(QLatin1Char(','));
            if (page.size() == 4) {
                x = page[0].toLong();
                y = page[1].toLong();
                wide = page[2].toLong();
                high = page[3].toLong();
            }
        }
        if (wide <= 0 || high <= 0) return {};
        if (wide * height > high * width) height = int(width * high / wide);
        else width = int(height * wide / high);
    }
    std::vector<uchar> buffer(size_t(width) * size_t(height) * 4);
    m_document->paintPartTile(buffer.data(), 0, 0, width, height, int(x), int(y), int(wide), int(high));
    return QCborArray{width, height, pixels(buffer)};
}

QCborValue Engine::paintWindow(const QCborArray &m)
{
    const int width = integer(m, 5), height = integer(m, 6);
    if (width <= 0 || height <= 0) return {};
    std::vector<uchar> buffer(size_t(width) * size_t(height) * 4);
    m_document->paintWindow(unsigned(m.at(2).toInteger()), buffer.data(), integer(m, 3), integer(m, 4), width, height, m.at(7).toDouble(1));
    return QCborArray{width, height, pixels(buffer)};
}

// The part of a picture that has something in it, with an empty pixel around it for its edges to stay smooth when it turns, and where that is.
static QByteArray cropped(const std::vector<uchar> &picture, int width, int height, QRect &seen)
{
    const auto pixels = reinterpret_cast<const quint32 *>(picture.data());
    const auto empty = [](quint32 pixel) { return !(pixel >> 24); };
    int top = 0, bottom = height, left = width, right = 0;
    const auto emptyRow = [&](int y) { return std::all_of(pixels + qsizetype(y) * width, pixels + qsizetype(y + 1) * width, empty); };
    while (top < bottom && emptyRow(top)) ++top;
    while (bottom > top && emptyRow(bottom - 1)) --bottom;
    for (int y = top; y < bottom; ++y) {
        const quint32 *row = pixels + qsizetype(y) * width;
        for (int x = 0; x < left; ++x) if (!empty(row[x])) left = x;
        for (int x = width; x > right; --x) if (!empty(row[x - 1])) { right = x; break; }
    }
    seen = QRect(left, top, qMax(0, right - left), bottom - top);
    if (seen.isEmpty()) return {};
    seen = seen.adjusted(-1, -1, 1, 1) & QRect(0, 0, width, height);
    QByteArray bytes(qsizetype(seen.width()) * seen.height() * 4, Qt::Uninitialized);
    for (int y = 0; y < seen.height(); ++y)
        std::memcpy(bytes.data() + qsizetype(y) * seen.width() * 4, pixels + qsizetype(y + seen.y()) * width + seen.x(), size_t(seen.width()) * 4);
    return bytes;
}

QCborValue Engine::renderSlide(const QCborArray &m)
{
    unsigned width = unsigned(integer(m, 4)), height = unsigned(integer(m, 5));
    if (!m_document->createSlideRenderer(utf8(m, 2).constData(), integer(m, 3), &width, &height, true, true)) return {};
    QCborArray layers;
    bool finished = false;
    while (!finished) {
        std::vector<uchar> buffer(size_t(width) * size_t(height) * 4);
        bool bitmap = false;
        double scale = 1;
        char *json = nullptr;
        finished = m_document->renderNextSlideLayer(buffer.data(), &bitmap, &scale, &json);
        const QString message = take(json);
        if (message.isEmpty()) continue;
        QRect seen;
        const QByteArray bytes = bitmap ? cropped(buffer, int(width), int(height), seen) : QByteArray();
        layers.append(QCborArray{bitmap, message, bytes, seen.x(), seen.y(), seen.width(), seen.height()});
    }
    return QCborArray{qint64(width), qint64(height), layers};
}

QCborValue Engine::renderFont(const QCborArray &m)
{
    int width = integer(m, 4), height = integer(m, 5);
    uchar *buffer = m_document->renderFont(utf8(m, 2).constData(), utf8(m, 3).constData(), &width, &height);
    if (!buffer) return {};
    const QByteArray bytes(reinterpret_cast<const char *>(buffer), qsizetype(width) * height * 4);
    std::free(buffer);
    return QCborArray{width, height, bytes};
}

void Engine::settle()
{
    Script::within(m_install, [] {});
}

QCborValue Engine::copy(const QCborArray &types)
{
    std::vector<QByteArray> names;
    for (const QCborValue &type : types) names.push_back(type.toString().toUtf8());
    std::vector<const char *> wanted;
    for (const QByteArray &name : names) wanted.push_back(name.constData());
    wanted.push_back(nullptr);

    // What is given is LibreOffice's own clipboard, which has to have it first.
    if (m_document->getDocumentType() == LOK_DOCTYPE_TEXT && m_document->getSelectionType() == LOK_SELTYPE_NONE) return QCborArray();
    m_document->postUnoCommand(".uno:Copy");
    settle();

    size_t count = 0, *sizes = nullptr;
    char **kinds = nullptr, **streams = nullptr;
    QCborArray items;
    if (!m_document->getClipboard(names.empty() ? nullptr : wanted.data(), &count, &kinds, &sizes, &streams)) return items;
    for (size_t i = 0; i < count; ++i) {
        if (streams[i] && sizes[i] > 0) items.append(QCborArray{QString::fromUtf8(kinds[i]), QByteArray(streams[i], qsizetype(sizes[i]))});
        std::free(kinds[i]);
        std::free(streams[i]);
    }
    std::free(kinds);
    std::free(sizes);
    std::free(streams);
    return items;
}

void Engine::setClipboard(const QCborArray &items)
{
    std::vector<QByteArray> types, contents;
    for (const QCborValue &item : items) {
        types.push_back(item.toArray().at(0).toString().toUtf8());
        contents.push_back(item.toArray().at(1).toByteArray());
    }
    std::vector<const char *> names, streams;
    std::vector<size_t> sizes;
    for (size_t i = 0; i < types.size(); ++i) {
        names.push_back(types[i].constData());
        streams.push_back(contents[i].constData());
        sizes.push_back(size_t(contents[i].size()));
    }
    m_document->setClipboard(names.size(), names.data(), sizes.data(), streams.data());
}

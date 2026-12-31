// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "OfficeDocument.h"
#include "ClipboardBridge.h"
#include "EngineProcess.h"
#include "FileFormats.h"
#include "OfficeCommand.h"
#include "Protocol.h"

#include <KLocalizedString>
#include <KUser>
#include <QCborMap>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>

namespace
{
QVariantMap object(const QString &json) { return QJsonDocument::fromJson(json.toUtf8()).object().toVariantMap(); }
QString json(const QVariantMap &map) { return QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(map)).toJson(QJsonDocument::Compact)); }

QList<int> numbers(const QString &text)
{
    QList<int> result;
    for (const QString &part : text.split(QLatin1Char(','))) result << part.trimmed().toInt();
    return result;
}

// { Name: value } as LibreOffice wants it: { Name: { type, value } }.
QVariantMap typed(const QVariantMap &arguments)
{
    QVariantMap result;
    for (auto it = arguments.begin(); it != arguments.end(); ++it) {
        const QVariant &value = it.value();
        if (value.typeId() == QMetaType::QVariantMap && value.toMap().contains(QStringLiteral("type"))) {
            result.insert(it.key(), value);
            continue;
        }
        const char *type = "string";
        QVariant given = value.toString();
        switch (value.typeId()) {
        case QMetaType::Bool: type = "boolean"; given = value.toBool() ? QStringLiteral("true") : QStringLiteral("false"); break;
        case QMetaType::Int:
        case QMetaType::LongLong: type = "long"; break;
        // A whole number from QML may come as either.
        case QMetaType::Double: type = value.toDouble() == qRound64(value.toDouble()) ? "long" : "float"; break;
        default: break;
        }
        result.insert(it.key(), QVariantMap{{QStringLiteral("type"), QLatin1String(type)}, {QStringLiteral("value"), given}});
    }
    return result;
}

void tell(const QJSValue &function, const QJSValueList &arguments)
{
    if (!function.isCallable()) return;
    const QJSValue result = function.call(arguments);
    if (result.isError()) qWarning("%s", qPrintable(result.toString()));
}
}

OfficeDocument::OfficeDocument(QObject *parent)
    : QObject(parent)
{
    m_commentsDue.setSingleShot(true);
    m_commentsDue.setInterval(0);
    connect(&m_commentsDue, &QTimer::timeout, this, &OfficeDocument::readComments);
}

OfficeDocument::~OfficeDocument()
{
    // The commands may outlive it, in another part of the window.
    for (OfficeCommand *command : std::as_const(m_watchers)) command->documentGone();
    endEngine();
}

void OfficeDocument::endEngine()
{
    if (!m_engine) return;
    const QString profile = m_engine->profile();
    m_engine->disconnect(this);
    delete m_engine;
    // LibreOffice says who has a file open in one beside it: the engine ends too fast to take it back.
    if (!m_stored.isLocalFile()) return;
    const QFileInfo file(m_stored.toLocalFile());
    QFile lock(file.path() + QStringLiteral("/.~lock.") + file.fileName() + QLatin1Char('#'));
    if (lock.open(QIODevice::ReadOnly) && lock.readAll().contains(QUrl::fromLocalFile(profile).toEncoded())) lock.remove();
}

QString OfficeDocument::fullName(const QString &command)
{
    return command.startsWith(QLatin1Char('.')) || command.contains(QLatin1Char(':')) ? command : QStringLiteral(".uno:") + command;
}

QString OfficeDocument::profile() const { return m_engine ? m_engine->profile() : QString(); }

QString OfficeDocument::name() const
{
    return m_name;
}

void OfficeDocument::setName(const QString &name)
{
    if (m_name == name) return;
    m_name = name;
    Q_EMIT fileChanged();
}

void OfficeDocument::start()
{
    endEngine();
    m_states.clear();
    m_comments.clear();
    m_progress = 0;
    m_engine = EngineProcess::take(this);
    connect(m_engine, &EngineProcess::event, this, &OfficeDocument::onEvent);
    connect(m_engine, &EngineProcess::died, this, [this](const QString &why) {
        setStatus(m_status == Ready ? Crashed : Failed, why);
        if (m_saving) stored(why);
    });
    setStatus(Loading);
}

void OfficeDocument::setStatus(Status status, const QString &error)
{
    m_status = status;
    m_error = error;
    Q_EMIT statusChanged();
}

void OfficeDocument::create(Kind kind)
{
    static const char *const factories[] = {"swriter", "scalc", "simpress", "sdraw"};
    if (kind < Text || kind > Drawing) return;
    m_file.clear();
    m_name = kind == Text ? i18n("New Document") : kind == Spreadsheet ? i18n("New Spreadsheet") : i18n("New Presentation");
    Q_EMIT fileChanged();
    m_modifiedAtOpen = false;
    m_password.clear();
    m_macros = false;
    start();
    m_stored.clear();
    send({Protocol::Open, QStringLiteral("private:factory/") + QLatin1String(factories[kind]), FileFormats::loadOptions(), FileFormats::renderOptions()});
}

void OfficeDocument::open(const QUrl &file)
{
    openAs(file, file, false);
}

void OfficeDocument::openAs(const QUrl &file, const QUrl &as, bool modified, bool macros)
{
    m_file = as;
    if (!as.isEmpty()) m_name = QFileInfo(as.fileName()).completeBaseName();
    m_macros = macros;
    m_password.clear();
    Q_EMIT fileChanged();
    m_modifiedAtOpen = modified;
    start();
    m_stored = file;
    // Asked already, by the window.
    const QString allowed = macros ? QStringLiteral(",EnableMacrosExecution=true,MacroSecurityLevel=0") : QString();
    send({Protocol::Open, file.toString(QUrl::FullyEncoded), FileFormats::loadOptions() + allowed, FileFormats::renderOptions()});
}

void OfficeDocument::givePassword(const QString &password)
{
    if (!m_passwordToModify) m_password = password;
    send({Protocol::Password, password});
}

void OfficeDocument::refusePassword()
{
    send({Protocol::Password, QCborValue(nullptr)});
}

void OfficeDocument::setPassword(const QString &password)
{
    if (password == m_password) return;
    m_password = password;
    m_passwordSet = true;
    markModified();
    Q_EMIT fileChanged();
}

void OfficeDocument::markModified()
{
    m_modifiedAtOpen = true;
    setModified(true);
}

QString OfficeDocument::passwordOption(const QString &format) const
{
    return m_password.isEmpty() || !FileFormats::takesPassword(format) ? QString() : QStringLiteral(",Password=%1PASSWORDEND").arg(m_password);
}

void OfficeDocument::write(const QUrl &file, const QString &format, const QString &options, bool own, std::function<void(const QString &)> done)
{
    static const QStringList office{QStringLiteral("docx"), QStringLiteral("xlsx"), QStringLiteral("pptx")};
    const bool locked = !m_password.isEmpty() && office.contains(format);
    if (locked || (format == QLatin1String("csv") && !options.isEmpty())) {
        callScript(QStringLiteral("files.store"),
                   {{QStringLiteral("file"), file.toString(QUrl::FullyEncoded)}, {QStringLiteral("format"), format}, {QStringLiteral("options"), options},
                    {QStringLiteral("password"), locked ? m_password : QString()}, {QStringLiteral("own"), own}},
                   [done = std::move(done)](const QVariant &error) { done(error.isValid() ? error.toString() : i18n("LibreOffice gave no reason.")); });
        return;
    }
    const QString all = (own ? QStringLiteral("TakeOwnership") : QString()) + options + passwordOption(format);
    ask({Protocol::SaveAs, file.toString(QUrl::FullyEncoded), format, all}, [done = std::move(done)](const QCborValue &answer) { done(answer.toString()); });
}

void OfficeDocument::save(const QJSValue &done)
{
    if (m_file.isEmpty()) return;
    saveAs(m_file, done);
}

void OfficeDocument::saveAs(const QUrl &file, const QJSValue &done)
{
    store(file, file, [done](const QString &error) { tell(done, {error}); });
}

void OfficeDocument::store(const QUrl &where, const QUrl &as, std::function<void(const QString &)> done)
{
    if (m_status != Ready || m_saving) return;
    m_saving = true;
    m_storing = where;
    m_storingAs = as;
    m_storeDone = std::move(done);
    Q_EMIT savingChanged();
    // The same file again: LibreOffice's own Save keeps what a format has besides (a CSV's separators).
    m_storesAgain = where == m_stored && !m_passwordSet;
    if (m_storesAgain) send({Protocol::Uno, QStringLiteral(".uno:Save"), QString(), true});
    else storeNew();
}

void OfficeDocument::storeNew()
{
    m_storesAgain = false;
    // A field still being typed in is part of the document.
    if (m_kind == Spreadsheet) run(QStringLiteral("Cancel"), {});
    const QString format = FileFormats::formatFor(m_storing, m_kind);
    write(m_storing, format, {}, true, [this](const QString &error) { stored(error); });
}

void OfficeDocument::onResult(const QVariantMap &result)
{
    if (!m_storesAgain || result.value(QStringLiteral("commandName")).toString() != QLatin1String(".uno:Save")) return;
    // Once failed, LibreOffice's Save goes on failing whatever is put right since: written anew it does not.
    if (result.value(QStringLiteral("success")).toBool()) stored({});
    else storeNew();
}

void OfficeDocument::stored(const QString &error)
{
    m_saving = false;
    m_storesAgain = false;
    if (error.isEmpty()) {
        m_stored = m_storing;
        m_file = m_storingAs;
        m_name = QFileInfo(m_file.fileName()).completeBaseName();
        m_modifiedAtOpen = false;
        m_passwordSet = false;
        Q_EMIT fileChanged();
        setModified(false);
    }
    Q_EMIT savingChanged();
    if (const auto done = std::exchange(m_storeDone, {})) done(error);
}

void OfficeDocument::exportTo(const QUrl &file, const QString &format, const QString &options, const QJSValue &done)
{
    writeCopy(file, format, options, [done](const QString &error) { tell(done, {error}); });
}

void OfficeDocument::writeCopy(const QUrl &file, const QString &format, const QString &options, std::function<void(const QString &)> done)
{
    write(file, format, options, false, std::move(done));
}

void OfficeDocument::run(const QString &command, const QVariantMap &arguments)
{
    // The desktop's clipboard, not LibreOffice's own.
    const QString name = fullName(command);
    if (name == QLatin1String(".uno:Copy")) return copy();
    if (name == QLatin1String(".uno:Cut")) return cut();
    if (name == QLatin1String(".uno:Paste")) return paste();
    if (name == QLatin1String(".uno:PasteUnformatted")) return paste(true);
    send({Protocol::Uno, name, arguments.isEmpty() ? QString() : json(typed(arguments)), false});
}

QVariant OfficeDocument::state(const QString &command) const
{
    return m_states.value(fullName(command));
}

void OfficeDocument::values(const QString &command, const QJSValue &done)
{
    ask({Protocol::CommandValues, command.startsWith(QLatin1Char('.')) ? command : QStringLiteral(".uno:") + command}, [this, done](const QCborValue &answer) {
        QJSEngine *engine = qjsEngine(this);
        if (engine) tell(done, {engine->toScriptValue(QJsonDocument::fromJson(answer.toString().toUtf8()).toVariant())});
    });
}

QVariantMap OfficeDocument::plain(QVariantMap values)
{
    for (QVariant &value : values) if (value.metaType() == QMetaType::fromType<QJSValue>()) value = value.value<QJSValue>().toVariant();
    return values;
}

void OfficeDocument::callScript(const QString &function, const QVariantMap &arguments, ScriptAnswer done)
{
    ask({Protocol::CallScript, function, json(plain(arguments))}, [function, done](const QCborValue &answer) {
        const QCborArray parts = answer.toArray();
        const QString error = parts.at(1).toString();
        if (!error.isEmpty()) qWarning("%s", qPrintable(error));
        // An array around it: what a function answers may be a bare number.
        if (done) done(error.isEmpty() ? QJsonDocument::fromJson('[' + parts.at(0).toString().toUtf8() + ']').array().at(0).toVariant() : QVariant());
    });
}

void OfficeDocument::call(const QString &function, const QVariantMap &arguments, const QJSValue &done)
{
    callScript(function, arguments, [this, done](const QVariant &answer) {
        QJSEngine *engine = qjsEngine(this);
        if (engine && done.isCallable()) tell(done, {engine->toScriptValue(answer)});
    });
}

void OfficeDocument::dialogEvent(const QString &window, const QVariantMap &event)
{
    send({Protocol::DialogEvent, window.toLongLong(), json(event)});
}

void OfficeDocument::chooseFile(int question, const QList<QUrl> &files, int filter)
{
    QCborArray urls;
    for (const QUrl &file : files) urls.append(QString::fromLatin1(file.toEncoded()));
    send({Protocol::FileChosen, question, urls, filter});
}

void OfficeDocument::closeWindow(const QString &window)
{
    send({Protocol::CloseWindow, window.toLongLong()});
}

void OfficeDocument::press(int key)
{
    for (const int type : {LOK_KEYEVENT_KEYINPUT, LOK_KEYEVENT_KEYUP}) send({Protocol::Key, 0, type, 0, key});
}

void OfficeDocument::type(const QString &text)
{
    for (const uint letter : text.toUcs4())
        for (const int type : {LOK_KEYEVENT_KEYINPUT, LOK_KEYEVENT_KEYUP}) send({Protocol::Key, 0, type, int(letter), 0});
}

void OfficeDocument::movePart(int from, int to)
{
    if (from == to || from < 0 || from >= m_parts) return;
    // The place is counted among the slides as they are, the moved one still there: 0 is before the first.
    moveParts({from}, to > from ? to + 1 : to);
}

void OfficeDocument::pickParts(const QList<int> &parts)
{
    for (int i = 0; i < m_parts; ++i) send({Protocol::SelectPart, i, parts.contains(i) ? 1 : 0});
}

void OfficeDocument::moveParts(const QList<int> &parts, int to, bool copies)
{
    pickParts(parts);
    // LibreOffice puts them after the one named, or first after -1.
    send({Protocol::MoveParts, to - 1, copies});
}

void OfficeDocument::copy()
{
    ClipboardBridge::copy(this);
}

void OfficeDocument::cut()
{
    // Copied through the engine's own clipboard first: what is asked is done in order.
    ClipboardBridge::copy(this);
    run(QStringLiteral("Delete"));
}

void OfficeDocument::paste(bool asText)
{
    ClipboardBridge::paste(this, asText);
}

void OfficeDocument::selectedText(const QJSValue &done)
{
    ClipboardBridge::selectedText(this, [this, done](const QString &text) { tell(done, {QJSValue(text)}); });
}

void OfficeDocument::send(const QCborArray &message)
{
    if (m_engine) m_engine->send(message);
}

void OfficeDocument::ask(const QCborArray &message, Answer answer)
{
    if (m_engine) m_engine->ask(message, std::move(answer));
}

const uchar *OfficeDocument::tile(int slot) const
{
    return m_engine ? m_engine->tile(slot) : nullptr;
}

void OfficeDocument::watch(const QString &command, OfficeCommand *by)
{
    m_watchers.insert(command, by);
}

void OfficeDocument::unwatch(OfficeCommand *by)
{
    m_watchers.removeIf([by](const auto &entry) { return entry.value() == by; });
}

void OfficeDocument::setPart(int part)
{
    const bool ahead = std::exchange(m_ahead, -1) == part;
    if (part < 0 || part >= m_parts || part == m_part) return;
    m_part = part;
    if (!ahead) send({Protocol::SetPart, part});
    Q_EMIT partChanged();
}

void OfficeDocument::sendAhead(int part)
{
    if (part < 0 || part >= m_parts || part == m_part) return;
    m_ahead = part;
    send({Protocol::SetPart, part});
}

void OfficeDocument::setPartMode(int mode)
{
    if (mode == m_partMode) return;
    m_partMode = mode;
    send({Protocol::SetPartMode, mode});
    Q_EMIT partChanged();
}

void OfficeDocument::setModified(bool modified)
{
    // One opened from its autosave has something to save whatever LibreOffice says of it.
    modified = modified || m_modifiedAtOpen;
    if (m_modified == modified) return;
    m_modified = modified;
    Q_EMIT modifiedChanged();
}

void OfficeDocument::onEvent(const QCborArray &message)
{
    switch (message.at(0).toInteger()) {
    case Protocol::Loaded:
        m_kind = Kind(message.at(1).toInteger());
        Q_EMIT kindChanged();
        setStatus(Ready);
        setModified(m_modifiedAtOpen);
        m_passwordToModify = false;
        m_commentsDue.start();
        break;
    case Protocol::LoadFailed: setStatus(Failed, message.at(1).toString()); break;
    case Protocol::Callback: onCallback(int(message.at(1).toInteger()), message.at(2).toString()); break;
    case Protocol::Info: onInfo(message.at(1).toMap()); break;
    case Protocol::TileDone: Q_EMIT tileReady(int(message.at(1).toInteger()), message.at(2).toInteger()); break;
    case Protocol::PasswordAsked:
        m_passwordToModify = message.at(1).toBool();
        Q_EMIT passwordAsked(m_passwordToModify);
        break;
    case Protocol::FileAsked: Q_EMIT fileAsked(message.at(1).toMap().toVariantMap()); break;
    }
}

void OfficeDocument::onInfo(const QCborMap &info)
{
    const auto number = [&info](const char *key) { return int(info.value(QLatin1String(key)).toInteger()); };
    m_parts = number("parts");
    m_size = QSize(number("width"), number("height"));
    const QStringList names = QVariant(info.value(QLatin1String("names")).toArray().toVariantList()).toStringList();
    // The comments say the number of their sheet, and LibreOffice doesn't say that a new or a moved one changed it.
    if (std::exchange(m_partNames, names) != names) m_commentsDue.start();
    // A slide that took another's place may have been painted as it was before.
    const QStringList hashes = QVariant(info.value(QLatin1String("hashes")).toArray().toVariantList()).toStringList();
    const bool reordered = std::exchange(m_partHashes, hashes) != hashes && kind() == Presentation;
    m_pages.clear();
    for (const QString &page : info.value(QLatin1String("pages")).toString().split(QLatin1Char(';'), Qt::SkipEmptyParts)) {
        const QList<int> n = numbers(page);
        if (n.size() == 4) m_pages << QRect(n[0], n[1], n[2], n[3]);
    }
    // The masters come in the place of the slides without a word of LibreOffice's to paint them.
    const bool others = std::exchange(m_shown, number("mode")) != number("mode");
    const int part = m_ahead < 0 ? number("part") : m_part;
    const bool moved = part != m_part;
    m_part = part;
    Q_EMIT infoChanged();
    if (moved) Q_EMIT partChanged();
    if (others || reordered) Q_EMIT callback(LOK_CALLBACK_INVALIDATE_TILES, QStringLiteral("EMPTY"));
    if (!others) return;
    Q_EMIT contentChanged();
}

void OfficeDocument::onState(const QString &payload)
{
    QString command;
    QVariant value;
    if (payload.startsWith(QLatin1Char('{'))) {
        const QVariantMap map = object(payload);
        command = map.value(QStringLiteral("commandName")).toString();
        value = map.contains(QStringLiteral("state")) ? map.value(QStringLiteral("state")) : QVariant(map);
    } else {
        const qsizetype equals = payload.indexOf(QLatin1Char('='));
        command = payload.left(equals);
        const QString said = payload.mid(equals + 1);
        value = said.startsWith(QLatin1Char('{')) ? QVariant(object(said)) : QVariant(said);
    }
    if (command.isEmpty()) return;
    m_states.insert(command, value);
    if (command == QLatin1String(".uno:ModifiedStatus")) setModified(value.toString() == QLatin1String("true"));
    const QList<OfficeCommand *> watchers = m_watchers.values(command);
    for (OfficeCommand *watcher : watchers) watcher->stateArrived();
    Q_EMIT stateChanged(command);
}

void OfficeDocument::onCallback(int type, const QString &payload)
{
    // Everything LibreOffice says, for whoever works on the application.
    static const bool traced = qEnvironmentVariableIsSet("TOKAMAKOFFICE_TRACE");
    if (traced) qInfo("%s: %s", lokCallbackTypeToString(type), qPrintable(payload.simplified().left(4000)));
    switch (type) {
    case LOK_CALLBACK_STATE_CHANGED: onState(payload); Q_EMIT placeChanged(); return;
    case LOK_CALLBACK_INVALIDATE_TILES: Q_EMIT contentChanged(); break;
    case LOK_CALLBACK_INVALIDATE_VISIBLE_CURSOR: Q_EMIT placeChanged(); break;
    case LOK_CALLBACK_STATUS_INDICATOR_SET_VALUE:
        m_progress = payload.toInt() / 100.0;
        Q_EMIT progressChanged();
        return;
    case LOK_CALLBACK_STATUS_INDICATOR_START:
    case LOK_CALLBACK_STATUS_INDICATOR_FINISH: return;
    case LOK_CALLBACK_SET_PART:
        if (const int part = payload.toInt(); part != m_part && m_ahead < 0) {
            m_part = part;
            Q_EMIT partChanged();
        }
        return;
    case LOK_CALLBACK_CONTEXT_CHANGED:
        m_context = payload.section(QLatin1Char(' '), 1);
        Q_EMIT contextChanged();
        return;
    case LOK_CALLBACK_CELL_ADDRESS: m_cell.insert(QStringLiteral("address"), payload); Q_EMIT cellChanged(); return;
    case LOK_CALLBACK_CELL_FORMULA: m_cell.insert(QStringLiteral("formula"), payload); Q_EMIT cellChanged(); return;
    case LOK_CALLBACK_CELL_CURSOR:
        if (const QList<int> n = numbers(payload); n.size() >= 6) {
            m_cell.insert(QStringLiteral("rectangle"), QRect(n[0], n[1], n[2], n[3]));
            m_cell.insert(QStringLiteral("column"), n[4]);
            m_cell.insert(QStringLiteral("row"), n[5]);
            Q_EMIT cellChanged();
            Q_EMIT placeChanged();
        }
        break;
    case LOK_CALLBACK_TEXT_SELECTION:
    case LOK_CALLBACK_GRAPHIC_SELECTION:
    case LOK_CALLBACK_CELL_SELECTION_AREA:
        if (const bool any = !payload.isEmpty() && payload != QLatin1String("EMPTY"); any != m_hasSelection) {
            m_hasSelection = any;
            Q_EMIT selectionChanged();
        }
        Q_EMIT placeChanged();
        break;
    case LOK_CALLBACK_COLOR_PALETTES: m_palettes = object(payload); Q_EMIT palettesChanged(); return;
    case LOK_CALLBACK_COMMENT: onComment(payload); return;
    case LOK_CALLBACK_UNO_COMMAND_RESULT: onResult(object(payload)); break;
    case LOK_CALLBACK_JSDIALOG: Q_EMIT dialogMessage(object(payload)); return;
    case LOK_CALLBACK_WINDOW: Q_EMIT windowMessage(object(payload)); return;
    case LOK_CALLBACK_CONTEXT_MENU: Q_EMIT contextMenuRequested(object(payload)); return;
    case LOK_CALLBACK_HYPERLINK_CLICKED: Q_EMIT linkActivated(payload); return;
    case LOK_CALLBACK_SEARCH_NOT_FOUND: Q_EMIT searchNotFound(payload); return;
    case LOK_CALLBACK_SEARCH_RESULT_SELECTION: Q_EMIT searchResult(-1, object(payload)); break;
    default: break;
    }
    Q_EMIT callback(type, payload);
}

void OfficeDocument::onComment(const QString &)
{
    // One changed may have moved others, and LibreOffice tells them one by one: read again, once, when it is done.
    m_commentsDue.start();
}

void OfficeDocument::readComments()
{
    if (m_status != Ready) return;
    ask({Protocol::CommandValues, QStringLiteral(".uno:ViewAnnotations")}, [this](const QCborValue &answer) {
        const QString told = answer.toString();
        const QVariant all = object(told).value(QStringLiteral("comments"));
        QVariantList comments = all.toList();
        // Of a presentation they are by names: "comment224".
        if (all.typeId() == QMetaType::QVariantMap) {
            comments = all.toMap().values();
            const auto at = [&](const QVariant &one) { return told.indexOf(QStringLiteral("\"comment%1\"").arg(one.toMap().value(QStringLiteral("id")).toString())); };
            std::sort(comments.begin(), comments.end(), [&](const QVariant &one, const QVariant &other) { return at(one) < at(other); });
        }
        if (comments == m_comments) return;
        m_comments = comments;
        Q_EMIT commentsChanged();
    });
}

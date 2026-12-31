// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QCborArray>
#include <QJSValue>
#include <QJsonArray>
#include <QMultiHash>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QRect>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <functional>

class EngineProcess;
class OfficeCommand;

// One open document: its file, what LibreOffice says of it, and every way to
// change it. Nothing here waits for the engine: what is asked is answered later.
class OfficeDocument : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(Kind kind READ kind NOTIFY kindChanged)
    Q_PROPERTY(Status status READ status NOTIFY statusChanged)
    // What went wrong, with status Failed or Crashed.
    Q_PROPERTY(QString error READ error NOTIFY statusChanged)
    Q_PROPERTY(qreal progress READ progress NOTIFY progressChanged)
    // Empty for one never saved.
    Q_PROPERTY(QUrl file READ file NOTIFY fileChanged)
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY fileChanged)
    Q_PROPERTY(bool modified READ modified NOTIFY modifiedChanged)
    Q_PROPERTY(bool saving READ saving NOTIFY savingChanged)
    // Whether its file asks a password to be opened.
    Q_PROPERTY(bool encrypted READ encrypted NOTIFY fileChanged)
    // Whether its macros may run.
    Q_PROPERTY(bool macros READ macros NOTIFY fileChanged)
    // Slides or sheets; a text has one part.
    Q_PROPERTY(int parts READ parts NOTIFY infoChanged)
    Q_PROPERTY(int part READ part WRITE setPart NOTIFY partChanged)
    Q_PROPERTY(QStringList partNames READ partNames NOTIFY infoChanged)
    Q_PROPERTY(QStringList partHashes READ partHashes NOTIFY infoChanged)
    // In twips, as every length and place here.
    Q_PROPERTY(QSize size READ size NOTIFY infoChanged)
    Q_PROPERTY(QList<QRect> pages READ pages NOTIFY infoChanged)
    // 0 for the slides, 1 for their notes.
    Q_PROPERTY(int partMode READ partMode WRITE setPartMode NOTIFY partChanged)
    // What is edited: "Text", "Table", "Graphic", "DrawPage", "Cell"…
    Q_PROPERTY(QString context READ context NOTIFY contextChanged)
    // { address, formula, column, row, width, height } of the cell the cursor is on.
    Q_PROPERTY(QVariantMap cell READ cell NOTIFY cellChanged)
    Q_PROPERTY(bool hasSelection READ hasSelection NOTIFY selectionChanged)
    // [{ id, author, dateTime, text, rectangle, parent, resolved, tab… }]
    Q_PROPERTY(QVariantList comments READ comments NOTIFY commentsChanged)
    // { ThemeColors: [[{ Name, Value: "rrggbb", Data }…]…], DocumentColors: [{ Value }…] }
    Q_PROPERTY(QVariantMap palettes READ palettes NOTIFY palettesChanged)

public:
    enum Kind { None = -1, Text = 0, Spreadsheet = 1, Presentation = 2, Drawing = 3 };
    Q_ENUM(Kind)
    enum Status { Empty, Loading, Ready, Failed, Crashed };
    Q_ENUM(Status)

    explicit OfficeDocument(QObject *parent = nullptr);
    ~OfficeDocument() override;

    Kind kind() const { return m_kind; }
    Status status() const { return m_status; }
    QString error() const { return m_error; }
    qreal progress() const { return m_progress; }
    QUrl file() const { return m_file; }
    QString name() const;
    void setName(const QString &name);
    bool modified() const { return m_modified; }
    bool saving() const { return m_saving; }
    bool encrypted() const { return !m_password.isEmpty(); }
    bool macros() const { return m_macros; }
    int parts() const { return m_parts; }
    int part() const { return m_part; }
    void setPart(int part);
    // LibreOffice goes to that part now, for what is typed from here on; what shows it follows when `part` is set to it.
    Q_INVOKABLE void sendAhead(int part);
    QStringList partNames() const { return m_partNames; }
    QStringList partHashes() const { return m_partHashes; }
    QSize size() const { return m_size; }
    QList<QRect> pages() const { return m_pages; }
    int partMode() const { return m_partMode; }
    void setPartMode(int mode);
    QString context() const { return m_context; }
    QVariantMap cell() const { return m_cell; }
    bool hasSelection() const { return m_hasSelection; }
    QVariantList comments() const { return m_comments; }
    // LibreOffice tells of a change of them only in a text or a spreadsheet.
    Q_INVOKABLE void readComments();
    QVariantMap palettes() const { return m_palettes; }

    // Its engine's LibreOffice profile, or empty without one.
    QString profile() const;

    // A new, empty one.
    Q_INVOKABLE void create(Kind kind);
    // A file; `as` is the file it is shown to be, for an autosave or a template (empty for a document never saved).
    Q_INVOKABLE void open(const QUrl &file);
    Q_INVOKABLE void openAs(const QUrl &file, const QUrl &as, bool modified, bool macros = false);
    Q_INVOKABLE void givePassword(const QString &password);
    Q_INVOKABLE void refusePassword();
    // The password it is saved with from now on; empty for none.
    Q_INVOKABLE void setPassword(const QString &password);

    // `done(error)`, the error empty when it went well.
    Q_INVOKABLE void save(const QJSValue &done = {});
    Q_INVOKABLE void saveAs(const QUrl &file, const QJSValue &done = {});
    // Written at `where` and known as `as`, which differ for a file that is not on this computer.
    void store(const QUrl &where, const QUrl &as, std::function<void(const QString &)> done);
    // Not saved after all, as when the file could not be sent where it belongs.
    void markModified();
    // A copy in `format` ("pdf", "docx"…), the document staying as it is.
    Q_INVOKABLE void exportTo(const QUrl &file, const QString &format, const QString &options, const QJSValue &done = {});
    void writeCopy(const QUrl &file, const QString &format, const QString &options, std::function<void(const QString &)> done);

    // A command by its name with or without ".uno:"; `arguments` as { Name: value } or LibreOffice's own { Name: { type, value } }.
    Q_INVOKABLE void run(const QString &command, const QVariantMap &arguments = {});
    // What a command says of itself: a word, or a map for the ones that say more.
    Q_INVOKABLE QVariant state(const QString &command) const;
    // LibreOffice's list for a command (styles, fonts, comments), to `done` as an object.
    Q_INVOKABLE void values(const QString &command, const QJSValue &done);
    // A function of engine/scripts/ ("writer.paragraph"), which sees LibreOffice's own objects; `done(answer)` with what it returns.
    Q_INVOKABLE void call(const QString &function, const QVariantMap &arguments = {}, const QJSValue &done = {});
    using ScriptAnswer = std::function<void(const QVariant &)>;
    // An array of a page's that is not C++'s yet is made so.
    static QVariantMap plain(QVariantMap values);
    void callScript(const QString &function, const QVariantMap &arguments, ScriptAnswer done);
    Q_INVOKABLE void dialogEvent(const QString &window, const QVariantMap &event);
    // Nothing when none is chosen after all.
    Q_INVOKABLE void chooseFile(int question, const QList<QUrl> &files, int filter = -1);
    Q_INVOKABLE void closeWindow(const QString &window);
    // One of LibreOffice's keys (com.sun.star.awt.Key), down and up.
    Q_INVOKABLE void press(int key);
    // Types it, letter by letter.
    Q_INVOKABLE void type(const QString &text);
    Q_INVOKABLE void movePart(int from, int to);
    // These slides and no others are the ones that commands on slides are for.
    Q_INVOKABLE void pickParts(const QList<int> &parts);
    // Puts them before the one that is `to` now, or copies of them.
    Q_INVOKABLE void moveParts(const QList<int> &parts, int to, bool copies = false);

    Q_INVOKABLE void copy();
    Q_INVOKABLE void cut();
    Q_INVOKABLE void paste(bool asText = false);
    // What is selected as plain text, to `done`: "" with nothing selected.
    Q_INVOKABLE void selectedText(const QJSValue &done);

    // For the parts of the application written in C++.
    using Answer = std::function<void(const QCborValue &)>;
    void send(const QCborArray &message);
    void ask(const QCborArray &message, Answer answer);
    const uchar *tile(int slot) const;
    void watch(const QString &command, OfficeCommand *by);
    void unwatch(OfficeCommand *by);
    static QString fullName(const QString &command);

Q_SIGNALS:
    void kindChanged();
    void statusChanged();
    void progressChanged();
    void fileChanged();
    void modifiedChanged();
    void savingChanged();
    void infoChanged();
    void partChanged();
    void contextChanged();
    void cellChanged();
    void selectionChanged();
    void commentsChanged();
    void palettesChanged();
    void stateChanged(const QString &command);
    // The cursor or the selection moved, or what is under it changed its looks.
    void placeChanged();
    // Something in the document changed, or was drawn anew.
    void contentChanged();
    void passwordAsked(bool onlyToModify);
    // LibreOffice wants a file or a folder (Protocol::FileAsked says how), and chooseFile answers.
    void fileAsked(const QVariantMap &what);
    // A dialog, a side panel or a popup of LibreOffice's, or a change to one, as its JSON.
    void dialogMessage(const QVariantMap &message);
    // A window LibreOffice draws by itself: created, title_changed, invalidate, close…
    void windowMessage(const QVariantMap &message);
    void contextMenuRequested(const QVariantMap &menu);
    void linkActivated(const QString &url);
    void searchResult(int count, const QVariantMap &result);
    void searchNotFound(const QString &text);
    // Every other thing LibreOffice says, by its LibreOfficeKitCallbackType.
    void callback(int type, const QString &payload);
    // Tiles.
    void tileReady(int slot, qint64 stamp);

private:
    void start();
    void setStatus(Status status, const QString &error = {});
    void onEvent(const QCborArray &message);
    void onCallback(int type, const QString &payload);
    void onState(const QString &payload);
    void onInfo(const QCborMap &info);
    void onComment(const QString &payload);
    void onResult(const QVariantMap &result);
    void stored(const QString &error);
    void storeNew();
    void endEngine();
    QString passwordOption(const QString &format) const;
    void write(const QUrl &file, const QString &format, const QString &options, bool own, std::function<void(const QString &)> done);
    void setModified(bool modified);

    QPointer<EngineProcess> m_engine;
    Kind m_kind = None;
    Status m_status = Empty;
    QString m_error;
    qreal m_progress = 0;
    QUrl m_file;
    // What LibreOffice has open, and what the save under way writes and calls it.
    QUrl m_stored;
    QUrl m_storing;
    QUrl m_storingAs;
    std::function<void(const QString &)> m_storeDone;
    QString m_password;
    bool m_macros = false;
    // The one asked last was only for changing it; one was set since the last save; the save under way is LibreOffice's own.
    bool m_passwordToModify = false;
    bool m_passwordSet = false;
    bool m_storesAgain = false;
    QString m_name;
    bool m_modified = false;
    bool m_modifiedAtOpen = false;
    bool m_saving = false;
    int m_parts = 0;
    int m_part = 0;
    int m_ahead = -1;
    int m_partMode = 0;
    // The slides, their masters or the notes, as LibreOffice numbers them.
    int m_shown = 0;
    QStringList m_partNames;
    QStringList m_partHashes;
    QSize m_size;
    QList<QRect> m_pages;
    QString m_context;
    QVariantMap m_cell;
    bool m_hasSelection = false;
    QVariantList m_comments;
    QVariantMap m_palettes;
    QHash<QString, QVariant> m_states;
    QMultiHash<QString, OfficeCommand *> m_watchers;
    QTimer m_commentsDue;
};

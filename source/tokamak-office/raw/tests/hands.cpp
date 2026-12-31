// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// The window of a document used by lines of text, for whoever writes the application, one answer ended by "." for each:
//   hands writer|calc|impress|FILE            hands gallery FOLDER PICTURES [GLOB]
//   .uno:Name {JSON}   runs a command         @file.function {JSON}   a function of engine/scripts/     =.uno:Name   its state
//   dialogs            what is open           windows                 the titles of all windows, the desktop's own too
//   tree                    the controls of the last one, and where they are
//   click ID [X Y]     dclick, right: the same     drag ID X Y X Y    hover ID X Y      wheel ID N
//   'words             types them             ^Ctrl+Tab               presses keys
//   focus              where the keys go                             page N          shows a page of the last dialog, from 0
//   shot NAME          a picture of every window, as NAME-0.png…      wait MS            open FILE       save FILE
//   send ID CMD [DATA] says something to LibreOffice about a control     tell WINDOW ID CMD TYPE [DATA]   the same, of a window it did not describe
// The gallery draws every dialog kept in the files of a folder, as { js: [messages] }.
#include "Bench.h"
#include "DialogModel.h"
#include "LiveViews.h"

#include <KIconLoader>
#include <KIconTheme>
#include <KLocalizedQmlContext>
#include <KStyleManager>
#include <QApplication>
#include <QDir>
#include <QImage>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQmlEngineExtensionPlugin>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <iostream>

Q_IMPORT_QML_PLUGIN(OfficePlugin)

using namespace Qt::StringLiterals;

namespace
{
QString shortly(const QJsonValue &value) { return QString::fromUtf8(QJsonDocument(QJsonArray{value}).toJson(QJsonDocument::Compact)).chopped(1).mid(1); }
void say(const QString &text) { std::cout << text.toStdString() << std::endl; }

QList<QQuickWindow *> windows()
{
    QList<QQuickWindow *> all;
    for (QWindow *window : QGuiApplication::allWindows())
        if (auto *quick = qobject_cast<QQuickWindow *>(window); quick && quick->isVisible()) all << quick;
    return all;
}

void gallery(QQmlEngine &engine, const QString &from, const QString &to, const QString &only)
{
    QDir().mkpath(to);
    for (const QFileInfo &file : QDir(from).entryInfoList({only}, QDir::Files)) {
        QFile in(file.filePath());
        if (!in.open(QIODevice::ReadOnly)) continue;
        const QVariantList messages = QJsonDocument::fromJson(in.readAll()).object().value("js"_L1).toArray().toVariantList();
        QQmlComponent component(&engine);
        component.setData("import QtQuick\nimport org.kde.kirigami as Kirigami\nimport Office as Office\nKirigami.AbstractApplicationWindow { width: 1300; height: 850; visible: true; property alias host: host; Office.DialogHost { id: host; anchors.fill: parent } }", {});
        std::unique_ptr<QObject> root(component.create());
        if (!root) return say(component.errorString());
        auto *model = root->property("host").value<QObject *>()->property("windows").value<DialogModel *>();
        for (const QVariant &message : messages)
            if (message.toMap().value("action"_L1) != "close"_L1) model->readDialog(message.toMap());
        QTest::qWait(150);
        int number = 0;
        for (int i = 0; i < model->count(); ++i) {
            DialogWindow *dialog = model->at(i);
            auto *window = qobject_cast<QQuickWindow *>(dialog->property("shownBy").value<QObject *>());
            if (!window) window = qobject_cast<QQuickWindow *>(root.get());
            const int pages = dialog->pages() ? int(dialog->pages()->children().size()) : 1;
            for (int page = 0; page < pages; ++page) {
                if (pages > 1) {
                    dialog->pages()->showPage(page);
                    QTest::qWait(120);
                }
                QTest::qWait(30);
                window->grabWindow().save(u"%1/%2-%3.png"_s.arg(to, file.completeBaseName()).arg(number++, 2, 10, '0'_L1));
            }
        }
        say(u"%1: %2"_s.arg(file.completeBaseName()).arg(model->count()));
    }
}

class Hands
{
public:
    Hands(OfficeDocument *document, DialogModel *dialogs, QObject *editor)
        : m_document(document)
        , m_dialogs(dialogs)
        , m_editor(editor)
    {
        QObject::connect(dialogs, &QAbstractItemModel::rowsInserted, document, [this] { if (m_since.isValid()) m_opened = m_since.elapsed(); });
    }

    void tell(const QString &line)
    {
        const QString word = line.section(u' ', 0, 0), rest = line.section(u' ', 1);
        const QStringList places = rest.split(u' ', Qt::SkipEmptyParts);
        const auto number = [&](int i) { return places.value(i).toDouble(); };
        if (line.startsWith(u'.')) {
            m_since.start();
            m_opened = -1;
            // The window has some of its own.
            if (rest.isEmpty()) QMetaObject::invokeMethod(m_editor, "run", Q_ARG(QVariant, word), Q_ARG(QVariant, {}));
            else m_document->run(word, QJsonDocument::fromJson(rest.toUtf8()).object().toVariantMap());
        } else if (line.startsWith(u'@')) {
            say(shortly(Bench::script(*m_document, word.mid(1).toUtf8().constData(), QJsonDocument::fromJson(rest.toUtf8()).object())));
        } else if (line.startsWith(u'=')) {
            say(shortly(QJsonValue::fromVariant(m_document->state(line.mid(1)))));
        } else if (line.startsWith(u'\'')) {
            for (const QChar c : line.mid(1)) QTest::keyClick(focus(), c.toLatin1());
        } else if (line.startsWith(u'^')) {
            const QKeyCombination key = QKeySequence(line.mid(1))[0];
            QTest::keyClick(focus(), key.key(), key.keyboardModifiers());
        } else if (word == "wait"_L1) {
            QTest::qWait(rest.toInt());
        } else if (word == "open"_L1) {
            m_document->open(QUrl::fromLocalFile(rest));
            Bench::until([&] { return m_document->status() == OfficeDocument::Ready; });
        } else if (word == "save"_L1) {
            m_document->saveAs(QUrl::fromLocalFile(rest));
            Bench::until([&] { return !m_document->saving(); });
        } else if (word == "status"_L1) {
            say(QString::number(m_document->status()));
        } else if (word == "dialogs"_L1) {
            for (int i = 0; i < m_dialogs->count(); ++i) {
                const DialogWindow *dialog = m_dialogs->at(i);
                say(u"%1 kind %2 \"%3\" \"%4\" after %5 ms"_s.arg(dialog->id()).arg(dialog->kind()).arg(dialog->name(), dialog->title()).arg(m_opened));
            }
        } else if (word == "windows"_L1) {
            for (const QWindow *window : QGuiApplication::topLevelWindows())
                if (window->isVisible()) say(window->title());
        } else if (word == "tree"_L1) {
            if (m_dialogs->count() > 0) tree(m_dialogs->at(m_dialogs->count() - 1)->content(), 0);
        } else if (word == "page"_L1) {
            if (m_dialogs->count() > 0 && m_dialogs->at(m_dialogs->count() - 1)->pages()) m_dialogs->at(m_dialogs->count() - 1)->pages()->showPage(rest.toInt());
        } else if (word == "send"_L1) {
            if (DialogControl *control = m_dialogs->findControl(places.value(0))) control->send(places.value(1), places.value(2));
        } else if (word == "tell"_L1) {
            m_document->dialogEvent(places.value(0), {{u"id"_s, places.value(1)}, {u"cmd"_s, places.value(2)}, {u"type"_s, places.value(3)}, {u"data"_s, places.value(4)}});
        } else if (word == "focus"_L1) {
            const auto *window = qobject_cast<QQuickWindow *>(QGuiApplication::focusWindow());
            QString path;
            for (const QQuickItem *item = window ? window->activeFocusItem() : nullptr; item; item = item->parentItem()) path += QString::fromLatin1(item->metaObject()->className()).section(u'_', 0, 0) + u' ';
            say((window ? window->title() : u"no window"_s) + u": "_s + path);
        } else if (word == "shot"_L1) {
            int i = 0;
            for (QQuickWindow *window : windows()) window->grabWindow().save(u"%1-%2.png"_s.arg(rest).arg(i++));
        } else if (QQuickItem *item = find(places.value(0))) {
            QQuickWindow *window = item->window();
            const QPointF at = item->mapToScene(places.size() > 2 ? QPointF(number(1), number(2)) : QPointF(item->width() / 2, item->height() / 2));
            if (word == "click"_L1) QTest::mouseClick(window, Qt::LeftButton, {}, at.toPoint());
            else if (word == "right"_L1) QTest::mouseClick(window, Qt::RightButton, {}, at.toPoint());
            else if (word == "dclick"_L1) QTest::mouseDClick(window, Qt::LeftButton, {}, at.toPoint());
            else if (word == "hover"_L1) QTest::mouseMove(window, at.toPoint());
            else if (word == "wheel"_L1) QTest::wheelEvent(window, item->mapToScene(QPointF(item->width() / 2, item->height() / 2)), QPoint(0, 120 * int(number(1))));
            else if (word == "drag"_L1) {
                const QPointF to = item->mapToScene(QPointF(number(3), number(4)));
                QTest::mousePress(window, Qt::LeftButton, {}, at.toPoint());
                for (int i = 1; i <= 10; ++i) QTest::mouseMove(window, (at + (to - at) * i / 10).toPoint(), 10);
                QTest::mouseRelease(window, Qt::LeftButton, {}, to.toPoint());
            }
        } else {
            say(u"? %1"_s.arg(line));
        }
        QTest::qWait(20);
    }

private:
    // Where keys go: another application may have the focus, and then the last dialog has them.
    QWindow *focus() const
    {
        if (QGuiApplication::focusWindow()) return QGuiApplication::focusWindow();
        for (int i = m_dialogs->count() - 1; i >= 0; --i)
            if (auto *window = qobject_cast<QQuickWindow *>(m_dialogs->at(i)->property("shownBy").value<QObject *>())) return window;
        return windows().first();
    }

    QQuickItem *find(const QString &name) const
    {
        for (int i = m_dialogs->count() - 1; i >= 0; --i) {
            const QList<DialogControl *> buttons = m_dialogs->at(i)->buttons();
            for (DialogControl *button : buttons)
                if (button->name() == name) return button->property("item").value<QQuickItem *>();
            if (DialogControl *control = m_dialogs->at(i)->find(name))
                if (auto *item = control->property("item").value<QQuickItem *>()) return item;
        }
        return nullptr;
    }

    void tree(DialogControl *control, int depth)
    {
        if (!control || !control->visible()) return;
        const auto *item = control->property("item").value<QQuickItem *>();
        const QRectF at = item ? QRectF(item->mapToScene({}), item->size()) : QRectF();
        say(QString(depth * 2, u' ') + u"%1 %2 \"%3\"%4%5 at %6 %7 %8x%9"_s.arg(control->type(), control->name(), control->text().left(80), control->enabled() ? QString() : u" off"_s, control->checked() ? u" on"_s : QString()).arg(at.x()).arg(at.y()).arg(at.width()).arg(at.height()));
        for (DialogControl *child : control->children()) tree(child, depth + 1);
    }

    OfficeDocument *const m_document;
    DialogModel *const m_dialogs;
    QObject *const m_editor;
    QElapsedTimer m_since;
    qint64 m_opened = -1;
};
}

int main(int argc, char *argv[])
{
    KIconTheme::initTheme();
    QApplication app(argc, argv);
    KStyleManager::initStyle();
    KIconLoader::global()->addAppDir(u"tokamakoffice"_s, u":/icons/"_s);
    app.setOrganizationName(u"nicco.love"_s);
    app.setApplicationName(u"tokamakoffice-hands"_s);
    if (!QQuickStyle::name().startsWith(u"org.kde."_s)) QQuickStyle::setStyle(u"org.kde.desktop"_s);
    if (const QString scheme = qEnvironmentVariable("SCHEME"); !scheme.isEmpty()) app.setProperty("KDE_COLOR_SCHEME_PATH", scheme);
    QQmlEngine engine;
    KLocalization::setupLocalizedContext(&engine);
    LiveViews::use(engine);
    const QStringList given = app.arguments().mid(1);
    if (given.value(0) == "gallery"_L1) {
        gallery(engine, given.value(1), given.value(2), given.value(3, u"*.json"_s));
        return 0;
    }
    static const QHash<QString, OfficeDocument::Kind> kinds{{u"writer"_s, OfficeDocument::Text}, {u"calc"_s, OfficeDocument::Spreadsheet}, {u"impress"_s, OfficeDocument::Presentation}};
    OfficeDocument document;
    if (kinds.contains(given.value(0))) document.create(kinds.value(given.first()));
    else document.open(QUrl::fromLocalFile(given.value(0)));

    QQmlComponent component(&engine);
    component.setData("import QtQuick\nimport org.kde.kirigami as Kirigami\nimport Office as Office\nKirigami.ApplicationWindow { id: w; required property Office.OfficeDocument doc; readonly property alias editor: editor; width: 1300; height: 880; visible: true\nOffice.DocumentEditor { id: editor; anchors.fill: parent; document: w.doc; focus: true } }", {});
    std::unique_ptr<QObject> root(component.createWithInitialProperties({{u"doc"_s, QVariant::fromValue(&document)}}));
    if (!root) {
        say(component.errorString());
        return 1;
    }
    auto *dialogs = root->findChild<DialogModel *>();
    if (!dialogs) return 2;
    if (!Bench::until([&] { return document.status() == OfficeDocument::Ready; })) return 3;
    QTest::qWait(500);
    Hands hands(&document, dialogs, root->property("editor").value<QObject *>());
    say(u"."_s);
    // Read apart, for the window to go on while there is nothing to do.
    std::unique_ptr<QThread> reader(QThread::create([&] {
        for (std::string line; std::getline(std::cin, line);)
            QMetaObject::invokeMethod(&app, [&hands, line = QString::fromStdString(line)] { hands.tell(line); say(u"."_s); }, Qt::BlockingQueuedConnection);
        QMetaObject::invokeMethod(&app, &QCoreApplication::quit);
    }));
    reader->start();
    const int code = app.exec();
    reader->wait();
    return code;
}

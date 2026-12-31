// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
#include "engine/CommandCatalog.h"
#include "view/DocumentView.h"

#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QSvgRenderer>

using namespace Qt::StringLiterals;

// The shapes there are, drawing them, and what the panel changes of them.
class TestShapes : public QObject
{
    Q_OBJECT

private:
    std::unique_ptr<QQmlEngine> m_engine;
    std::unique_ptr<QObject> m_index;

    static QVariant script(OfficeDocument &document, const QString &name, const QVariantMap &arguments = {})
    {
        const QCborArray answer = Bench::ask(document, {Protocol::CallScript, name, QString::fromUtf8(QJsonDocument::fromVariant(arguments).toJson())}).toArray();
        if (!answer.at(1).toString().isEmpty()) qWarning() << name << answer.at(1).toString();
        return QJsonDocument::fromJson(answer.at(0).toString().toUtf8()).toVariant();
    }
    QVariantMap shape(const QString &command) const
    {
        QVariant found;
        QMetaObject::invokeMethod(m_index.get(), "find", Q_RETURN_ARG(QVariant, found), Q_ARG(QVariant, command));
        return found.value<QJSValue>().toVariant().toMap();
    }

    // A document in a window with what draws on it.
    struct Desk {
        std::unique_ptr<OfficeDocument> document;
        std::unique_ptr<QQuickWindow> window;
        DocumentView *view = nullptr;
        QQuickItem *drawer = nullptr;
    };
    Desk desk(OfficeDocument::Kind kind)
    {
        Desk desk;
        desk.document = Bench::document(kind);
        if (!desk.document) return desk;
        QQmlComponent component(m_engine.get());
        component.setData("import QtQuick\nimport Office as Office\nWindow { width: 900; height: 700; visible: true\n required property Office.OfficeDocument office\n"
                          "Office.DocumentView { id: area; objectName: \"view\"; anchors.fill: parent; document: office; zoom: 0.5\n"
                          "Office.ShapeDrawer { objectName: \"drawer\"; view: area; document: office } } }", QUrl());
        desk.window.reset(qobject_cast<QQuickWindow *>(component.createWithInitialProperties({{u"office"_s, QVariant::fromValue(desk.document.get())}})));
        if (!desk.window) {
            qWarning() << component.errors();
            return desk;
        }
        desk.view = desk.window->findChild<DocumentView *>(u"view"_s);
        desk.drawer = desk.window->findChild<QQuickItem *>(u"drawer"_s);
        Bench::until([&] { return desk.document->size().width() > 0; });
        QTest::qWait(200);
        return desk;
    }
    static QPoint inWindow(const Desk &desk, const QPoint &place) { return desk.view->mapToScene(desk.view->toView(QRect(place, QSize(1, 1))).topLeft()).toPoint(); }
    static void drag(const Desk &desk, const QPoint &from, const QPoint &to, Qt::KeyboardModifiers keys = {})
    {
        const QPoint a = inWindow(desk, from), b = inWindow(desk, to);
        QTest::mousePress(desk.window.get(), Qt::LeftButton, keys, a);
        QTest::mouseEvent(QTest::MouseMove, desk.window.get(), Qt::LeftButton, keys, (a + b) / 2);
        QTest::mouseEvent(QTest::MouseMove, desk.window.get(), Qt::LeftButton, keys, b);
        QTest::mouseRelease(desk.window.get(), Qt::LeftButton, keys, b);
    }
    static QList<QRectF> places(const Desk &desk)
    {
        QList<QRectF> found;
        for (const QVariant &place : script(*desk.document, u"objects.places"_s, {{u"all"_s, true}}).toList()) {
            const QVariantMap at = place.toMap();
            found.append(QRectF(at.value(u"x"_s).toReal(), at.value(u"y"_s).toReal(), at.value(u"width"_s).toReal(), at.value(u"height"_s).toReal()));
        }
        return found;
    }

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        m_engine = std::make_unique<QQmlEngine>();
        QQmlComponent component(m_engine.get());
        component.setData("import QtQml\nimport Office as Office\nQtObject { readonly property var categories: Office.ShapeIndex.categories; function find(command) { return Office.ShapeIndex.find(command) } }", QUrl());
        m_index.reset(component.create());
        QVERIFY2(m_index, qPrintable(component.errorString()));
    }

    void everyShapeHasItsIconAndItsName()
    {
        const CommandCatalog *names = m_engine->singletonInstance<CommandCatalog *>("Office", "CommandCatalog");
        QVERIFY(Bench::until([&] { return names->ready(); }));
        static const QStringList kinds{u"line"_s, u"measure"_s, u"curve"_s, u"polygon"_s, u"freehand"_s, u"arc"_s, u"connector"_s, u"shape"_s, u"solid"_s};
        QSet<QString> commands;
        for (const QVariant &category : m_index->property("categories").value<QJSValue>().toVariant().toList()) {
            for (const QVariant &entry : category.toMap().value(u"shapes"_s).toList()) {
                const QVariantMap shape = entry.toMap();
                const QString command = shape.value(u"command"_s).toString();
                QVERIFY2(!commands.contains(command), qPrintable(command));
                commands.insert(command);
                QVERIFY2(kinds.contains(shape.value(u"kind"_s).toString()), qPrintable(command));
                QVERIFY2(!names->label(command, OfficeDocument::Presentation).isEmpty(), qPrintable(command));
                QSvgRenderer icon(u":/qt/qml/Office/resources/shapes/"_s + shape.value(u"icon"_s).toString() + u".svg"_s);
                QVERIFY2(icon.isValid(), qPrintable(command));
            }
        }
        QVERIFY(commands.size() > 150);
    }

    void drawing_data()
    {
        QTest::addColumn<int>("kind");
        QTest::newRow("text") << int(OfficeDocument::Text);
        QTest::newRow("sheet") << int(OfficeDocument::Spreadsheet);
        QTest::newRow("slide") << int(OfficeDocument::Presentation);
    }
    void drawing()
    {
        QFETCH(int, kind);
        const Desk on = desk(OfficeDocument::Kind(kind));
        QVERIFY(on.drawer);
        qsizetype before = places(on).size();
        const auto make = [&](const QString &command, const std::function<void()> &how) {
            QMetaObject::invokeMethod(on.drawer, "start", Q_ARG(QVariant, shape(command)), Q_ARG(QVariant, QVariant()));
            how();
            return Bench::until([&] { return places(on).size() == before + 1; }, 5000);
        };
        const auto near = [&](const QRectF &wanted) {
            const qreal off = 40 + 2 / on.view->scale();
            const auto found = places(on);
            return std::any_of(found.begin(), found.end(), [&](const QRectF &is) {
                return qAbs(is.x() - wanted.x()) < off && qAbs(is.y() - wanted.y()) < off && qAbs(is.right() - wanted.right()) < off && qAbs(is.bottom() - wanted.bottom()) < off;
            });
        };
        // By dragging, each one step of Undo.
        QVERIFY(make(u"BasicShapes.rectangle"_s, [&] { drag(on, {2000, 3000}, {6000, 5000}); }));
        QVERIFY(near(QRectF(2000, 3000, 4000, 2000)));
        QVERIFY(!on.drawer->isVisible());
        ++before;
        QVERIFY(make(u"LineArrowEnd"_s, [&] { drag(on, {2000, 8000}, {6000, 6000}); }));
        QVERIFY(near(QRectF(2000, 6000, 4000, 2000)));
        // Another of the same.
        ++before;
        QVERIFY(make(u"LineArrowEnd"_s, [&] { drag(on, {2500, 8000}, {6500, 6000}); }));
        QVERIFY(near(QRectF(2500, 6000, 4000, 2000)));
        // Shift keeps its proportions.
        ++before;
        QVERIFY(make(u"BasicShapes.circle"_s, [&] { drag(on, {7000, 6000}, {9000, 7000}); }));
        QVERIFY(near(QRectF(7000, 6000, 2000, 2000)));
        // By points.
        ++before;
        QVERIFY(make(u"Polygon_Unfilled"_s, [&] {
            for (const QPoint &point : {QPoint(3000, 3500), QPoint(5000, 6500), QPoint(8000, 4500)}) QTest::mouseClick(on.window.get(), Qt::LeftButton, {}, inWindow(on, point));
            QTest::keyClick(on.window.get(), Qt::Key_Return);
        }));
        QVERIFY(near(QRectF(3000, 3500, 5000, 3000)));
        ++before;
        QVERIFY(make(u"Bezier_Unfilled"_s, [&] {
            for (const QPoint &point : {QPoint(3000, 3500), QPoint(5000, 6500), QPoint(8000, 4500)}) QTest::mouseClick(on.window.get(), Qt::LeftButton, {}, inWindow(on, point));
            QTest::keyClick(on.window.get(), Qt::Key_Return);
        }));
        ++before;
        QVERIFY(make(u"Freeline"_s, [&] { drag(on, {4000, 8000}, {7000, 5000}); }));
        QVERIFY(near(QRectF(4000, 5000, 3000, 3000)));
        ++before;
        QVERIFY(make(u"Arc"_s, [&] { drag(on, {1500, 1500}, {4500, 3500}); }));
        ++before;
        QVERIFY(make(u"Freeline"_s, [&] { drag(on, {4500, 8000}, {7500, 5000}); }));
        // In the middle, of its usual size.
        ++before;
        QVERIFY(make(u"SymbolShapes.heart"_s, [&] { QMetaObject::invokeMethod(on.drawer, "putInMiddle", Q_ARG(QVariant, shape(u"SymbolShapes.heart"_s))); }));
        for (int left = 10; left--; --before) {
            on.document->run(u"Undo"_s);
            QVERIFY(Bench::until([&] { return places(on).size() == before; }, 5000));
        }
    }
};

QTEST_MAIN(TestShapes)
#include "test_shapes.moc"

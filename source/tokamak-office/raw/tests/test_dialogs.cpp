// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
#include "DialogModel.h"
#include "DialogPictures.h"

#include <QBuffer>
#include <QImage>
#include <QPainter>

using namespace Qt::StringLiterals;

namespace
{
QVariantMap json(const char *text)
{
    const QVariantMap map = QJsonDocument::fromJson(text).object().toVariantMap();
    if (map.isEmpty()) qWarning("Not JSON: %s", text);
    return map;
}

// Two names with their fields, a tick under them, a list, and the answers.
const char *form = R"({ "jsontype": "dialog", "type": "dialog", "id": "5", "title": "Form", "dialogid": "FormDialog", "init_focus_id": "size", "responses": [{ "id": "ok", "response": 1 }, { "id": "cancel", "response": 0 }], "children": [
    { "id": "box", "type": "container", "vertical": true, "children": [
        { "id": "grid", "type": "grid", "children": [
            { "id": "namelabel", "type": "fixedtext", "text": "~Name:", "labelFor": "name", "left": "0", "top": "0" },
            { "id": "", "type": "borderwindow", "left": "1", "top": "0", "children": [{ "id": "name", "type": "edit", "text": "One" }] },
            { "id": "sizelabel", "type": "fixedtext", "text": "Width & height:", "labelFor": "size", "left": "0", "top": "1" },
            { "id": "size", "type": "metricfield", "text": "2.50 cm", "value": "2.5", "min": "0", "max": "4", "step": "0.5", "left": "1", "top": "1" },
            { "id": "keep", "type": "checkbox", "text": "~Keep", "checked": "false", "left": "0", "top": "2" }] },
        { "id": "list", "type": "treelistbox", "entries": [{ "text": "A", "row": "0" }, { "text": "B", "row": "1" }] },
        { "id": "", "type": "buttonbox", "children": [{ "id": "cancel", "type": "pushbutton", "text": "Cancel" }, { "id": "ok", "type": "pushbutton", "text": "OK", "has_default": true }] }] }] })";
}

class TestDialogs : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void describes();
    void linesUp();
    void answers();
    void keepsWhatIsTyped();
    void updatesInPlace();
    void oneOfAGroup();
    void numbers_data();
    void numbers();
    void picksRows();
    void popups();
    void insertsATable();
    void pressesWhatStaysDown();
    void asksForFiles();
    void asksForColors();
    void pictures();

private:
    void act(const char *data) { m_model->readDialog({{u"jsontype"_s, u"dialog"_s}, {u"id"_s, u"5"_s}, {u"action"_s, u"action"_s}, {u"data"_s, json(data)}}); }
    void update(const char *control) { m_model->readDialog({{u"jsontype"_s, u"dialog"_s}, {u"id"_s, u"5"_s}, {u"action"_s, u"update"_s}, {u"control"_s, json(control)}}); }
    // The document as flat XML.
    static QByteArray written(OfficeDocument &document)
    {
        QTemporaryDir folder;
        QFile saved(folder.filePath(u"it.fodt"_s));
        document.saveAs(QUrl::fromLocalFile(saved.fileName()));
        return Bench::until([&] { return !document.saving() && saved.exists(); }) && saved.open(QIODevice::ReadOnly) ? saved.readAll() : QByteArray();
    }
    DialogControl *control(const char *name) const { return m_model->findControl(QLatin1String(name)); }
    // The last thing said to LibreOffice: "id cmd data type".
    QString said() const
    {
        if (m_sent->isEmpty()) return {};
        const QVariantMap event = m_sent->last().at(1).toMap();
        return u"%1 %2 %3 %4"_s.arg(event.value(u"id"_s).toString(), event.value(u"cmd"_s).toString(), event.value(u"data"_s).toString(), event.value(u"type"_s).toString());
    }

    std::unique_ptr<DialogModel> m_model;
    std::unique_ptr<QSignalSpy> m_sent;
};

void TestDialogs::init()
{
    m_model = std::make_unique<DialogModel>();
    m_sent = std::make_unique<QSignalSpy>(m_model.get(), &DialogModel::sent);
    m_model->readDialog(json(form));
}

void TestDialogs::describes()
{
    QCOMPARE(m_model->count(), 1);
    const DialogWindow *dialog = m_model->at(0);
    QCOMPARE(dialog->kind(), DialogWindow::Dialog);
    QCOMPARE(dialog->title(), u"Form");
    QCOMPARE(dialog->startsAt(), control("size"));
    // The letter that goes with Alt, and an "&" of its own.
    QCOMPARE(control("namelabel")->text(), u"&Name:");
    QCOMPARE(control("sizelabel")->plainText(), u"Width & height:");
    // The edge drawn around a field is not in the way, and its name is known.
    QCOMPARE(control("name")->parentControl(), control("grid"));
    QCOMPARE(control("name")->label(), QString());
    m_model->readDialog(json(R"({ "jsontype": "dialog", "id": "5", "action": "close" })"));
    QCOMPARE(m_model->count(), 0);
}

void TestDialogs::linesUp()
{
    QVERIFY(control("namelabel")->isName());
    QVERIFY(!control("keep")->isName());
    // The tick goes under the fields.
    QCOMPARE(control("keep")->column(), 1);
    // With a field of its own beside it, it stays at the left.
    update(R"({ "id": "grid", "type": "grid", "children": [
        { "id": "namelabel", "type": "fixedtext", "text": "~Name:", "labelFor": "name", "left": "0", "top": "0" },
        { "id": "name", "type": "edit", "left": "1", "top": "0" },
        { "id": "keep", "type": "checkbox", "left": "0", "top": "2" },
        { "id": "size", "type": "metricfield", "left": "1", "top": "2" }] })");
    QTRY_COMPARE(control("keep")->column(), 0);
}

void TestDialogs::answers()
{
    DialogWindow *dialog = m_model->at(0);
    QCOMPARE(dialog->buttons().size(), 2);
    QCOMPARE(dialog->defaultButton(), control("ok"));
    QVERIFY(!control("ok")->parentControl()->visible());
    dialog->accept();
    QCOMPARE(said(), u"ok click 1 responsebutton");
    dialog->close();
    QCOMPARE(said(), u"cancel click 0 responsebutton");
    control("keep")->setChecked(true);
    QCOMPARE(said(), u"keep change true checkbox");
    // One number says the key and what it writes.
    QVERIFY(control("keep")->key(Qt::Key_H, Qt::ShiftModifier, u"H"_s));
    QCOMPARE(said(), u"keep keypress 72 checkbox");
    QVERIFY(control("keep")->key(Qt::Key_Backspace, Qt::NoModifier, u"\b"_s));
    QCOMPARE(said(), u"keep keypress 1283 checkbox");
}

void TestDialogs::keepsWhatIsTyped()
{
    DialogControl *name = control("name");
    name->write(u"Two"_s);
    name->write(u"Two words"_s);
    QCOMPARE(said(), u"name change Two words edit");
    // What LibreOffice says back of the first one comes late.
    act(R"({ "control_id": "name", "action_type": "setText", "text": "Two" })");
    QCOMPARE(name->text(), u"Two words");
    update(R"({ "id": "name", "type": "edit", "text": "Two words" })");
    QCOMPARE(name->text(), u"Two words");
    // Something of its own waits until the typing is over.
    act(R"({ "control_id": "name", "action_type": "setText", "text": "TWO WORDS" })");
    QCOMPARE(name->text(), u"Two words");
    name->finish();
    QCOMPARE(name->text(), u"TWO WORDS");

    // A number is said as one, whatever its unit, and written LibreOffice's way.
    DialogControl *size = control("size");
    size->write(u"15 mm"_s);
    QCOMPARE(said(), u"size change 1.5 spinfield");
    act(R"({ "control_id": "size", "action_type": "setText", "text": "1.5" })");
    QCOMPARE(size->text(), u"15 mm");
    size->finish();
    QCOMPARE(size->text(), u"1.50 cm");
    size->step(1);
    QCOMPARE(said(), u"size value 2 spinfield");
    size->step(10);
    QCOMPARE(said(), u"size value 4 spinfield");
}

void TestDialogs::updatesInPlace()
{
    DialogControl *const name = control("name"), *const grid = control("grid");
    QSignalSpy children(grid, &DialogControl::childrenChanged);
    update(R"({ "id": "grid", "type": "grid", "children": [
        { "id": "namelabel", "type": "fixedtext", "text": "Title:", "left": "0", "top": "0" }, { "id": "name", "type": "edit", "text": "One", "left": "1", "top": "0" },
        { "id": "sizelabel", "type": "fixedtext", "left": "0", "top": "1" }, { "id": "size", "type": "metricfield", "left": "1", "top": "1" }, { "id": "keep", "type": "checkbox", "left": "0", "top": "2" }] })");
    QCOMPARE(children.count(), 0);
    QCOMPARE(control("name"), name);
    QCOMPARE(control("namelabel")->text(), u"Title:");
    act(R"({ "control_id": "name", "action_type": "disable" })");
    QVERIFY(!name->enabled());
    act(R"({ "control_id": "grid", "action_type": "enable" })");
    QVERIFY(name->enabled());
    act(R"({ "control_id": "name", "action_type": "hide" })");
    QVERIFY(!name->visible());
}

void TestDialogs::oneOfAGroup()
{
    update(R"({ "id": "grid", "type": "grid", "children": [{ "id": "name", "type": "radiobutton", "group": "where", "checked": "true" }, { "id": "size", "type": "radiobutton", "group": "where", "checked": "false" }] })");
    m_sent->clear();
    control("size")->setChecked(true);
    QVERIFY(!control("name")->checked());
    // Both are told: a dialog may listen to only one of the two.
    QCOMPARE(m_sent->count(), 2);
    QCOMPARE(m_sent->first().at(1).toMap().value(u"id"_s), u"name"_s);
    QCOMPARE(said(), u"size change true radiobutton");
}

void TestDialogs::numbers_data()
{
    QTest::addColumn<QString>("text");
    QTest::addColumn<QString>("unit");
    QTest::addColumn<double>("value");
    QTest::newRow("plain") << u"12"_s << QString() << 12.;
    QTest::newRow("comma") << u"2,5"_s << u"cm"_s << 2.5;
    QTest::newRow("thousands") << u"1.234,5"_s << QString() << 1234.5;
    QTest::newRow("grouped") << u"1,234,567"_s << QString() << 1234567.;
    QTest::newRow("another unit") << u"1 in"_s << u"cm"_s << 2.54;
    QTest::newRow("less") << u"-0.5 pt"_s << u"pt"_s << -.5;
    QTest::newRow("part") << u"50 %"_s << u"%"_s << 50.;
}

void TestDialogs::numbers()
{
    QFETCH(QString, text);
    QFETCH(QString, unit);
    QFETCH(double, value);
    QCOMPARE(DialogControl::number(text, unit), value);
    QVERIFY(std::isnan(DialogControl::number(u"-"_s, unit)));
}

void TestDialogs::picksRows()
{
    DialogControl *list = control("list");
    QCOMPARE(list->rows()->count(), 2);
    list->choose(1);
    QCOMPARE(said(), u"list select 1 treeview");
    QCOMPARE(list->rows()->current(), 1);
    list->activate(0);
    QCOMPARE(said(), u"list activate 0 treeview");
}

void TestDialogs::popups()
{
    m_model->readDialog(json(R"({ "jsontype": "popup", "type": "modalpopup", "id": "6", "popupParent": "size", "children": [{ "id": "none", "type": "pushbutton", "text": "None" }] })"));
    QCOMPARE(m_model->count(), 2);
    DialogWindow *popup = m_model->at(1);
    QCOMPARE(popup->kind(), DialogWindow::Popup);
    QCOMPARE(popup->owner(), control("size"));
    QCOMPARE(m_model->under(popup), m_model->at(0));
    popup->close();
    QCOMPARE(said(), u"__POPOVER__ close  popover");
}

void TestDialogs::insertsATable()
{
    const auto document = Bench::document(OfficeDocument::Text);
    QVERIFY(document);
    m_model = std::make_unique<DialogModel>();
    m_model->setDocument(document.get());
    document->run(u".uno:InsertTable"_s);
    QVERIFY(Bench::until([&] { return m_model->count() == 1; }));
    DialogControl *const columns = control("colspin"), *const rows = control("rowspin");
    QVERIFY(columns && rows);
    columns->write(u"4"_s);
    rows->write(u"3"_s);
    rows->finish();
    m_model->at(0)->accept();
    QVERIFY(Bench::until([&] { return m_model->count() == 0; }));
    const QByteArray text = written(*document);
    QCOMPARE(text.count("<table:table-cell "), 12);
    QCOMPARE(text.count("<table:table-row"), 3);
}

// The kinds of a fill: each brings a page of its own.
void TestDialogs::pressesWhatStaysDown()
{
    const auto document = Bench::document(OfficeDocument::Text);
    QVERIFY(document);
    m_model = std::make_unique<DialogModel>();
    m_model->setDocument(document.get());
    document->run(u".uno:ParagraphDialog"_s);
    QVERIFY(Bench::until([&] { return control("btncolor"); }));
    DialogControl *page = control("btncolor"), *const pages = m_model->at(0)->pages();
    while (page->parentControl() != pages) page = page->parentControl();
    pages->showPage(int(pages->children().indexOf(page)));
    control("btncolor")->setChecked(true);
    QVERIFY(Bench::until([&] { return control("hex_custom"); }));
    QVERIFY(control("btncolor")->checked());
    control("hex_custom")->write(u"20a060"_s);
    control("hex_custom")->finish();
    QVERIFY(Bench::until([&] { return control("R_custom")->text() == u"32"; }));
    m_model->at(0)->accept();
    QVERIFY(Bench::until([&] { return m_model->count() == 0; }));
    QVERIFY(written(*document).contains("fo:background-color=\"#20a060\""));
}

// LibreOffice's own file dialogs would open where nobody sees them.
void TestDialogs::asksForFiles()
{
    const auto document = Bench::document(OfficeDocument::Text);
    QVERIFY(document);
    QTemporaryDir folder;
    const auto save = [&](const QString &name) {
        const QString file = folder.filePath(name);
        document->saveAs(QUrl::fromLocalFile(file));
        return Bench::until([&] { return !document->saving() && QFile::exists(file); }) ? QUrl::fromLocalFile(file) : QUrl();
    };
    Bench::type(*document, u"As it was"_s);
    const QUrl original = save(u"original.odt"_s);
    Bench::type(*document, u" and more"_s);
    QVERIFY(original.isValid() && save(u"later.odt"_s).isValid());

    m_model = std::make_unique<DialogModel>();
    m_model->setDocument(document.get());
    QSignalSpy asked(document.get(), &OfficeDocument::fileAsked);
    document->run(u".uno:CompareDocuments"_s);
    QVERIFY(Bench::until([&] { return !asked.isEmpty(); }));
    const QVariantMap what = asked.first().first().toMap();
    QVERIFY(!what.value(u"save"_s).toBool());
    QVERIFY(what.value(u"filters"_s).toList().size() > 5);
    document->chooseFile(what.value(u"id"_s).toInt(), {original}, 0);
    // The dialog of the changes found comes with them.
    QVERIFY(Bench::until([&] { return m_model->count() == 1; }));
    QVERIFY(written(*document).contains("<text:insertion>"));
}

// Its window for a colour says nothing of itself, and holds the dialog it came from.
void TestDialogs::asksForColors()
{
    const auto document = Bench::document(OfficeDocument::Text);
    QVERIFY(document);
    m_model = std::make_unique<DialogModel>();
    m_model->setDocument(document.get());
    document->run(u".uno:BorderDialog"_s);
    QVERIFY(Bench::until([&] { return control("linecolorlb"); }));
    const QSignalSpy asked(m_model.get(), &DialogModel::colorAsked);
    for (const QColor &color : {QColor(), QColor(u"#20a060"_s)}) {
        const auto before = asked.size();
        control("linecolorlb")->send(u"toggle"_s);
        QVERIFY(Bench::until([&] { return control("color_picker_button"); }));
        control("color_picker_button")->click();
        QVERIFY(Bench::until([&] { return asked.size() > before; }));
        const QColor was = control("linecolorlb")->swatch();
        m_model->answerColor(asked.last().first().toString(), color);
        QVERIFY(Bench::until([&] { return m_model->count() == 1 && control("linecolorlb")->swatch() == (color.isValid() ? color : was); }));
    }
}

void TestDialogs::pictures()
{
    const auto url = [](const QImage &image) {
        QByteArray bytes;
        QBuffer buffer(&bytes);
        image.save(&buffer, "PNG");
        return u"data:image/png;base64,"_s + QString::fromLatin1(bytes.toBase64());
    };
    // The colour of a button, which is the button's to draw.
    QImage colour(38, 15, QImage::Format_ARGB32);
    colour.fill(QColor(128, 128, 128));
    QPainter(&colour).fillRect(1, 1, 36, 13, QColor(200, 30, 40));
    QCOMPARE(DialogPictures::ofDesktop(url(colour), DialogPictures::Icon).swatch, QColor(200, 30, 40));
    // The grey of LibreOffice's dialogs is not the desktop's; a page keeps its white.
    QImage drawing(80, 60, QImage::Format_ARGB32);
    drawing.fill(QColor(0xef, 0xef, 0xef));
    const auto read = [](const QString &from) { return QImage::fromData(QByteArray::fromBase64(from.section(u',', 1).toLatin1())); };
    QCOMPARE(read(DialogPictures::ofDesktop(url(drawing), DialogPictures::Drawing).url).pixelColor(5, 5).alpha(), 0);
    drawing.fill(Qt::white);
    const auto page = DialogPictures::ofDesktop(url(drawing), DialogPictures::Paper);
    QVERIFY(page.white);
    QCOMPARE(read(page.url).pixelColor(5, 5), QColor(Qt::white));
}

QTEST_MAIN(TestDialogs)
#include "test_dialogs.moc"

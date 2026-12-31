// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Bench.h"
#include "impress/show/SlideShow.h"

#include <QJsonArray>
#include <QJsonDocument>

using namespace Qt::StringLiterals;

class TestShow : public QObject
{
    Q_OBJECT

    // A slide where each of `clicks` is what one click starts; "a" is a shape in its middle.
    static Timeline timeline(const QByteArray &clicks, const QByteArray &more = {})
    {
        const QByteArray tree = "{\"type\":1,\"nodeType\":5,\"children\":[{\"type\":2,\"nodeType\":4,\"children\":[" + clicks + "]}" + (more.isEmpty() ? QByteArray() : ',' + more) + "]}";
        const QJsonDocument read = QJsonDocument::fromJson(tree);
        Q_ASSERT(read.isObject());
        return Timeline(read.object(), {{u"a"_s, {QRectF(0.4, 0.4, 0.2, 0.2), Qt::red, {}, Qt::black}}, {u"b"_s, {QRectF(0, 0, 0.5, 0.5), {}, {}, {}}}, {u"b_1"_s, {QRectF(0, 0.2, 0.5, 0.1), {}, {}, {}}}});
    }
    static QByteArray click(const QByteArray &effects, const QByteArray &begin = "\"INDEFINITE\"")
    {
        return "{\"type\":1,\"fill\":3,\"begin\":" + begin + ",\"children\":[{\"type\":1,\"fill\":3,\"begin\":0,\"children\":[" + effects + "]}]}";
    }
    static LayerState after(const Timeline &made, double now, const QString &layer = u"a"_s) { return made.at({{now, Timeline::never}}).value(layer); }

private Q_SLOTS:
    void formulas()
    {
        const Formula::Shape shape{0.5, 0.25, 0.2, 0.1};
        const auto value = [&](const char *text, double t = 0) { return Formula(QString::fromLatin1(text)).value(shape, t); };
        QCOMPARE(value("1+height/2"), 1.05);
        QCOMPARE(value("0-width/2"), -0.1);
        QCOMPARE(value("x-0.25"), 0.25);
        QCOMPARE(value("#ppt_x+#ppt_w*2"), 0.9);
        QCOMPARE(value("-(1+2)*3e-1"), -0.9);
        QCOMPARE(value("min(x,y)+max(1,2)"), 2.25);
        QVERIFY(qAbs(value("y-sin(pi*$)/3", 0.5) - (0.25 - 1.0 / 3)) < 1e-9);
        QVERIFY(Formula(u"y+"_s).isEmpty());
        QVERIFY(Formula(u"nothing(3)"_s).isEmpty());
    }

    void entrance()
    {
        const Timeline made = timeline(click(R"({"type":1,"fill":3,"nodeType":1,"id":"fly","children":[
            {"type":5,"duration":0.001,"fill":3,"attribute":"Visibility","to":true,"target":"a"},
            {"type":4,"duration":2,"fill":3,"attribute":"Y","values":["1+height/2","y"],"keyTimes":[0,1],"target":"a"}]})"));
        QCOMPARE(made.steps().size(), 1);
        QCOMPARE(made.steps().first().length, 2.0);
        QCOMPARE(made.steps().first().effects, QStringList{u"fly"_s});
        QVERIFY(!made.start().value(u"a"_s).visible);
        QVERIFY(made.start().value(u"b"_s).visible);
        QVERIFY(after(made, 0).visible);
        QCOMPARE(after(made, 0).y, 1.1);
        QCOMPARE(after(made, 1).y, 0.8);
        QCOMPARE(after(made, 2).y, 0.5);
        QCOMPARE(after(made, Timeline::never).y, 0.5);
        QCOMPARE(made.length({u"fly"_s}), 2.0);
        QCOMPARE(made.playing({u"fly"_s}, 1).value(u"a"_s).y, 0.8);
    }

    // What does not hold is as if it had never been once it is over.
    void fills()
    {
        const Timeline made = timeline(click(R"({"type":1,"fill":3,"nodeType":1,"children":[{"type":4,"duration":1,"attribute":"Opacity","values":[1,0],"target":"a"}]})"));
        QCOMPARE(after(made, 0.5).opacity, 0.5);
        QCOMPARE(after(made, 1).opacity, 1.0);
    }

    void repeats()
    {
        const Timeline made = timeline(click(R"({"type":1,"fill":3,"nodeType":1,"duration":1,"autoReverse":true,"repeatCount":"INDEFINITE","children":[{"type":8,"duration":1,"fill":3,"transform":2,"by":90,"target":"a"}]})"));
        QVERIFY(made.steps().first().endless);
        QCOMPARE(made.steps().first().length, 2.0);
        QCOMPARE(after(made, 0.5).rotation, 45.0);
        QCOMPARE(after(made, 1.5).rotation, 45.0);
        QCOMPARE(after(made, 101).rotation, 90.0);
        const Timeline twice = timeline(click(R"({"type":1,"fill":3,"nodeType":1,"children":[{"type":4,"duration":1,"repeatCount":2.5,"fill":3,"attribute":"X","values":[0,1],"target":"a"}]})"));
        QCOMPARE(twice.steps().first().length, 2.5);
        QCOMPARE(after(twice, 1.25).x, 0.25);
        QCOMPARE(after(twice, 9).x, 0.5);
    }

    void pace()
    {
        const Timeline made = timeline(click(R"({"type":1,"fill":3,"nodeType":1,"acceleration":0.5,"decelerate":0.5,"children":[{"type":6,"duration":2,"fill":3,"path":"M 0 0 L 0.25 0 l 0 0.25","target":"a"}]})"));
        QCOMPARE(after(made, 0.5).x, 0.5 + 0.5 * 0.125);
        QCOMPARE(after(made, 1).x, 0.75);
        QCOMPARE(after(made, 2).y, 0.75);
    }

    // Dimmed once its effect is over, and hidden at the next click.
    void afterEffects()
    {
        const Timeline made = timeline(click(R"({"type":1,"fill":3,"nodeType":1,"id":"in","children":[{"type":5,"duration":1,"fill":3,"attribute":"Visibility","to":true,"target":"a"}]},
            {"type":7,"begin":{"trigger":2,"node":"in","offset":0},"duration":0.001,"fill":3,"attribute":"DimColor","to":255,"target":"a"})")
            + ',' + click(R"({"type":5,"duration":0.001,"fill":3,"attribute":"Visibility","to":false,"target":"a"})"));
        QVERIFY(!after(made, 0.9).dim);
        QCOMPARE(after(made, 1.1).dim, QColor(Qt::blue));
        QVERIFY(after(made, 5).visible);
        QVERIFY(!made.at({{5, 4}, {1, Timeline::never}}).value(u"a"_s).visible);
    }

    // Begins with no click, and one that a click on another shape starts.
    void sequences()
    {
        const Timeline made = timeline(click(R"({"type":5,"duration":1,"attribute":"Opacity","to":0.5,"target":"a"})", "0"),
            R"({"type":2,"nodeType":6,"children":[{"type":1,"fill":3,"begin":{"trigger":5,"source":"b","offset":0},"children":[{"type":1,"fill":3,"nodeType":1,"children":[{"type":5,"duration":0.1,"fill":3,"attribute":"Visibility","to":false,"target":"a"}]}]}]})");
        QVERIFY(made.steps().first().byItself);
        QCOMPARE(made.triggers().size(), 1);
        QCOMPARE(made.triggers().first().source, u"b"_s);
        QVERIFY(made.at({}).value(u"a"_s).visible);
        QVERIFY(!made.at({}, {{{1, Timeline::never}}}).value(u"a"_s).visible);
    }

    void paragraphsFollowTheirShape()
    {
        const Timeline made = timeline(click(R"({"type":1,"fill":3,"nodeType":1,"children":[{"type":4,"duration":1,"fill":3,"attribute":"X","values":["x","x+0.5"],"target":"b"}]})"));
        QCOMPARE(after(made, 1, u"b_1"_s).x, 0.75);
        QCOMPARE(after(made, 1, u"b_1"_s).y, 0.25);
    }

    void colours()
    {
        const Timeline made = timeline(click(R"({"type":7,"duration":1,"fill":3,"attribute":"FillColor","to":255,"target":"a"},{"type":7,"duration":1,"fill":3,"attribute":"CharColor","colorSpace":1,"by":[0,0,0.5],"target":"a"})"));
        QCOMPARE(after(made, 0.5).fill->rgb(), qRgb(128, 0, 128));
        QVERIFY(qAbs(after(made, 1).text->lightnessF() - 0.5) < 0.01);
    }

    // The deck of tests/data/, and what a show of it does.
    void show()
    {
        const auto document = deck();
        QVERIFY(document);
        ShowDeck slides;
        slides.setDocument(document.get());
        slides.setRoom({320, 180});
        slides.load();
        QVERIFY(Bench::until([&] { return slides.ready(); }));
        QCOMPARE(slides.slides().size(), document->parts());

        SlideShow show;
        show.setDeck(&slides);
        QSignalSpy finished(&show, &SlideShow::finished);
        const auto up = [&](int index) { return Bench::until([&] { return show.index() == index && show.play()->ready() && show.play()->index() == index && !show.changing(); }); };
        show.start(1);
        QCOMPARE(show.state(), SlideShow::Showing);
        // The change into it ends at once at a click.
        QVERIFY(Bench::until([&] { return show.play()->ready(); }));
        if (show.changing()) show.next();
        QVERIFY(up(1));
        const int steps = show.play()->steps();
        QVERIFY(steps >= 2);
        show.next();
        show.next();
        QCOMPARE(show.play()->step(), 2);
        show.previous();
        QCOMPARE(show.play()->step(), 1);
        show.goTo(4);
        QVERIFY(Bench::until([&] { return show.index() == 4 && show.play()->index() == 4; }));
        show.previousSlide();
        QVERIFY(up(3));
        // Backwards a slide is as its last click left it.
        QCOMPARE(show.play()->step(), show.play()->steps());
        show.toLast();
        QVERIFY(Bench::until([&] { return show.play()->index() == document->parts() - 1; }));
        for (int i = 0; i < 40 && show.state() == SlideShow::Showing; ++i) show.next();
        QCOMPARE(show.state(), SlideShow::Ended);
        QCOMPARE(finished.count(), 0);
        show.next();
        QCOMPARE(show.state(), SlideShow::Off);
        QCOMPARE(finished.count(), 1);
    }

    void settings()
    {
        const auto document = deck();
        QVERIFY(document);
        const auto about = [&] { return Bench::script(*document, "show.about").toObject(); };
        const auto undo = [&](const char *command) { document->run(QLatin1String(command)); };

        Bench::script(*document, "show.setSettings", {{"title"_L1, "Settings"_L1}, {"values"_L1, QJsonObject{{"endless"_L1, true}, {"pause"_L1, 7}}}});
        QCOMPARE(about()["settings"_L1]["endless"_L1], true);
        QCOMPARE(about()["settings"_L1]["pause"_L1], 7);

        const auto custom = [&](const char *was, const char *name, const QJsonValue &slides) {
            Bench::script(*document, "show.setCustomShow", {{"was"_L1, QLatin1String(was)}, {"name"_L1, QLatin1String(name)}, {"slides"_L1, slides}, {"title"_L1, "Custom show"_L1}});
            return about()["shows"_L1].toArray();
        };
        QCOMPARE(custom("", "Short", QJsonArray{3, 0, 3}), (QJsonArray{QJsonObject{{"name"_L1, "Short"_L1}, {"slides"_L1, QJsonArray{3, 0, 3}}}}));
        QCOMPARE(custom("Short", "Shorter", QJsonArray{2}), (QJsonArray{QJsonObject{{"name"_L1, "Shorter"_L1}, {"slides"_L1, QJsonArray{2}}}}));
        undo("Undo");
        QCOMPARE(about()["shows"_L1][0]["name"_L1], "Short"_L1);
        undo("Redo");
        QCOMPARE(about()["shows"_L1][0]["name"_L1], "Shorter"_L1);
        QCOMPARE(custom("Shorter", "", QJsonValue::Null), QJsonArray());

        Bench::script(*document, "show.setHidden", {{"slides"_L1, QJsonArray{1, 2}}, {"hidden"_L1, true}, {"title"_L1, "Hide"_L1}});
        QCOMPARE(about()["hidden"_L1][2], true);
        undo("Undo");
        QCOMPARE(about()["hidden"_L1][1], false);
        QCOMPARE(about()["hidden"_L1][2], false);

        Bench::script(*document, "show.setTimes", {{"times"_L1, QJsonObject{{"0"_L1, 2.5}, {"1"_L1, 4}}}, {"title"_L1, "Timings"_L1}});
        const auto after = [&](int slide) { return Bench::script(*document, "show.presentation").toObject()["slides"_L1][slide]["after"_L1].toDouble(); };
        QCOMPARE(after(0), 2.5);
        QCOMPARE(after(1), 4.0);
        undo("Undo");
        QCOMPARE(after(0), -1.0);
    }

    // All of LibreOffice's effects, each way they go: what comes is there at the end as it was drawn, what
    // goes is not, and the others do something.
    // Letters and words that come one after the other, and what only LibreOffice can draw of a text.
    void letters()
    {
        const auto document = deck();
        QVERIFY(document);
        const auto add = [&](const char *effect, int shape, const QJsonObject &values) {
            const auto made = Bench::script(*document, "animations.add", {{"shape"_L1, shape}, {"effect"_L1, QLatin1String(effect)}});
            Bench::script(*document, "animations.set", {{"ids"_L1, made["selected"_L1]}, {"values"_L1, values}});
        };
        add("ooo-entrance-fade-in", 0, {{"iterate"_L1, 2}, {"interval"_L1, 0.5}});
        add("ooo-entrance-fade-in", 1, {{"iterate"_L1, 1}, {"interval"_L1, 1}});
        add("ooo-emphasis-reveal-underline", 0, {});

        ShowDeck slides;
        slides.setDocument(document.get());
        slides.setRoom({1280, 720});
        slides.load();
        QVERIFY(Bench::until([&] { return slides.ready(); }));
        slides.prepare(0);
        QVERIFY(Bench::until([&] { return !!slides.slide(0); }));
        const ShowSlidePtr slide = slides.slide(0);
        QStringList title, line;
        bool underlined = false;
        for (const auto &layer : slide->layers) {
            if (layer.name.contains(u'.')) (title.isEmpty() || layer.name.section(u'.', 0, 0) == title.first().section(u'.', 0, 0) ? title : line).append(layer.name);
            underlined = underlined || (!layer.dressed.isNull() && layer.dressed != layer.picture);
        }
        // "Transitions and animations", and "Every slide comes in its own way; the shapes on the first ones do too."
        QVERIFY2(qAbs(title.size() - 24) < 4, qPrintable(QString::number(title.size())));
        QCOMPARE(line.size(), 15);
        QVERIFY(underlined);

        const Timeline &timeline = slide->timeline;
        const auto seen = [&](const QStringList &pieces, const QHash<QString, LayerState> &states) {
            return std::count_if(pieces.cbegin(), pieces.cend(), [&](const QString &piece) { return states.value(piece).visible && states.value(piece).opacity > 0.01; });
        };
        QCOMPARE(seen(title, timeline.at({})), 0);
        const double length = timeline.steps()[0].length;
        const auto half = seen(title, timeline.at({{length / 2}}));
        QVERIFY2(half > title.size() / 3 && half < title.size() * 2 / 3 + 2, qPrintable(QString::number(half)));
        QVERIFY(timeline.at({{length / 2}}).value(title.first()).visible);
        QCOMPARE(seen(title, timeline.at({{length}})), title.size());
        QCOMPARE(seen(line, timeline.at({{}, {timeline.steps()[1].length}})), line.size());
        QVERIFY(!timeline.at({{}, {}}).value(title.last()).dressed);
        QVERIFY(timeline.at({{}, {}, {}}).value(title.last()).dressed);
        // What goes with a shape, as its video does, comes with it.
        SlidePlay play;
        play.setDeck(&slides);
        play.setIndex(0);
        play.begin(0);
        const QRectF where(0, 0, 0.5, 0.5);
        QCOMPARE(play.placeOf(title.first(), where)["opacity"_L1].toDouble(), 0.0);
        QCOMPARE(play.placeOf(u"elsewhere"_s, where)["rect"_L1].toRectF(), where);
        QVERIFY(play.next(0));
        play.advance(length);
        QCOMPARE(play.placeOf(title.first(), where)["opacity"_L1].toDouble(), 1.0);
        // Nothing of it stays in the document.
        ShowDeck again;
        again.setDocument(document.get());
        again.setRoom({1280, 720});
        again.load();
        QVERIFY(Bench::until([&] { return again.ready(); }));
        again.prepare(0);
        QVERIFY(Bench::until([&] { return !!again.slide(0); }));
        QCOMPARE(again.slide(0)->layers.size(), slide->layers.size());
        for (qsizetype i = 0; i < slide->layers.size(); ++i) QCOMPARE(again.slide(0)->layers[i].picture, slide->layers[i].picture);
    }

    void everyEffect()
    {
        struct Known { QString name, variant, kind; };
        QList<Known> effects;
        {
            const auto document = deck();
            QVERIFY(document);
            const QJsonObject known = Bench::script(*document, "animations.presets", {})["effects"_L1].toObject();
            for (auto effect = known.begin(); effect != known.end(); ++effect) {
                const QJsonArray ways = effect->toObject()["variants"_L1].toArray();
                for (int i = 0; i < qMax(1, int(ways.size())); ++i) effects.append({effect.key(), ways[i]["id"_L1].toString(), effect->toObject()["class"_L1].toString()});
            }
        }
        QVERIFY(effects.size() > 200);
        const auto look = [](const LayerState &state) {
            const auto round = [](double value) { return QString::number(qRound(value * 1000)); };
            const auto color = [](const std::optional<QColor> &value) { return value ? value->name() : u"-"_s; };
            return QStringList{state.visible ? u"seen"_s : u"hidden"_s, round(state.opacity), round(state.x), round(state.y), round(state.width), round(state.height), round(std::remainder(state.rotation, 360)), round(state.skewX), round(state.skewY),
                round(state.textScale), state.bold ? u"bold"_s : QString(), state.italic ? u"italic"_s : QString(), state.dressed ? u"dressed"_s : QString(), color(state.all), color(state.dim), color(state.fill), color(state.line), color(state.text), state.wipe ? round(state.wiped) : u"1000"_s}.join(u' ');
        };
        QStringList wrong;
        // A few at a time: with each one more there is more to go through.
        constexpr qsizetype few = 40;
        for (qsizetype from = 0; from < effects.size(); from += few) {
            const auto some = effects.mid(from, few);
            const auto document = deck();
            for (const Known &one : some) {
                QJsonObject wanted{{"shape"_L1, 0}, {"effect"_L1, one.name}};
                if (!one.variant.isEmpty()) wanted["variant"_L1] = one.variant;
                Bench::script(*document, "animations.add", wanted);
            }
            ShowDeck slides;
            slides.setDocument(document.get());
            slides.setRoom({320, 180});
            slides.load();
            QVERIFY(Bench::until([&] { return slides.ready(); }));
            slides.prepare(0);
            QVERIFY(Bench::until([&] { return !!slides.slide(0); }));
            const Timeline &all = slides.slide(0)->timeline;
            QCOMPARE(all.steps().size(), some.size());
            for (qsizetype i = 0; i < some.size(); ++i) {
                const QStringList effect = all.steps()[i].effects;
                const double length = all.length(effect);
                // The one that moves: the shape's, or for its text alone each of its paragraphs or letters.
                QString layer;
                const auto before = all.playing(effect, -0.001), after = all.playing(effect, length);
                for (const auto &[name, state] : all.playing(effect, length / 2).asKeyValueRange())
                    if (look(state) != look(before.value(name)) || look(after.value(name)) != look(before.value(name)) || layer.isEmpty()) layer = name;
                const auto at = [&](double time) { return all.playing(effect, time).value(layer); };
                LayerState still = all.at({}).value(layer);
                still.visible = true;
                const QString kind = some[i].kind, rest = look(still), last = look(at(length));
                bool moves = false;
                for (int part = 0; part <= 20; ++part) moves = moves || look(at(length * part / 20)) != rest;
                QString said;
                // Those that come and go again, once or past the slide, and the one that may be any of them.
                const bool passes = some[i].name == "ooo-entrance-flash-once"_L1 || some[i].name == "ooo-entrance-movie-credits"_L1 || some[i].name == "ooo-entrance-random"_L1;
                if (kind == "entrance"_L1 && at(-0.001).visible) said = u"is there before"_s;
                else if (kind == "entrance"_L1 && !passes && last != rest) said = "ends as "_L1 + last + " not "_L1 + rest;
                else if (kind == "exit"_L1 && at(length).visible) said = u"is there after"_s;
                else if (kind == "exit"_L1 && look(at(-0.001)) != rest) said = "begins as "_L1 + look(at(-0.001));
                else if ((kind == "emphasis"_L1 || kind == "path"_L1) && !moves) said = u"does nothing"_s;
                if (!said.isEmpty()) wrong.append(some[i].name + u' ' + some[i].variant + ": "_L1 + said);
            }
        }
        QVERIFY2(wrong.isEmpty(), qPrintable(wrong.join(u'\n')));
    }

    // What was drawn during a show becomes lines on the slides.
    void drawings()
    {
        const auto document = deck();
        QVERIFY(document);
        const auto layers = [&] { return Bench::script(*document, "show.shapes", {{"index"_L1, 0}}).toInt(); };
        const int before = layers();
        const QJsonObject drawn{{"slide"_L1, 0}, {"color"_L1, "#e01b24"_L1}, {"width"_L1, 0.004}, {"points"_L1, QJsonArray{QJsonArray{0.1, 0.1}, QJsonArray{0.5, 0.5}, QJsonArray{0.6, 0.4}}}};
        Bench::script(*document, "show.keepDrawings", {{"drawings"_L1, QJsonArray{drawn, drawn}}, {"title"_L1, "Drawings"_L1}});
        QCOMPARE(layers(), before + 2);
        document->run(u"Undo"_s);
        QCOMPARE(layers(), before);
        document->run(u"Redo"_s);
        QCOMPARE(layers(), before + 2);
    }

private:
    QTemporaryDir m_folder;
    // A copy each time: a document leaves a lock beside itself.
    std::unique_ptr<OfficeDocument> deck()
    {
        const QString file = m_folder.filePath(QString::number(m_copies++) + ".odp"_L1);
        if (!QFile::copy(QFINDTESTDATA("data/effects.odp"), file)) return {};
        auto document = std::make_unique<OfficeDocument>();
        document->open(QUrl::fromLocalFile(file));
        if (!Bench::until([&] { return document->status() == OfficeDocument::Ready; })) return {};
        return document;
    }
    int m_copies = 0;
};

QTEST_MAIN(TestShow)
#include "test_show.moc"

// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "CommandCatalog.h"
#include "EngineProcess.h"
#include "view/LokKeys.h"

#include <QDir>
#include <QFile>
#include <QFutureWatcher>
#include <QKeySequence>
#include <QLocale>
#include <QSet>
#include <QSettings>
#include <QXmlStreamReader>
#include <QtConcurrentRun>

#include <algorithm>

namespace
{
QStringList modulesOf(OfficeDocument::Kind kind)
{
    const QString own = kind == OfficeDocument::Text ? QStringLiteral("WriterCommands") : kind == OfficeDocument::Spreadsheet ? QStringLiteral("CalcCommands") : QStringLiteral("DrawImpressCommands");
    return {own, QStringLiteral("GenericCommands"), QStringLiteral("ChartCommands")};
}

QString keysOf(OfficeDocument::Kind kind)
{
    return kind == OfficeDocument::Text ? QStringLiteral("com.sun.star.text.TextDocument")
         : kind == OfficeDocument::Spreadsheet ? QStringLiteral("com.sun.star.sheet.SpreadsheetDocument") : QStringLiteral("com.sun.star.presentation.PresentationDocument");
}

// "B_SHIFT_MOD1" to "Ctrl+Shift+B".
QString keySequence(const QString &name)
{
    static const QHash<QString, QString> named{
        {QStringLiteral("PAGEDOWN"), QStringLiteral("PgDown")}, {QStringLiteral("PAGEUP"), QStringLiteral("PgUp")}, {QStringLiteral("RETURN"), QStringLiteral("Return")},
        {QStringLiteral("DELETE"), QStringLiteral("Del")}, {QStringLiteral("BACKSPACE"), QStringLiteral("Backspace")}, {QStringLiteral("INSERT"), QStringLiteral("Ins")},
        {QStringLiteral("ESCAPE"), QStringLiteral("Esc")}, {QStringLiteral("ADD"), QStringLiteral("+")}, {QStringLiteral("SUBTRACT"), QStringLiteral("-")},
        {QStringLiteral("MULTIPLY"), QStringLiteral("*")}, {QStringLiteral("DIVIDE"), QStringLiteral("/")}, {QStringLiteral("POINT"), QStringLiteral(".")},
        {QStringLiteral("COMMA"), QStringLiteral(",")}, {QStringLiteral("LESS"), QStringLiteral("<")}, {QStringLiteral("GREATER"), QStringLiteral(">")},
        {QStringLiteral("EQUAL"), QStringLiteral("=")}, {QStringLiteral("TILDE"), QStringLiteral("~")}, {QStringLiteral("QUOTELEFT"), QStringLiteral("`")},
        {QStringLiteral("BRACKETLEFT"), QStringLiteral("[")}, {QStringLiteral("BRACKETRIGHT"), QStringLiteral("]")}, {QStringLiteral("SEMICOLON"), QStringLiteral(";")},
        {QStringLiteral("NUMBERSIGN"), QStringLiteral("#")}, {QStringLiteral("COLON"), QStringLiteral(":")}};
    QStringList parts = name.split(QLatin1Char('_'));
    const QString key = parts.takeFirst();
    QString text;
    if (parts.contains(QLatin1String("MOD1"))) text += QLatin1String("Ctrl+");
    if (parts.contains(QLatin1String("MOD2"))) text += QLatin1String("Alt+");
    if (parts.contains(QLatin1String("SHIFT"))) text += QLatin1String("Shift+");
    if (parts.contains(QLatin1String("MOD3"))) return {};
    const QString word = named.value(key, key.size() > 1 && key.at(0) != QLatin1Char('F') ? key.left(1) + key.mid(1).toLower() : key);
    return QKeySequence(text + word, QKeySequence::PortableText).toString(QKeySequence::PortableText);
}

QString native(const QString &key) { return QKeySequence(key, QKeySequence::PortableText).toString(QKeySequence::NativeText); }

// Where the settings keep the keys chosen for a kind's commands (CommandKeys.qml).
QString chosenKey(OfficeDocument::Kind kind)
{
    return (kind == OfficeDocument::Text ? QStringLiteral("TextKeys") : kind == OfficeDocument::Spreadsheet ? QStringLiteral("SheetKeys") : QStringLiteral("SlidesKeys")) + QStringLiteral("/overrides");
}

// "~Bold" and "Zeichen(~B)" to what is read.
QString plain(QString text)
{
    text.remove(QLatin1Char('~'));
    if (text.endsWith(QLatin1String("..."))) text = text.chopped(3) + QChar(0x2026);
    return text;
}
}

CommandCatalog::CommandCatalog(QObject *parent)
    : QObject(parent)
{
    for (const auto kind : {OfficeDocument::Text, OfficeDocument::Spreadsheet, OfficeDocument::Presentation}) m_chosen[kind] = QSettings().value(chosenKey(kind)).toMap();
    const QString program = EngineProcess::libreOfficePath();
    if (program.isEmpty()) return;
    auto *watcher = new QFutureWatcher<Lists>(this);
    connect(watcher, &QFutureWatcher<Lists>::finished, this, [this, watcher] {
        const Lists lists = watcher->result();
        m_commands = lists.commands;
        m_keys = lists.keys;
        watcher->deleteLater();
        Q_EMIT readyChanged();
    });
    watcher->setFuture(QtConcurrent::run(&CommandCatalog::read, program + QStringLiteral("/../share/registry")));
}

CommandCatalog::Lists CommandCatalog::read(const QString &folder)
{
    Lists lists;
    const QString language = QLocale::system().name().section(QLatin1Char('_'), 0, 0);
    QStringList files;
    for (const char *name : {"main.xcd", "writer.xcd", "calc.xcd", "impress.xcd", "draw.xcd"}) files << folder + QLatin1Char('/') + QLatin1String(name);
    // A translation has the same lists with its own words: read last, they win.
    if (const QString words = folder + QStringLiteral("/res/registry_%1.xcd").arg(language); language != QLatin1String("en") && QFile::exists(words)) files << words;

    for (const QString &path : std::as_const(files)) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly)) continue;
        QXmlStreamReader xml(&file);
        const auto attribute = [&xml](const char *name) { return xml.attributes().value(QLatin1String(name)).toString(); };
        // Inside one of the lists: the names of the nodes from its top down.
        QString list;
        QStringList nodes;
        QString property;
        while (!xml.atEnd()) {
            const QXmlStreamReader::TokenType token = xml.readNext();
            if (token == QXmlStreamReader::StartElement) {
                if (xml.name() == QLatin1String("component-data")) {
                    list = attribute("oor:name");
                    if (!list.endsWith(QLatin1String("Commands")) && list != QLatin1String("Accelerators")) xml.skipCurrentElement();
                    nodes.clear();
                } else if (xml.name() == QLatin1String("component-schema")) {
                    xml.skipCurrentElement();
                } else if (xml.name() == QLatin1String("node")) {
                    nodes << attribute("oor:name");
                } else if (xml.name() == QLatin1String("prop")) {
                    property = attribute("oor:name");
                } else if (xml.name() == QLatin1String("value") && !nodes.isEmpty()) {
                    const QString text = xml.readElementText();
                    if (list == QLatin1String("Accelerators")) {
                        // PrimaryKeys, Modules, com.sun.star.text.TextDocument, B_MOD1.
                        if (property != QLatin1String("Command") || !nodes.contains(QLatin1String("PrimaryKeys"))) continue;
                        const QString module = nodes.contains(QLatin1String("Global")) ? QStringLiteral("Global") : nodes.value(nodes.size() - 2);
                        const QString key = keySequence(nodes.last());
                        QStringList &known = lists.keys[module][text];
                        if (key.isEmpty() || known.contains(key)) continue;
                        // The shortest is the one people know: Ctrl+C before Ctrl+Ins.
                        known.insert(std::find_if(known.begin(), known.end(), [&key](const QString &other) { return other.size() > key.size(); }), key);
                    } else {
                        Command &command = lists.commands[list][nodes.last()];
                        if (property == QLatin1String("Label")) command.label = plain(text);
                        else if (property == QLatin1String("ContextLabel")) command.context = plain(text);
                        else if (property == QLatin1String("PopupLabel")) command.popup = plain(text);
                        else if (property == QLatin1String("TooltipLabel")) command.tooltip = plain(text);
                    }
                }
            } else if (token == QXmlStreamReader::EndElement && xml.name() == QLatin1String("node") && !nodes.isEmpty()) {
                nodes.removeLast();
            }
        }
    }
    return lists;
}

const CommandCatalog::Command *CommandCatalog::find(const QString &command, OfficeDocument::Kind kind) const
{
    const QString name = OfficeDocument::fullName(command);
    for (const QString &module : modulesOf(kind)) {
        const auto list = m_commands.constFind(module);
        if (list == m_commands.cend()) continue;
        const auto found = list->constFind(name);
        if (found != list->cend() && !found->label.isEmpty()) return &*found;
    }
    return nullptr;
}

QString CommandCatalog::label(const QString &command, OfficeDocument::Kind kind) const
{
    const Command *found = find(command, kind);
    return found ? found->label : QString();
}

QStringList CommandCatalog::ownKeys(const QString &command, OfficeDocument::Kind kind) const
{
    QStringList keys = m_keys.value(keysOf(kind)).value(command);
    for (const QString &key : m_keys.value(QStringLiteral("Global")).value(command))
        if (!keys.contains(key)) keys << key;
    const QStringList taken = m_taken.value(kind).toStringList();
    keys.erase(std::remove_if(keys.begin(), keys.end(), [&taken](const QString &key) { return taken.contains(native(key)); }), keys.end());
    return keys;
}

QString CommandCatalog::key(const QString &command, OfficeDocument::Kind kind) const
{
    const QString name = OfficeDocument::fullName(command);
    const QVariant chosen = m_chosen.value(kind).value(name);
    const QStringList keys = chosen.isValid() ? chosen.toStringList() : ownKeys(name, kind);
    return keys.isEmpty() ? QString() : native(keys.first());
}

void CommandCatalog::setChosen(OfficeDocument::Kind kind, const QVariantMap &chosen)
{
    if (m_chosen.value(kind) == chosen) return;
    m_chosen[kind] = chosen;
    Q_EMIT readyChanged();
}

QVariantList CommandCatalog::keyChanges(OfficeDocument::Kind kind) const
{
    const auto codes = [](const QStringList &keys) {
        QVariantList list;
        for (const QString &key : keys) {
            const QKeySequence sequence(key, QKeySequence::PortableText);
            if (sequence.isEmpty() || LokKeys::key(sequence[0].key()) == 0) continue;
            // awt's modifiers are vcl's, twelve bits down.
            list << QVariantMap{{QStringLiteral("KeyCode"), LokKeys::key(sequence[0].key())}, {QStringLiteral("Modifiers"), LokKeys::modifiers(sequence[0].keyboardModifiers()) >> 12}};
        }
        return list;
    };
    QVariantList changes;
    const QVariantMap chosen = m_chosen.value(kind);
    for (auto it = chosen.cbegin(); it != chosen.cend(); ++it) {
        const QStringList keys = it->toStringList();
        QStringList gone = ownKeys(it.key(), kind);
        for (const QString &key : keys) gone.removeAll(key);
        changes << QVariantMap{{QStringLiteral("command"), it.key()}, {QStringLiteral("keys"), codes(keys)}, {QStringLiteral("gone"), codes(gone)}};
    }
    return changes;
}

QVariantList CommandCatalog::withKeys(OfficeDocument::Kind kind, const QStringList &others) const
{
    QVariantList found;
    // Two of a name on the same keys do the same (Justified, of a paragraph and of a shape's text).
    QSet<QString> listed;
    for (const QVariant &command : all(kind)) {
        const QVariantMap map = command.toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        const QStringList keys = ownKeys(id, kind);
        if (keys.isEmpty() && !others.contains(id)) continue;
        const QString row = map.value(QStringLiteral("name")).toString() + u'\n' + keys.join(u'\n');
        if (!keys.isEmpty() && listed.contains(row)) continue;
        listed.insert(row);
        found << QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("name"), map.value(QStringLiteral("name"))}, {QStringLiteral("keys"), keys}};
    }
    return found;
}

QString CommandCatalog::tip(const QString &command, OfficeDocument::Kind kind) const
{
    const Command *found = find(command, kind);
    if (!found) return {};
    const QString words = !found->tooltip.isEmpty() ? found->tooltip : !found->popup.isEmpty() ? found->popup : found->label;
    const QString shortcut = key(command, kind);
    return shortcut.isEmpty() ? words : QStringLiteral("%1 (%2)").arg(words, shortcut);
}

void CommandCatalog::check(OfficeDocument *document)
{
    const OfficeDocument::Kind kind = document->kind();
    if (!ready() || m_unknown.contains(kind)) return;
    QStringList names;
    for (const QVariant &command : all(kind)) names << command.toMap().value(QStringLiteral("id")).toString();
    m_unknown.insert(kind, {});
    document->callScript(QStringLiteral("settings.commandStates"), {{QStringLiteral("names"), names}}, [catalog = QPointer(this), kind, names](const QVariant &answer) {
        if (!catalog) return;
        const QStringList states = answer.toStringList();
        for (qsizetype i = 0; i < states.size(); ++i)
            if (states[i] == QLatin1String("unknown")) catalog->m_unknown[kind].insert(names[i]);
        Q_EMIT catalog->readyChanged();
    });
}

QVariantList CommandCatalog::all(OfficeDocument::Kind kind) const
{
    QVariantList result;
    QSet<QString> seen = m_unknown.value(kind);
    for (const QString &module : modulesOf(kind)) {
        // A chart's own are of use only inside one.
        if (module == QLatin1String("ChartCommands")) continue;
        const auto &commands = m_commands.value(module);
        for (auto it = commands.cbegin(); it != commands.cend(); ++it) {
            // Without words, or a submenu's name.
            if (it->label.isEmpty() || it.key().endsWith(QLatin1String("Menu")) || !it.key().startsWith(QLatin1String(".uno:")) || seen.contains(it.key())) continue;
            seen.insert(it.key());
            // The words of a tool bar's tip say how its button is pressed too.
            static const QRegularExpression aside(QStringLiteral(" \\([^)]*double click[^)]*\\)$"));
            QString name = !it->popup.isEmpty() ? it->popup : !it->tooltip.isEmpty() ? it->tooltip : it->label;
            name.remove(aside);
            result << QVariantMap{{QStringLiteral("id"), it.key()}, {QStringLiteral("name"), name}, {QStringLiteral("keywords"), it->label + QLatin1Char(' ') + it->context},
                                  {QStringLiteral("description"), QString()}, {QStringLiteral("key"), key(it.key(), kind)}};
        }
    }
    std::sort(result.begin(), result.end(), [](const QVariant &a, const QVariant &b) { return a.toMap().value(QStringLiteral("name")).toString().localeAwareCompare(b.toMap().value(QStringLiteral("name")).toString()) < 0; });
    return result;
}

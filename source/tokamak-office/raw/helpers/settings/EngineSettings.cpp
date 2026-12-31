// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "EngineSettings.h"
#include "Languages.h"
#include "engine/CommandCatalog.h"
#include "engine/Profile.h"
#include "shell/SystemInfo.h"

#include <QCollator>
#include <QDir>
#include <QGuiApplication>
#include <QLocale>
#include <QPalette>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QXmlStreamReader>

#include <algorithm>

namespace
{
QString dataFile(const QString &name)
{
    const QString folder = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(folder);
    return folder + QLatin1Char('/') + name;
}
QString adoptedFile() { return dataFile(QStringLiteral("libreoffice-options.xcu")); }
QString colorsFile() { return dataFile(QStringLiteral("colors.xcu")); }
QString wordsFile() { return dataFile(QStringLiteral("wordbook/standard.dic")); }

QByteArray read(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
}

// Every <item> of a registry, whole, by what it is about: its path and the names in it.
QHash<QString, QByteArray> itemsOf(const QByteArray &registry)
{
    QHash<QString, QByteArray> items;
    for (qsizetype from = 0; (from = registry.indexOf("<item ", from)) >= 0;) {
        const qsizetype to = registry.indexOf("</item>", from);
        if (to < 0) break;
        const QByteArray item = registry.mid(from, to + 7 - from);
        QString about;
        QXmlStreamReader xml(item);
        xml.setNamespaceProcessing(false);
        while (!xml.atEnd()) {
            if (xml.readNext() != QXmlStreamReader::StartElement) continue;
            const QString name = xml.attributes().value(QLatin1String("oor:path")).toString() + xml.attributes().value(QLatin1String("oor:name")).toString();
            if (!name.isEmpty()) about += name + QLatin1Char('/');
        }
        items.insert(about, item);
        from = to;
    }
    return items;
}

QString aboutOf(const EngineSettings::Value &value) { return value.path + QLatin1Char('/') + value.name + QLatin1Char('/'); }

// What LibreOffice writes down by itself, which nobody chose.
bool isChosen(const QString &about)
{
    for (const char *own : {"/org.openoffice.Office.Histories", "/org.openoffice.Office.Views", "/org.openoffice.Office.Recovery", "/org.openoffice.Office.UI",
                            "/org.openoffice.Setup", "/org.openoffice.Office.Common/Misc", "/org.openoffice.Office.Common/Help", "/org.openoffice.Office.Accelerators",
                            "/org.openoffice.Office.Logging", "/org.openoffice.Office.ExtensionManager", "/org.openoffice.Office.Common/VCL"})
        if (about.startsWith(QLatin1String(own))) return false;
    return true;
}
}

EngineSettings::EngineSettings(QObject *parent)
    : QObject(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &EngineSettings::adopt);
}

QList<EngineSettings::Value> EngineSettings::values()
{
    const QSettings settings;
    const auto on = [&settings](const char *key) { return settings.value(QLatin1String(key), true).toBool() ? QStringLiteral("true") : QStringLiteral("false"); };
    const QString office = QStringLiteral("/org.openoffice.Office.");

    QString author = settings.value(QStringLiteral("General/author")).toString().trimmed();
    if (author.isEmpty()) author = SystemInfo::userName();
    QString initials = settings.value(QStringLiteral("General/initials")).toString().trimmed();
    if (initials.isEmpty()) initials = SystemInfo::initialsOf(author);
    const QString user = QStringLiteral("/org.openoffice.UserProfile/Data");
    QList<Value> list{
        {user, QStringLiteral("givenname"), author.section(QLatin1Char(' '), 0, -2), "string"},
        {user, QStringLiteral("sn"), author.section(QLatin1Char(' '), -1), "string"},
        {user, QStringLiteral("initials"), initials, "string"},
        {office + QStringLiteral("Linguistic/SpellChecking"), QStringLiteral("IsSpellAuto"), on("Editing/spelling"), "boolean"},
        {office + QStringLiteral("Writer/AutoFunction/Format/ByInput"), QStringLiteral("Enable"), on("Editing/autoFormat"), "boolean"},
        {office + QStringLiteral("Writer/AutoFunction/Completion"), QStringLiteral("Enable"), on("Editing/autocomplete"), "boolean"},
        {office + QStringLiteral("Calc/Input"), QStringLiteral("AutoInput"), on("Editing/autocomplete"), "boolean"},
    };
    const bool corrects = settings.value(QStringLiteral("Editing/autocorrect"), true).toBool();
    const QString chosen = settings.value(QStringLiteral("Editing/corrected")).toString();
    const QStringList corrected = (chosen.isEmpty() ? corrections() : chosen).split(QLatin1Char(' '));
    for (const char *name : {"UseReplacementTable", "CapitalAtStartSentence", "TwoCapitalsAtStart", "CorrectAccidentalCapsLock", "ReplaceDoubleQuote", "ReplaceSingleQuote", "ChangeAngleQuotes",
                             "ChangeDash", "ChangeOrdinalNumber", "AddNonBreakingSpace", "RemoveDoubleSpaces", "ChangeUnderlineWeight", "SetInetAttribute", "SetDOIAttribute"})
        list << Value{office + QStringLiteral("Common/AutoCorrect"), QLatin1String(name), corrects && corrected.contains(QLatin1String(name)) ? QStringLiteral("true") : QStringLiteral("false"), "boolean"};

    QString unit = settings.value(QStringLiteral("Editing/units")).toString();
    if (unit.isEmpty()) unit = QLocale().measurementSystem() == QLocale::MetricSystem ? QStringLiteral("cm") : QStringLiteral("in");
    const QString number = unit == QLatin1String("mm") ? QStringLiteral("1") : unit == QLatin1String("cm") ? QStringLiteral("2") : unit == QLatin1String("pt") ? QStringLiteral("6") : QStringLiteral("8");
    list << Value{office + QStringLiteral("Writer/Layout/Other"), QStringLiteral("MeasureUnit"), number, "int"};
    for (const char *kind : {"Calc", "Impress"})
        for (const char *name : {"Metric", "NonMetric"})
            list << Value{office + QLatin1String(kind) + QStringLiteral("/Layout/Other/MeasureUnit"), QLatin1String(name), number, "int"};

    const bool dark = settings.value(QStringLiteral("Appearance/darkPages")).toBool() && qGuiApp->palette().color(QPalette::Window).lightness() < 128;
    const QString appearance = office + QStringLiteral("Common/Appearance");
    list << Value{appearance, QStringLiteral("ApplicationAppearance"), dark ? QStringLiteral("2") : QStringLiteral("1"), "short"}
         << Value{appearance, QStringLiteral("UseOnlyWhiteDocBackground"), dark ? QStringLiteral("false") : QStringLiteral("true"), "boolean"}
         // After the two, as it is this one that has the document drawn again.
         << Value{office + QStringLiteral("UI/ColorScheme"), QStringLiteral("CurrentColorScheme"), dark ? QStringLiteral("COLOR_SCHEME_LIBREOFFICE_DARK") : QStringLiteral("COLOR_SCHEME_LIBREOFFICE_LIGHT"), "string"};

    // Empty follows the system's.
    list << Value{office + QStringLiteral("Linguistic/General"), QStringLiteral("DefaultLocale"), settings.value(QStringLiteral("Editing/language")).toString(), "string"};
    return list;
}

void EngineSettings::write(const QString &profile)
{
    QFile registry(profile + QStringLiteral("/user/registrymodifications.xcu"));
    if (!registry.open(QIODevice::WriteOnly)) return;
    registry.write("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
                   "<oor:items xmlns:oor=\"http://openoffice.org/2001/registry\" xmlns:xs=\"http://www.w3.org/2001/XMLSchema\" "
                   "xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\">\n");
    const auto item = [&registry](const QString &path, const QString &name, const QString &value) {
        registry.write(QStringLiteral("<item oor:path=\"%1\"><prop oor:name=\"%2\" oor:op=\"fuse\"><value>%3</value></prop></item>\n").arg(path, name, value.toHtmlEscaped()).toUtf8());
    };
    // The window keeps the autosave and the recent files, and shows no first-start advice.
    const QString office = QStringLiteral("/org.openoffice.Office.");
    item(office + QStringLiteral("Recovery/AutoSave"), QStringLiteral("Enabled"), QStringLiteral("false"));
    item(office + QStringLiteral("Common/Misc"), QStringLiteral("FirstRun"), QStringLiteral("false"));
    item(office + QStringLiteral("Common/Misc"), QStringLiteral("ShowTipOfTheDay"), QStringLiteral("false"));
    item(office + QStringLiteral("Common/Save/Document"), QStringLiteral("WarnAlienFormat"), QStringLiteral("false"));
    // Which sheets are written is asked before.
    item(office + QStringLiteral("Calc/Input"), QStringLiteral("WarnActiveSheet"), QStringLiteral("false"));
    // The band around a text being written in, as faint as it can be: the slide's picture has it too.
    item(office + QStringLiteral("Common/Drawinglayer"), QStringLiteral("TransparentSelectionPercent"), QStringLiteral("90"));
    item(QStringLiteral("/org.openoffice.Setup/Office"), QStringLiteral("ooSetupInstCompleted"), QStringLiteral("true"));
    for (const Value &value : values()) item(value.path, value.name, value.value);
    for (const QByteArray &changed : itemsOf(read(adoptedFile()))) registry.write(changed + '\n');
    // Beside the profile too, to know at its end whether they changed in it.
    const QByteArray colors = read(colorsFile());
    registry.write(colors);
    if (QFile started(profile + QStringLiteral("/colors.xcu")); started.open(QIODevice::WriteOnly)) started.write(colors);
    registry.write("</oor:items>\n");
}

void EngineSettings::keepColors(const QString &profile)
{
    const auto colorsIn = [&profile](const char *name) {
        QByteArrayList lines;
        for (const QByteArray &line : read(profile + QLatin1String(name)).split('\n'))
            if (line.contains("oor:path=\"/org.openoffice.Office.Common/UserColors\"")) lines << line + '\n';
        std::sort(lines.begin(), lines.end());
        return lines.join();
    };
    const QByteArray now = colorsIn("/user/registrymodifications.xcu");
    if (now.isEmpty() || now == colorsIn("/colors.xcu")) return;
    QSaveFile file(colorsFile());
    if (file.open(QIODevice::WriteOnly) && file.write(now) == now.size()) file.commit();
}

void EngineSettings::apply(OfficeDocument *document)
{
    if (!document || document->status() != OfficeDocument::Ready) return;
    QVariantList list;
    for (const Value &value : values()) {
        // The colors of a sheet are its editor's.
        if (document->kind() == OfficeDocument::Spreadsheet && (value.path.endsWith(QLatin1String("/Appearance")) || value.path.endsWith(QLatin1String("/ColorScheme")))) continue;
        list << QVariantMap{{QStringLiteral("path"), value.path}, {QStringLiteral("name"), value.name}, {QStringLiteral("value"), value.value}, {QStringLiteral("type"), QLatin1String(value.type)}};
    }
    auto *catalog = qmlEngine(this)->singletonInstance<CommandCatalog *>("Office", "CommandCatalog");
    document->callScript(QStringLiteral("settings.apply"), {{QStringLiteral("values"), list}, {QStringLiteral("keys"), catalog->keyChanges(document->kind())}}, {});
    catalog->check(document);
}

void EngineSettings::openOptions(OfficeDocument *document)
{
    if (!document) return;
    if (!m_watcher.directories().isEmpty()) m_watcher.removePaths(m_watcher.directories());
    const QString folder = document->profile() + QStringLiteral("/user");
    m_registry = folder + QStringLiteral("/registrymodifications.xcu");
    m_before = itemsOf(read(m_registry));
    m_watcher.addPath(folder);
    document->run(QStringLiteral("OptionsTreeDialog"));
}

void EngineSettings::adopt()
{
    const auto now = itemsOf(read(m_registry));
    if (now.isEmpty()) return;
    auto kept = itemsOf(read(adoptedFile()));
    // The Settings window has its own word for these.
    QStringList ours;
    for (const Value &value : values()) ours << aboutOf(value);
    bool changed = false;
    for (auto it = now.cbegin(); it != now.cend(); ++it) {
        if (m_before.value(it.key()) == it.value() || kept.value(it.key()) == it.value() || !isChosen(it.key()) || ours.contains(it.key())) continue;
        kept.insert(it.key(), it.value());
        changed = true;
    }
    if (!changed) return;
    QSaveFile file(adoptedFile());
    if (!file.open(QIODevice::WriteOnly)) return;
    file.write("<items>\n");
    for (const QByteArray &item : std::as_const(kept)) file.write(item + '\n');
    file.write("</items>\n");
    file.commit();
    EngineProcess::renewSpare();
    Q_EMIT adoptedChanged();
}

bool EngineSettings::adopted() const { return QFile::exists(adoptedFile()); }

void EngineSettings::forgetAdopted()
{
    QFile::remove(adoptedFile());
    EngineProcess::renewSpare();
    Q_EMIT adoptedChanged();
}

QString EngineSettings::corrections()
{
    return QStringLiteral("UseReplacementTable CapitalAtStartSentence TwoCapitalsAtStart CorrectAccidentalCapsLock ReplaceDoubleQuote ReplaceSingleQuote ChangeAngleQuotes ChangeDash "
                          "ChangeOrdinalNumber SetInetAttribute SetDOIAttribute AddNonBreakingSpace");
}

QVariantList EngineSettings::languages()
{
    QVariantList list;
    for (const QString &code : Profile::spellingLanguages()) {
        if (QLocale(code).language() == QLocale::C) continue;
        list << QVariantMap{{QStringLiteral("id"), QString(code).replace(QLatin1Char('_'), QLatin1Char('-'))}, {QStringLiteral("text"), Languages::name(code)}};
    }
    std::sort(list.begin(), list.end(), [](const QVariant &a, const QVariant &b) { return a.toMap().value(QStringLiteral("text")).toString().localeAwareCompare(b.toMap().value(QStringLiteral("text")).toString()) < 0; });
    return list;
}

// A .dic of LibreOffice's: four lines about it, then a word a line.
QStringList EngineSettings::ownWords()
{
    const QStringList lines = QString::fromUtf8(read(wordsFile())).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    QStringList words = lines.mid(lines.indexOf(QLatin1String("---")) + 1);
    std::sort(words.begin(), words.end(), QCollator());
    return words;
}

void EngineSettings::setOwnWords(const QStringList &words)
{
    QDir().mkpath(QFileInfo(wordsFile()).path());
    QSaveFile file(wordsFile());
    if (!file.open(QIODevice::WriteOnly)) return;
    file.write("OOoUserDict1\nlang: <none>\ntype: positive\n---\n");
    for (const QString &word : words) file.write(word.toUtf8() + '\n');
    file.commit();
    EngineProcess::renewSpare();
}

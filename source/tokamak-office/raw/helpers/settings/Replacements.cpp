// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Replacements.h"
#include "Languages.h"
#include "engine/EngineProcess.h"

#include <KLocalizedString>
#include <KZip>

#include <QCollator>
#include <QDir>
#include <QLocale>
#include <QSet>
#include <QStandardPaths>
#include <QXmlStreamReader>

#include <algorithm>

namespace
{
const QString Everywhere = QStringLiteral("und");
const QString List = QStringLiteral("DocumentList.xml");
const QString Names = QStringLiteral("http://openoffice.org/2001/block-list");

QString keptFolder() { return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/autocorr/"); }
QString libreOfficesFolder() { return EngineProcess::libreOfficePath() + QStringLiteral("/../share/autocorr/"); }
QString fileOf(const QString &language) { return QStringLiteral("acor_%1.dat").arg(language); }
QString keptFile(const QString &language) { return keptFolder() + fileOf(language); }

QCollator &order()
{
    static QCollator collator;
    return collator;
}

// Everything in one of the files, by name.
QHash<QString, QByteArray> filesIn(const QString &path)
{
    QHash<QString, QByteArray> files;
    KZip zip(path);
    if (!zip.open(QIODevice::ReadOnly)) return files;
    const auto take = [&files](const KArchiveDirectory *folder, const QString &under, const auto &take) -> void {
        const QStringList names = folder->entries();
        for (const QString &name : names) {
            const KArchiveEntry *entry = folder->entry(name);
            if (entry->isDirectory()) take(static_cast<const KArchiveDirectory *>(entry), under + name + QLatin1Char('/'), take);
            else files.insert(under + name, static_cast<const KArchiveFile *>(entry)->data());
        }
    };
    take(zip.directory(), QString(), take);
    return files;
}
}

Replacements::Replacements(QObject *parent)
    : QAbstractListModel(parent)
{
}

QVariantList Replacements::languages()
{
    QSet<QString> tags;
    for (const QString &folder : {keptFolder(), libreOfficesFolder()})
        for (const QString &file : QDir(folder).entryList({fileOf(QStringLiteral("*"))}, QDir::Files)) tags.insert(file.mid(5).chopped(4));
    tags.remove(Everywhere);
    QVariantList list;
    for (const QString &tag : std::as_const(tags))
        if (QLocale(tag).language() != QLocale::C) list << QVariantMap{{QStringLiteral("id"), tag}, {QStringLiteral("text"), Languages::name(tag)}};
    std::sort(list.begin(), list.end(), [](const QVariant &a, const QVariant &b) { return order().compare(a.toMap().value(QStringLiteral("text")).toString(), b.toMap().value(QStringLiteral("text")).toString()) < 0; });
    list.prepend(QVariantMap{{QStringLiteral("id"), Everywhere}, {QStringLiteral("text"), i18nc("what is corrected in", "Any language")}});
    return list;
}

void Replacements::setLanguage(const QString &language)
{
    if (language == m_language) return;
    m_language = language;
    load();
    Q_EMIT languageChanged();
}

void Replacements::setSearch(const QString &search)
{
    if (search == m_search) return;
    m_search = search;
    show();
    Q_EMIT searchChanged();
}

bool Replacements::changed() const { return QFile::exists(keptFile(m_language)); }

void Replacements::load()
{
    m_all.clear();
    const QString kept = keptFile(m_language);
    QXmlStreamReader xml(filesIn(QFile::exists(kept) ? kept : libreOfficesFolder() + fileOf(m_language)).value(List));
    while (!xml.atEnd()) {
        if (xml.readNext() != QXmlStreamReader::StartElement || xml.name() != QLatin1String("block")) continue;
        const auto told = [&xml](const char *name) { return xml.attributes().value(Names, QLatin1String(name)).toString(); };
        m_all << Entry{told("abbreviated-name"), told("name")};
    }
    std::sort(m_all.begin(), m_all.end(), [](const Entry &a, const Entry &b) { return order().compare(a.typed, b.typed) < 0; });
    show();
}

void Replacements::write()
{
    // What else is in there, as the exceptions, stays as it was.
    const QString kept = keptFile(m_language);
    QHash<QString, QByteArray> files = filesIn(QFile::exists(kept) ? kept : libreOfficesFolder() + fileOf(m_language));
    QByteArray list;
    QXmlStreamWriter xml(&list);
    xml.writeStartDocument();
    xml.writeNamespace(Names, QStringLiteral("block-list"));
    xml.writeStartElement(Names, QStringLiteral("block-list"));
    for (const Entry &entry : std::as_const(m_all)) {
        xml.writeEmptyElement(Names, QStringLiteral("block"));
        xml.writeAttribute(Names, QStringLiteral("abbreviated-name"), entry.typed);
        xml.writeAttribute(Names, QStringLiteral("name"), entry.replacement);
    }
    xml.writeEndDocument();
    files.insert(List, list);
    files.remove(QStringLiteral("mimetype"));
    QByteArray &manifest = files[QStringLiteral("META-INF/manifest.xml")];
    if (manifest.isEmpty())
        manifest = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<manifest:manifest xmlns:manifest=\"urn:oasis:names:tc:opendocument:xmlns:manifest:1.0\">"
                   "<manifest:file-entry manifest:media-type=\"\" manifest:full-path=\"/\"/>"
                   "<manifest:file-entry manifest:media-type=\"text/xml\" manifest:full-path=\"DocumentList.xml\"/></manifest:manifest>";

    QDir().mkpath(keptFolder());
    KZip zip(kept);
    if (!zip.open(QIODevice::WriteOnly)) return;
    for (auto it = files.cbegin(); it != files.cend(); ++it) zip.writeFile(it.key(), it.value());
    if (zip.close()) EngineProcess::renewSpare();
    Q_EMIT listChanged();
}

void Replacements::show()
{
    beginResetModel();
    m_shown.clear();
    for (const Entry &entry : std::as_const(m_all))
        if (m_search.isEmpty() || entry.typed.contains(m_search, Qt::CaseInsensitive) || entry.replacement.contains(m_search, Qt::CaseInsensitive)) m_shown << entry;
    endResetModel();
    Q_EMIT listChanged();
}

QList<Replacements::Entry>::iterator Replacements::find(const QString &typed)
{
    return std::find_if(m_all.begin(), m_all.end(), [&typed](const Entry &entry) { return entry.typed == typed; });
}

QString Replacements::of(const QString &typed) const
{
    const auto found = const_cast<Replacements *>(this)->find(typed);
    return found == m_all.end() ? QString() : found->replacement;
}

void Replacements::put(const QString &typed, const QString &replacement)
{
    if (typed.isEmpty() || replacement.isEmpty() || of(typed) == replacement) return;
    if (const auto found = find(typed); found != m_all.end()) m_all.erase(found);
    m_all.insert(std::lower_bound(m_all.begin(), m_all.end(), typed, [](const Entry &entry, const QString &text) { return order().compare(entry.typed, text) < 0; }), Entry{typed, replacement});
    show();
    write();
}

void Replacements::remove(const QString &typed)
{
    const auto found = find(typed);
    if (found == m_all.end()) return;
    m_all.erase(found);
    const int row = rowOf(typed);
    if (row >= 0) {
        beginRemoveRows({}, row, row);
        m_shown.removeAt(row);
        endRemoveRows();
    }
    write();
}

void Replacements::reset()
{
    QFile::remove(keptFile(m_language));
    EngineProcess::renewSpare();
    load();
}

int Replacements::rowOf(const QString &typed) const
{
    for (qsizetype i = 0; i < m_shown.size(); ++i)
        if (m_shown[i].typed == typed) return int(i);
    return -1;
}

int Replacements::rowCount(const QModelIndex &parent) const { return parent.isValid() ? 0 : int(m_shown.size()); }

QVariant Replacements::data(const QModelIndex &index, int role) const
{
    if (!index.isValid()) return {};
    const Entry &entry = m_shown[index.row()];
    return role == Replacement ? entry.replacement : entry.typed;
}

QHash<int, QByteArray> Replacements::roleNames() const { return {{Typed, "typed"}, {Replacement, "replacement"}}; }

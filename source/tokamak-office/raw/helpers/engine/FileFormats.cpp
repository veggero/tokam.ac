// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "FileFormats.h"

#include <KLazyLocalizedString>
#include <KLocalizedString>
#include <KUser>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QMimeDatabase>
#include <QSettings>
#include <QTimeZone>

namespace
{
struct Format {
    OfficeDocument::Kind kind;
    KLazyLocalizedString name;
    // The first is the one it is saved with.
    QStringList extensions;
    bool written;
};
const QList<Format> &formats()
{
    using D = OfficeDocument;
    static const QList<Format> list{
        {D::Text, kli18n("ODF Text Document"), {QStringLiteral("odt")}, true},
        {D::Text, kli18n("Word Document"), {QStringLiteral("docx"), QStringLiteral("docm")}, true},
        {D::Text, kli18n("Word 97–2003 Document"), {QStringLiteral("doc")}, true},
        {D::Text, kli18n("Rich Text"), {QStringLiteral("rtf")}, true},
        {D::Text, kli18n("ODF Text Template"), {QStringLiteral("ott")}, true},
        {D::Text, kli18n("Flat XML ODF Text"), {QStringLiteral("fodt")}, true},
        {D::Text, kli18n("Plain Text"), {QStringLiteral("txt")}, true},
        {D::Text, kli18n("Other Text Documents"), {QStringLiteral("dotx"), QStringLiteral("dot"), QStringLiteral("wpd"), QStringLiteral("wps"), QStringLiteral("abw"), QStringLiteral("pages"), QStringLiteral("html"), QStringLiteral("htm"), QStringLiteral("sxw")}, false},
        {D::Spreadsheet, kli18n("ODF Spreadsheet"), {QStringLiteral("ods")}, true},
        {D::Spreadsheet, kli18n("Excel Workbook"), {QStringLiteral("xlsx"), QStringLiteral("xlsm")}, true},
        {D::Spreadsheet, kli18n("Excel 97–2003 Workbook"), {QStringLiteral("xls")}, true},
        {D::Spreadsheet, kli18n("Comma-Separated Values"), {QStringLiteral("csv"), QStringLiteral("tsv")}, true},
        {D::Spreadsheet, kli18n("ODF Spreadsheet Template"), {QStringLiteral("ots")}, true},
        {D::Spreadsheet, kli18n("Flat XML ODF Spreadsheet"), {QStringLiteral("fods")}, true},
        {D::Spreadsheet, kli18n("Other Spreadsheets"), {QStringLiteral("xltx"), QStringLiteral("xlsb"), QStringLiteral("numbers"), QStringLiteral("dif"), QStringLiteral("dbf"), QStringLiteral("sxc")}, false},
        {D::Presentation, kli18n("ODF Presentation"), {QStringLiteral("odp")}, true},
        {D::Presentation, kli18n("PowerPoint Presentation"), {QStringLiteral("pptx"), QStringLiteral("pptm")}, true},
        {D::Presentation, kli18n("PowerPoint 97–2003 Presentation"), {QStringLiteral("ppt")}, true},
        {D::Presentation, kli18n("ODF Presentation Template"), {QStringLiteral("otp")}, true},
        {D::Presentation, kli18n("Flat XML ODF Presentation"), {QStringLiteral("fodp")}, true},
        {D::Presentation, kli18n("Other Presentations"), {QStringLiteral("ppsx"), QStringLiteral("pps"), QStringLiteral("potx"), QStringLiteral("key"), QStringLiteral("sxi")}, false},
    };
    return list;
}
QString extension(const QUrl &file) { return QFileInfo(file.path()).suffix().toLower(); }
QString patterns(const QStringList &extensions) { return QStringLiteral("*.") + extensions.join(QStringLiteral(" *.")); }
QString filter(const QString &name, const QStringList &extensions) { return QStringLiteral("%1 (%2)").arg(name, patterns(extensions)); }
}

QString FileFormats::loadOptions()
{
    return QStringLiteral("Language=%1,Timezone=%2").arg(QLocale::system().bcp47Name(), QString::fromUtf8(QTimeZone::systemTimeZoneId()));
}

QString FileFormats::renderOptions()
{
    const auto boolean = [](bool on) { return QJsonObject{{QStringLiteral("type"), QStringLiteral("boolean")}, {QStringLiteral("value"), on ? QStringLiteral("true") : QStringLiteral("false")}}; };
    const QSettings settings;
    QString author = settings.value(QStringLiteral("General/author")).toString();
    if (author.isEmpty()) author = KUser().property(KUser::FullName).toString();
    if (author.isEmpty()) author = KUser().loginName();
    const QJsonObject options{
        {QStringLiteral(".uno:HideWhitespace"), boolean(false)},
        {QStringLiteral(".uno:ShowBorderShadow"), boolean(false)},
        {QStringLiteral(".uno:SpellOnline"), boolean(settings.value(QStringLiteral("Editing/spelling"), true).toBool())},
        {QStringLiteral(".uno:Author"), QJsonObject{{QStringLiteral("type"), QStringLiteral("string")}, {QStringLiteral("value"), author}}},
    };
    return QString::fromUtf8(QJsonDocument(options).toJson(QJsonDocument::Compact));
}

QString FileFormats::formatFor(const QUrl &file, OfficeDocument::Kind kind)
{
    const QString suffix = extension(file);
    return suffix.isEmpty() ? ownExtension(kind) : suffix;
}

OfficeDocument::Kind FileFormats::kindOf(const QUrl &file)
{
    const QString suffix = extension(file);
    for (const Format &format : formats())
        if (format.extensions.contains(suffix)) return format.kind;
    return OfficeDocument::None;
}

QStringList FileFormats::openFilters()
{
    QStringList all, texts, sheets, slides;
    for (const Format &format : formats()) {
        all << format.extensions;
        (format.kind == OfficeDocument::Text ? texts : format.kind == OfficeDocument::Spreadsheet ? sheets : slides) << format.extensions;
    }
    return {filter(i18n("All Documents"), all), filter(i18n("Text Documents"), texts), filter(i18n("Spreadsheets"), sheets),
            filter(i18n("Presentations"), slides), i18n("All Files") + QStringLiteral(" (*)")};
}

QStringList FileFormats::saveFilters(OfficeDocument::Kind kind)
{
    QStringList filters;
    for (const Format &format : formats())
        if (format.kind == kind && format.written) filters << filter(format.name.toString(), {format.extensions.first()});
    return filters;
}

QString FileFormats::extensionOf(const QString &filter)
{
    const qsizetype dot = filter.lastIndexOf(QLatin1String("*."));
    return dot < 0 ? QString() : filter.mid(dot + 2).remove(QLatin1Char(')'));
}

QString FileFormats::ownExtension(OfficeDocument::Kind kind)
{
    return kind == OfficeDocument::Spreadsheet ? QStringLiteral("ods") : kind == OfficeDocument::Presentation ? QStringLiteral("odp") : QStringLiteral("odt");
}

bool FileFormats::takesPassword(const QString &format)
{
    static const QStringList formats{QStringLiteral("odt"), QStringLiteral("ods"), QStringLiteral("odp"), QStringLiteral("ott"), QStringLiteral("ots"), QStringLiteral("otp"), QStringLiteral("odg"),
                                     QStringLiteral("docx"), QStringLiteral("xlsx"), QStringLiteral("pptx"), QStringLiteral("doc"), QStringLiteral("xls")};
    return formats.contains(format);
}

bool FileFormats::isForeign(const QUrl &file)
{
    static const QStringList odf{QStringLiteral("odt"), QStringLiteral("ods"), QStringLiteral("odp"), QStringLiteral("ott"), QStringLiteral("ots"),
                                 QStringLiteral("otp"), QStringLiteral("fodt"), QStringLiteral("fods"), QStringLiteral("fodp"), QString()};
    return !odf.contains(extension(file));
}

QString FileFormats::kindName(OfficeDocument::Kind kind)
{
    return kind == OfficeDocument::Text ? i18n("Writer") : kind == OfficeDocument::Spreadsheet ? i18n("Calc") : kind == OfficeDocument::Presentation ? i18n("Impress") : QString();
}

QString FileFormats::typeName(OfficeDocument::Kind kind)
{
    return kind == OfficeDocument::Text ? i18n("Text Document") : kind == OfficeDocument::Spreadsheet ? i18n("Spreadsheet")
         : kind == OfficeDocument::Presentation ? i18n("Presentation") : i18n("Drawing");
}

QString FileFormats::formatName(const QString &extension)
{
    for (const Format &format : formats())
        if (format.extensions.contains(extension.toLower())) return format.name.toString();
    return extension.toUpper();
}

QString FileFormats::iconName(OfficeDocument::Kind kind)
{
    return kind == OfficeDocument::Text ? QStringLiteral("x-office-document") : kind == OfficeDocument::Spreadsheet ? QStringLiteral("x-office-spreadsheet")
         : kind == OfficeDocument::Presentation ? QStringLiteral("x-office-presentation") : QStringLiteral("love.nicco.tokamakoffice");
}

QString FileFormats::mimeType(OfficeDocument::Kind kind)
{
    return QMimeDatabase().mimeTypeForFile(QStringLiteral("a.") + ownExtension(kind), QMimeDatabase::MatchExtension).name();
}

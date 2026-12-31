// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "app/DocumentPictures.h"
#include "engine/EngineProcess.h"
#include "shell/Instance.h"
#include "shell/LiveViews.h"

#include <KLocalizedQmlContext>
#include <KLocalizedString>

#include <QApplication>
#include <QCommandLineParser>
#include <QFileInfo>
#include <QIcon>
#include <QPalette>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <QtQml/qqmlextensionplugin.h>
#ifdef HAVE_KDE_STYLE_FALLBACK
#include <KIconLoader>
#include <KIconTheme>
#include <KStyleManager>
#include <private/qguiapplication_p.h>
#include <qpa/qplatformtheme.h>
#include <QStyleHints>
#endif

Q_IMPORT_QML_PLUGIN(OfficePlugin)

#ifdef HAVE_KDE_STYLE_FALLBACK
// Under Plasma the KDE platform theme hands the application the colour scheme
// the desktop uses. As KColorSchemeManager tells it: the "kde" theme, or the
// portal's in a Flatpak on Plasma.
static bool plasmaPicksColors()
{
    const QPlatformTheme *theme = QGuiApplicationPrivate::platformTheme();
    if (!theme) return false;
    if (theme->name() == QLatin1String("kde")) return true;
    return qgetenv("XDG_CURRENT_DESKTOP") == QByteArrayLiteral("KDE") && theme->name() == QLatin1String("xdgdesktopportal");
}

// Whether the desktop asks for dark windows: its stated preference (a GTK
// theme, the portal's colour-scheme), or else whether its palette is dark.
// Read before any palette of ours replaces the system's.
static bool systemPrefersDark()
{
    switch (QGuiApplication::styleHints()->colorScheme()) {
    case Qt::ColorScheme::Dark: return true;
    case Qt::ColorScheme::Light: return false;
    default: break;
    }
    const QPalette palette = QGuiApplication::palette();
    return palette.color(QPalette::WindowText).lightness() > palette.color(QPalette::Window).lightness();
}
#endif

// A colour scheme chosen in Settings › Appearance, else `systemScheme`.
// Kirigami reads the file through KDE_COLOR_SCHEME_PATH, the widget style
// through the application palette built from it here.
static void applyColorScheme(QApplication &app, const QString &systemScheme)
{
    const QSettings settings(QStringLiteral("nicco.love"), QStringLiteral("tokamakoffice"));
    QString id = settings.value(QStringLiteral("Appearance/colorScheme")).toString();
    if (id.isEmpty()) id = systemScheme;
    if (id.isEmpty()) return;
    const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("color-schemes/%1.colors").arg(id));
    if (path.isEmpty()) return;
    app.setProperty("KDE_COLOR_SCHEME_PATH", path);

    const QSettings scheme(path, QSettings::IniFormat);
    auto color = [&](const char *set, const char *key) {
        const QStringList rgb = scheme.value(QStringLiteral("Colors:%1/%2").arg(QLatin1String(set), QLatin1String(key))).toStringList();
        return rgb.size() >= 3 ? QColor(rgb[0].toInt(), rgb[1].toInt(), rgb[2].toInt()) : QColor();
    };
    QPalette palette = app.palette();
    const auto set = [&](QPalette::ColorRole role, const QColor &c) { if (c.isValid()) palette.setColor(role, c); };
    set(QPalette::Window, color("Window", "BackgroundNormal"));
    set(QPalette::WindowText, color("Window", "ForegroundNormal"));
    set(QPalette::Base, color("View", "BackgroundNormal"));
    set(QPalette::AlternateBase, color("View", "BackgroundAlternate"));
    set(QPalette::Text, color("View", "ForegroundNormal"));
    set(QPalette::Button, color("Button", "BackgroundNormal"));
    set(QPalette::ButtonText, color("Button", "ForegroundNormal"));
    set(QPalette::Highlight, color("Selection", "BackgroundNormal"));
    set(QPalette::HighlightedText, color("Selection", "ForegroundNormal"));
    set(QPalette::ToolTipBase, color("Tooltip", "BackgroundNormal"));
    set(QPalette::ToolTipText, color("Tooltip", "ForegroundNormal"));
    set(QPalette::Link, color("View", "ForegroundLink"));
    set(QPalette::PlaceholderText, color("View", "ForegroundInactive"));
    const QColor window = palette.color(QPalette::Window), text = palette.color(QPalette::WindowText);
    set(QPalette::Light, window.lighter(125));
    set(QPalette::Mid, QColor::fromRgbF(0.7 * window.redF() + 0.3 * text.redF(), 0.7 * window.greenF() + 0.3 * text.greenF(),
                                        0.7 * window.blueF() + 0.3 * text.blueF()));
    set(QPalette::Dark, window.darker(140));
    app.setPalette(palette);
}

// org.kde.desktop draws the controls the way KDE applications look, through
// the widget style. It comes with qqc2-desktop-style, which a system outside
// Plasma may not have, and without it the window would not load at all:
// there Fusion, which Qt always has.
// `picked` is what Plasma chose, for its widget style: org.kde.union with Union's, for one.
static QString controlsStyle(const QQmlEngine &engine, const QString &picked)
{
    if (picked.startsWith(QLatin1String("org.kde."))) return picked;
    for (const QString &path : engine.importPathList()) {
        if (QFileInfo::exists(path + QLatin1String("/org/kde/desktop/qmldir")))
            return QStringLiteral("org.kde.desktop");
    }
    qWarning("org.kde.desktop (qqc2-desktop-style) is not installed: drawing the controls in Fusion");
    return QStringLiteral("Fusion");
}

// A hint can be a window of its own, and Qt gives it the focus there: as it shuts, the
// page would take the focus from a field of the header that is being written in.
class HintFocus : public QObject
{
    bool eventFilter(QObject *watched, QEvent *event) override
    {
        const auto *window = event->type() == QEvent::Show ? qobject_cast<QQuickWindow *>(watched) : nullptr;
        if (window && window->type() == Qt::ToolTip)
            for (QQuickItem *item : window->contentItem()->childItems()) item->setFocus(false);
        return false;
    }
};

int main(int argc, char *argv[])
{
#ifdef HAVE_KDE_STYLE_FALLBACK
    KIconTheme::initTheme();
#endif
    QApplication app(argc, argv);
#ifdef HAVE_KDE_STYLE_FALLBACK
    const bool prefersDark = systemPrefersDark();
    KStyleManager::initStyle();
    KIconLoader::global()->addAppDir(QStringLiteral("tokamakoffice"), QStringLiteral(":/icons/"));
#endif
    app.setOrganizationName(QStringLiteral("nicco.love"));
    app.setOrganizationDomain(QStringLiteral("nicco.love"));
    app.setApplicationName(QStringLiteral("tokamakoffice"));
    app.setApplicationDisplayName(QStringLiteral("Tokamak Office"));
    app.setApplicationVersion(QStringLiteral(TOKAMAKOFFICE_VERSION));
    app.setDesktopFileName(QStringLiteral("love.nicco.tokamakoffice"));
    // Its own where the icon theme has none, before it is installed.
    QIcon own(QStringLiteral(":/qt/qml/Office/resources/tokamakoffice.svg"));
    for (const int size : {16, 22, 32}) own.addFile(QStringLiteral(":/qt/qml/Office/resources/tokamakoffice-%1.svg").arg(size), {size, size});
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("love.nicco.tokamakoffice"), own));
    KLocalizedString::setApplicationDomain("tokamakoffice");

    QCommandLineParser parser;
    parser.setApplicationDescription(i18n("Documents, spreadsheets and presentations"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addPositionalArgument(QStringLiteral("files"), i18n("Documents to open."), QStringLiteral("[files…]"));
    parser.addOption({QStringLiteral("writer"), i18n("Start a new text document.")});
    parser.addOption({QStringLiteral("calc"), i18n("Start a new spreadsheet.")});
    parser.addOption({QStringLiteral("impress"), i18n("Start a new presentation.")});
    parser.addOption({QStringLiteral("template"), i18n("Start a new document from a template."), i18n("file")});
    // What SystemInfo starts the application again with.
    QCommandLineOption reopen(QStringLiteral("reopen"));
    reopen.setFlags(QCommandLineOption::HiddenFromHelp);
    parser.addOption(reopen);
    parser.process(app);
    const auto fileOf = [](const QString &file) { return QUrl::fromUserInput(file, QDir::currentPath(), QUrl::AssumeLocalFile); };
    QList<QUrl> files;
    for (const QString &file : parser.positionalArguments()) files << fileOf(file);
    QVariantMap request{{QStringLiteral("files"), QVariant::fromValue(files)},
                        {QStringLiteral("kind"), parser.isSet(QStringLiteral("writer")) ? 0 : parser.isSet(QStringLiteral("calc")) ? 1 : parser.isSet(QStringLiteral("impress")) ? 2 : -1}};
    if (const QString from = parser.value(QStringLiteral("template")); !from.isEmpty()) request.insert(QStringLiteral("template"), fileOf(from));
    // One window has every document: a second start hands over what it was asked for.
    if (Instance::instance()->handOver(request)) return 0;

    // LibreOffice takes a moment to start: it does while the window is made.
    EngineProcess::prepare();

    HintFocus hints;
    app.installEventFilter(&hints);

    QQmlApplicationEngine engine;
    KLocalization::setupLocalizedContext(&engine);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(-1); }, Qt::QueuedConnection);

    // Always named here: left alone, Qt Quick Controls takes the widget style
    // (QT_STYLE_OVERRIDE, -style) before QT_QUICK_CONTROLS_STYLE, and a widget
    // style such as Breeze is no Controls style: the window would not load.
    const QString environmentStyle = qEnvironmentVariable("QT_QUICK_CONTROLS_STYLE");
    QQuickStyle::setStyle(environmentStyle.isEmpty() ? controlsStyle(engine, QQuickStyle::name()) : environmentStyle);

    QString systemScheme;
#ifdef HAVE_KDE_STYLE_FALLBACK
    if (!plasmaPicksColors() && QQuickStyle::name() == QLatin1String("org.kde.desktop"))
        systemScheme = prefersDark ? QStringLiteral("BreezeDark") : QStringLiteral("BreezeLight");
#endif
    applyColorScheme(app, systemScheme);

    LiveViews::use(engine);
    engine.addImageProvider(QStringLiteral("documents"), new DocumentPictures);
    engine.setInitialProperties({{QStringLiteral("request"), request}, {QStringLiteral("reopen"), parser.isSet(reopen)}});
    engine.loadFromModule("Office", "Main");
    return app.exec();
}

// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// A picture of a piece of the application by itself, on a stage (tools/stage.sh env):
//   look FILE.qml PICTURE.png [MILLISECONDS…]
// With more than one wait there is a picture after each, PICTURE-1.png, PICTURE-2.png…
#include <KLocalizedQmlContext>

#include <QApplication>
#include <QFileInfo>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickView>
#include <QTest>
#include <QtQml/qqmlextensionplugin.h>

Q_IMPORT_QML_PLUGIN(OfficePlugin)

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));
    const QStringList given = app.arguments().mid(1);
    if (given.size() < 2) return 1;
    QQuickView view;
    KLocalization::setupLocalizedContext(view.engine());
    view.setSource(QUrl::fromLocalFile(QFileInfo(given[0]).absoluteFilePath()));
    if (view.status() != QQuickView::Ready) return 2;
    view.show();
    const QStringList waits = given.size() > 2 ? given.mid(2) : QStringList{QStringLiteral("700")};
    for (qsizetype i = 0; i < waits.size(); ++i) {
        QTest::qWait(waits[i].toInt());
        QString name = given[1];
        if (waits.size() > 1) name.insert(name.lastIndexOf(u'.'), u'-' + QString::number(i + 1));
        view.grabWindow().save(name);
    }
    return 0;
}

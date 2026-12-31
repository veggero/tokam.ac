// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QQmlAbstractUrlInterceptor>
#include <QQmlEngine>
#include <QUrl>

// The QML of a folder in place of the one compiled in, with TOKAMAKOFFICE_VIEWS: what is changed there is
// seen without compiling.
class LiveViews : public QQmlAbstractUrlInterceptor
{
public:
    static void use(QQmlEngine &engine)
    {
        const QString folder = qEnvironmentVariable("TOKAMAKOFFICE_VIEWS");
        if (folder.isEmpty()) return;
        static LiveViews views;
        views.m_folder = folder;
        engine.addUrlInterceptor(&views);
    }
    QUrl intercept(const QUrl &url, DataType) override
    {
        const QString path = url.path(), compiled = QStringLiteral("/qt/qml/Office/views/");
        return url.scheme() == QLatin1String("qrc") && path.startsWith(compiled) && path.endsWith(QLatin1String(".qml")) ? QUrl::fromLocalFile(m_folder + QLatin1Char('/') + path.mid(compiled.size())) : url;
    }

private:
    QString m_folder;
};

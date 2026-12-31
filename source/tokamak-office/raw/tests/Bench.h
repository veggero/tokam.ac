// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/EngineProcess.h"
#include "engine/OfficeDocument.h"
#include "view/LokKeys.h"

#include "Protocol.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeySequence>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>
#include <functional>
#include <memory>

// What the tests of a document need: one that is ready, typing in it, waiting for what it says.
namespace Bench
{
inline bool until(const std::function<bool()> &what, int milliseconds = 20000)
{
    return QTest::qWaitFor(what, milliseconds);
}

inline std::unique_ptr<OfficeDocument> document(OfficeDocument::Kind kind)
{
    auto document = std::make_unique<OfficeDocument>();
    document->create(kind);
    if (!until([&] { return document->status() == OfficeDocument::Ready; })) return {};
    return document;
}

inline void type(OfficeDocument &document, const QString &text)
{
    document.send({Protocol::TextInput, 0, 0, text});
    document.send({Protocol::TextInput, 0, 2, text});
}

inline void press(OfficeDocument &document, const QString &keys)
{
    const QKeyCombination key = QKeySequence(keys)[0];
    const int code = LokKeys::key(key.key()) | LokKeys::modifiers(key.keyboardModifiers());
    const int character = key.key() == Qt::Key_Tab ? 9 : key.key() == Qt::Key_Return ? 13 : 0;
    for (const int type : {0, 1}) document.send({Protocol::Key, 0, type, character, code});
}

// Runs what asks LibreOffice something and gives its answer; the id is put in by itself.
inline QCborValue ask(OfficeDocument &document, const QCborArray &message)
{
    QCborValue answer;
    bool come = false;
    document.ask(message, [&](const QCborValue &value) { answer = value; come = true; });
    until([&] { return come; });
    return answer;
}

// The answer of a function of engine/scripts/, or nothing with `error` told.
inline QJsonValue script(OfficeDocument &document, const char *name, const QJsonObject &arguments = {})
{
    const QCborArray answer = ask(document, {Protocol::CallScript, QLatin1String(name), QString::fromUtf8(QJsonDocument(arguments).toJson(QJsonDocument::Compact))}).toArray();
    if (!answer.at(1).toString().isEmpty()) qWarning("%s: %s", name, qPrintable(answer.at(1).toString()));
    return QJsonDocument::fromJson("[" + answer.at(0).toString().toUtf8() + "]").array().at(0);
}
}

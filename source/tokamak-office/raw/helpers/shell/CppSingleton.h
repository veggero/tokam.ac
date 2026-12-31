// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QCoreApplication>
#include <QJSEngine>

// What a QML singleton's create() hands every engine: T's one instance(),
// owned by C++, so that no engine deletes it as it goes.
template<typename T> T *cppSingleton() {
    T *one = T::instance();
    QJSEngine::setObjectOwnership(one, QJSEngine::CppOwnership);
    return one;
}

// The one object an instance() makes with `make`, on its first call, never
// deleted: each instance() hands a lambda of its own, so each keeps its own.
// One first asked for on a worker thread still lives on the main thread,
// where its timers run and every engine reads it.
template<typename Make> auto appSingleton(Make make) {
    static const auto one = [&] {
        auto *made = make();
        if (QCoreApplication::instance()) made->moveToThread(QCoreApplication::instance()->thread());
        return made;
    }();
    return one;
}

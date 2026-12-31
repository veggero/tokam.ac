// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QByteArray>

#include <dlfcn.h>

// A function of LibreOffice's own that LibreOfficeKit has no word for, by the name its compiler gave it: it is in
// this very process, in one library or in `part`, as it was built. Null where it has none of that name.
template<typename Function> Function officeFunction(const QByteArray &install, const char *part, const char *name)
{
    for (const QByteArray &file : {QByteArrayLiteral("/libmergedlo.so"), QByteArray("/") + part})
        if (void *library = dlopen((install + file).constData(), RTLD_NOLOAD | RTLD_LAZY))
            if (void *found = dlsym(library, name)) return reinterpret_cast<Function>(found);
    return nullptr;
}

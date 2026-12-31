// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QTemporaryDir>
#include <memory>

// A folder in the cache for files of a moment, gone with its owner. Those of an
// application that ended badly go when the next one makes its first.
std::unique_ptr<QTemporaryDir> asideFolder();

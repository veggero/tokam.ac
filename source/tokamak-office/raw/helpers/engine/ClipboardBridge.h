// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QString>
#include <functional>

class OfficeDocument;
class QMimeData;

// Between LibreOffice's clipboard, one for each document, and the desktop's.
namespace ClipboardBridge
{
void copy(OfficeDocument *document);
void selectedText(OfficeDocument *document, std::function<void(const QString &)> done);
void paste(OfficeDocument *document, bool asText);
// The same for what is dropped; false when there is nothing in it LibreOffice takes.
bool insert(OfficeDocument *document, const QMimeData *data, bool asText = false);
}

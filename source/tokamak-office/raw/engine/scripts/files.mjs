// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import { asList, document, struct, typed } from "uno.mjs"

const filters = { csv: "Text - txt - csv (StarCalc)", docx: "Office Open XML Text", xlsx: "Calc Office Open XML", pptx: "Impress MS PowerPoint 2007 XML" }

// What LibreOfficeKit writes wrongly: it spoils a line of options with something empty in it, and leaves
// the password out of Office's formats. The document is the file's from now on when `own`.
// Answers what went wrong, or nothing.
export function store({ file, format, options, password, own }) {
    const how = { FilterName: filters[format], FilterOptions: options, Overwrite: true }
    if (password) how.EncryptionData = typed("[]com.sun.star.beans.NamedValue",
        [struct("beans.NamedValue", { Name: "OOXPassword", Value: password }), struct("beans.NamedValue", { Name: "CryptoType", Value: "Standard" })])
    try { own ? document().storeAsURL(file, asList(how)) : document().storeToURL(file, asList(how)) }
    catch (error) { return String(error.message || error) }
    return ""
}

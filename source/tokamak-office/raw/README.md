# Tokamak Office

Text documents, spreadsheets and presentations in one Kirigami application, with LibreOffice as the
engine behind it. `DESIGN.md` says how it is made.

## Building

It needs a C++17 compiler, CMake 3.21, and:

- Qt 6.10 with its private headers: Base, Declarative, Svg, and Pdf (from Qt WebEngine)
- KDE Frameworks 6: Archive, CoreAddons, I18n, GuiAddons, KIO, WindowSystem, IconThemes, ConfigWidgets
- LibreOffice 26.2 with its SDK and the LibreOfficeKit headers

On Ubuntu:

    sudo apt install cmake ninja-build g++ qt6-base-dev qt6-base-private-dev qt6-declarative-dev \
        qt6-declarative-private-dev qt6-svg-dev qt6-pdf-dev libkf6archive-dev libkf6coreaddons-dev \
        libkf6i18n-dev libkf6guiaddons-dev libkf6kio-dev libkf6windowsystem-dev libkf6iconthemes-dev \
        libkf6configwidgets-dev libreoffice-dev libreofficekit-dev

Then:

    cmake -S . -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr
    ninja -C build
    sudo ninja -C build install

`build/bin/tokamak-office` also runs without being installed. Where LibreOffice is in a folder of its
own, name it with `-DLIBREOFFICE_PROGRAM_DIR=/opt/libreoffice26.2/program`.

## Running

It needs LibreOffice's Writer, Calc and Impress, and these QML modules: Kirigami, Kirigami Addons,
qqc2-desktop-style, QtQuick.Pdf.

    sudo apt install libreoffice-writer libreoffice-calc libreoffice-impress qml6-module-org-kde-kirigami \
        qml6-module-org-kde-kirigamiaddons-formcard qml6-module-org-kde-kirigamiaddons-components \
        qml6-module-org-kde-desktop qml6-module-qtquick-pdf qml6-module-qtquick-dialogs

Three more are used when they are there: `cups-client` prints, `poppler-utils` draws pages as SVG, and
`qml6-module-org-kde-purpose` shares documents.

    tokamak-office                       the welcome screen
    tokamak-office report.odt            opens files, in the window already open if there is one
    tokamak-office --writer              a new text document; --calc and --impress for the others
    tokamak-office --template FILE       a new document from a template

## Tests

    ctest --test-dir build --output-on-failure

## Templates

The templates in `packaging/templates/` are made by `make.py` there, which draws their pages too with
`--pictures FOLDER`. The build only copies them.

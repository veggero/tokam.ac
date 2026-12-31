# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: BSD-2-Clause

cmake_minimum_required(VERSION 3.16)

project(tokamak-theme VERSION 6.8.80 LANGUAGES NONE)

set(KF6_MIN_VERSION "6.30.0")

find_package(ECM ${KF6_MIN_VERSION} REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(FeatureSummary)
include(KDEInstallDirs)

find_package(KF6Package ${KF6_MIN_VERSION} REQUIRED)

install(DIRECTORY icons/ DESTINATION ${KDE_INSTALL_ICONDIR}/tokamak)
install(DIRECTORY syntax-highlighting/ DESTINATION ${KDE_INSTALL_DATADIR}/org.kde.syntax-highlighting/themes)
install(DIRECTORY color-schemes/ DESTINATION ${KDE_INSTALL_DATADIR}/color-schemes)
install(DIRECTORY wallpapers/ DESTINATION ${KDE_INSTALL_WALLPAPERDIR})
install(DIRECTORY fonts/ DESTINATION ${KDE_INSTALL_DATADIR}/fonts/tokamak)

kpackage_install_package(look-and-feel/org.kde.tokamak org.kde.tokamak.desktop look-and-feel plasma)
kpackage_install_package(look-and-feel/org.kde.tokamakdark org.kde.tokamakdark.desktop look-and-feel plasma)

include(CTest)
if(BUILD_TESTING)
    # Needs plasma-apply-colorscheme of plasma-workspace, and a bus of its own to tell nobody about the changes
    add_test(NAME readability COMMAND dbus-run-session python3 ${CMAKE_CURRENT_SOURCE_DIR}/tests/readability.py ${CMAKE_CURRENT_SOURCE_DIR}/color-schemes)
endif()

feature_summary(WHAT ALL FATAL_ON_MISSING_REQUIRED_PACKAGES)

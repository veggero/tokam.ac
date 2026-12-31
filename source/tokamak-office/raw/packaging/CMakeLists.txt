# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later

# What the system knows the application by.
install(FILES love.nicco.tokamakoffice.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES love.nicco.tokamakoffice.metainfo.xml DESTINATION ${CMAKE_INSTALL_DATADIR}/metainfo)
set(ICONS ${CMAKE_INSTALL_DATADIR}/icons/hicolor)
install(FILES ../resources/tokamakoffice.svg RENAME love.nicco.tokamakoffice.svg DESTINATION ${ICONS}/scalable/apps)
foreach(size 16 22 32)
    install(FILES ../resources/tokamakoffice-${size}.svg RENAME love.nicco.tokamakoffice.svg DESTINATION ${ICONS}/${size}x${size}/apps)
endforeach()

# Made by templates/make.py. Templates.cpp looks for them beside the application, also when it runs from the build folder.
file(GLOB TEMPLATES CONFIGURE_DEPENDS templates/*.ott templates/*.ots templates/*.otp)
foreach(template ${TEMPLATES})
    get_filename_component(name ${template} NAME)
    configure_file(${template} ${CMAKE_BINARY_DIR}/share/tokamakoffice/templates/${name} COPYONLY)
endforeach()
install(FILES ${TEMPLATES} DESTINATION ${CMAKE_INSTALL_DATADIR}/tokamakoffice/templates)

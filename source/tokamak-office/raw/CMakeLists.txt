# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later

cmake_minimum_required(VERSION 3.21)
project(TokamakOffice VERSION 0.0.1)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

include(GNUInstallDirs)

find_package(Qt6 REQUIRED COMPONENTS Core Gui GuiPrivate Network Qml QmlPrivate Quick QuickPrivate QuickControls2 QuickTemplates2Private ShaderTools Widgets PrintSupport Concurrent DBus Pdf Sql Svg Test)
find_package(KF6Archive REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6I18n REQUIRED)
find_package(KF6GuiAddons REQUIRED)
find_package(KF6KIO REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(KF6IconThemes QUIET)
find_package(KF6ConfigWidgets QUIET)
# Qt is a shared one: nothing of its modules is to be linked in.
set(QT_SKIP_AUTO_QML_PLUGIN_INCLUSION ON)
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)

add_compile_definitions(TRANSLATION_DOMAIN="tokamakoffice" QT_NO_CAST_FROM_ASCII QT_NO_CAST_TO_ASCII)

# The process LibreOffice runs in: nothing of the window's is linked to it.
find_path(LIBREOFFICEKIT_INCLUDE_DIR LibreOfficeKit/LibreOfficeKit.hxx PATH_SUFFIXES libreoffice REQUIRED)
find_path(LIBREOFFICE_INCLUDE_DIR cppu/unotype.hxx PATH_SUFFIXES libreoffice REQUIRED)
find_path(LIBREOFFICE_PROGRAM_DIR types/offapi.rdb PATHS /usr/lib/libreoffice /usr/lib64/libreoffice /opt/libreoffice /app/libreoffice PATH_SUFFIXES program REQUIRED)
find_program(CPPUMAKER cppumaker PATHS ${LIBREOFFICE_PROGRAM_DIR}/../sdk/bin REQUIRED)
foreach(library sal cppu cppuhelpergcc3)
    find_library(LIBREOFFICE_${library} NAMES libuno_${library}.so.3 PATHS ${LIBREOFFICE_PROGRAM_DIR} REQUIRED)
    list(APPEND LIBREOFFICE_LIBRARIES ${LIBREOFFICE_${library}})
endforeach()
# The headers of the types engine/Script.cpp names, and of those they need.
set(LIBREOFFICE_TYPES animations.XTimeContainer awt.XCallback awt.XRequestCallback beans.PropertyValue container.XEnumerationAccess container.XIndexAccess container.XIndexContainer container.XNameAccess container.XNameContainer document.XUndoAction drawing.XDrawPage drawing.XShape lang.XMultiComponentFactory
    lang.XServiceInfo lang.XSingleServiceFactory lang.XMultiServiceFactory reflection.InvocationTargetException script.XInvocation2 script.XTypeConverter
    beans.NamedValue container.XSet frame.XDispatchProvider frame.XStatusListener lang.XInitialization lang.XSingleComponentFactory ui.dialogs.ControlActions ui.dialogs.ExecutableDialogResults ui.dialogs.ExtendedFilePickerElementIds
    ui.dialogs.TemplateDescription ui.dialogs.XAsynchronousExecutableDialog ui.dialogs.XFilePicker3 ui.dialogs.XFilePickerControlAccess ui.dialogs.XFolderPicker2 ui.test.XUIObject ui.test.XUITest
    uno.XComponentContext uno.XInterface uno.XWeak uno.XAggregation uno.DeploymentException lang.XTypeProvider lang.IllegalArgumentException)
list(TRANSFORM LIBREOFFICE_TYPES PREPEND -Tcom.sun.star.)
add_custom_command(OUTPUT ${CMAKE_BINARY_DIR}/uno/made
    COMMAND ${CPPUMAKER} -Gc -O${CMAKE_BINARY_DIR}/uno ${LIBREOFFICE_TYPES} ${LIBREOFFICE_PROGRAM_DIR}/types.rdb ${LIBREOFFICE_PROGRAM_DIR}/types/offapi.rdb
    COMMAND ${CMAKE_COMMAND} -E touch ${CMAKE_BINARY_DIR}/uno/made
    DEPENDS ${LIBREOFFICE_PROGRAM_DIR}/types/offapi.rdb)
add_custom_target(uno_headers DEPENDS ${CMAKE_BINARY_DIR}/uno/made)
file(GLOB ENGINE_SCRIPTS RELATIVE ${CMAKE_SOURCE_DIR}/engine CONFIGURE_DEPENDS engine/scripts/*.mjs)
add_executable(tokamak-office-engine engine/main.cpp engine/Engine.cpp engine/Engine.h engine/FilePicker.cpp engine/FilePicker.h engine/OfficeLibrary.h engine/Script.cpp engine/Script.h shared/Protocol.h)
add_dependencies(tokamak-office-engine uno_headers)
list(TRANSFORM ENGINE_SCRIPTS PREPEND engine/ OUTPUT_VARIABLE ENGINE_SCRIPT_FILES)
qt_add_resources(tokamak-office-engine scripts PREFIX / BASE engine FILES ${ENGINE_SCRIPT_FILES})
target_include_directories(tokamak-office-engine PRIVATE shared)
target_include_directories(tokamak-office-engine SYSTEM PRIVATE ${LIBREOFFICEKIT_INCLUDE_DIR} ${LIBREOFFICE_INCLUDE_DIR} ${CMAKE_BINARY_DIR}/uno)
target_compile_definitions(tokamak-office-engine PRIVATE CPPU_ENV=gcc3 LINUX QT_NO_KEYWORDS)
target_link_libraries(tokamak-office-engine PRIVATE Qt6::Core Qt6::Qml ${LIBREOFFICE_LIBRARIES} ${CMAKE_DL_LIBS})
# LibreOffice finds the rest of itself from where its libraries were loaded.
set_target_properties(tokamak-office-engine PROPERTIES RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin BUILD_RPATH ${LIBREOFFICE_PROGRAM_DIR} INSTALL_RPATH ${LIBREOFFICE_PROGRAM_DIR})
install(TARGETS tokamak-office-engine DESTINATION ${CMAKE_INSTALL_LIBEXECDIR})

# Everything of the window. The types are found by their file names, in whatever folder.
file(GLOB_RECURSE OFFICE_SOURCES RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS helpers/*.cpp helpers/*.h)
file(GLOB_RECURSE OFFICE_QML RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS views/*.qml)
file(GLOB_RECURSE OFFICE_RESOURCES RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS resources/*.*)
list(FILTER OFFICE_RESOURCES EXCLUDE REGEX "^resources/shaders/")
foreach(file ${OFFICE_QML})
    # The ones that start with "pragma Singleton".
    file(STRINGS ${file} singleton REGEX "^pragma Singleton" LIMIT_COUNT 1)
    if(singleton)
        set_source_files_properties(${file} PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
    endif()
endforeach()

# All in a library, for the tests to use too.
qt_add_library(office STATIC)
qt_add_qml_module(office
    URI Office
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/Office
    SOURCES ${OFFICE_SOURCES}
    QML_FILES ${OFFICE_QML}
    RESOURCES ${OFFICE_RESOURCES}
)
file(GLOB OFFICE_SHADERS RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS resources/shaders/*.frag resources/shaders/*.vert)
qt_add_shaders(office shaders BATCHABLE PRECOMPILE OPTIMIZED PREFIX /qt/qml/Office FILES ${OFFICE_SHADERS})
# The icons Breeze has none for; KIconLoader colours them as its own.
file(GLOB_RECURSE OFFICE_ICONS RELATIVE ${CMAKE_SOURCE_DIR}/resources CONFIGURE_DEPENDS resources/icons/*.svg)
list(TRANSFORM OFFICE_ICONS PREPEND resources/)
qt_add_resources(office icons PREFIX / BASE resources FILES ${OFFICE_ICONS})
# qmltyperegistrar includes the headers by their file name alone.
file(GLOB_RECURSE OFFICE_HEADERS CONFIGURE_DEPENDS helpers/*.h)
set(OFFICE_FOLDERS)
foreach(header ${OFFICE_HEADERS})
    get_filename_component(folder ${header} DIRECTORY)
    list(APPEND OFFICE_FOLDERS ${folder})
endforeach()
list(REMOVE_DUPLICATES OFFICE_FOLDERS)
target_include_directories(office PUBLIC helpers shared ${OFFICE_FOLDERS} ${LIBREOFFICEKIT_INCLUDE_DIR})
target_compile_definitions(office PUBLIC
    TOKAMAKOFFICE_VERSION="${PROJECT_VERSION}"
    ENGINE_INSTALL_PATH="${CMAKE_INSTALL_FULL_LIBEXECDIR}/tokamak-office-engine"
    BUILT_WITH_LIBREOFFICE="${LIBREOFFICE_PROGRAM_DIR}"
)
if(TARGET KF6::IconThemes AND TARGET KF6::ConfigWidgets)
    target_compile_definitions(office PUBLIC HAVE_KDE_STYLE_FALLBACK)
    target_link_libraries(office PUBLIC KF6::IconThemes KF6::ConfigWidgets)
endif()
target_link_libraries(office PUBLIC
    Qt6::Core Qt6::Gui Qt6::GuiPrivate Qt6::Network Qt6::Qml Qt6::QmlPrivate Qt6::Quick Qt6::QuickPrivate Qt6::QuickControls2 Qt6::QuickTemplates2Private Qt6::Widgets Qt6::PrintSupport Qt6::Concurrent Qt6::DBus Qt6::Pdf Qt6::Sql Qt6::Svg
    KF6::Archive KF6::CoreAddons KF6::I18n KF6::I18nQml KF6::GuiAddons KF6::KIOCore KF6::KIOGui KF6::WindowSystem
)

qt_add_executable(tokamak-office app/main.cpp)
target_link_libraries(tokamak-office PRIVATE office officeplugin)
set_target_properties(tokamak-office PROPERTIES RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
install(TARGETS tokamak-office DESTINATION ${CMAKE_INSTALL_BINDIR})
add_subdirectory(packaging)

# tests/test_NAME.cpp is a test by itself.
option(BUILD_TESTING "Build the tests" ON)
if(BUILD_TESTING)
    enable_testing()
    file(GLOB OFFICE_TESTS CONFIGURE_DEPENDS tests/test_*.cpp)
    foreach(test ${OFFICE_TESTS})
        get_filename_component(name ${test} NAME_WE)
        qt_add_executable(${name} ${test} tests/Bench.h)
        target_link_libraries(${name} PRIVATE office officeplugin Qt6::Test)
        set_target_properties(${name} PROPERTIES RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
        add_test(NAME ${name} COMMAND ${name})
        set_tests_properties(${name} PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 120)
    endforeach()
    foreach(tool ask look hands)
        qt_add_executable(${tool} tests/${tool}.cpp)
        target_link_libraries(${tool} PRIVATE office officeplugin Qt6::Test)
        set_target_properties(${tool} PROPERTIES RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
    endforeach()
endif()

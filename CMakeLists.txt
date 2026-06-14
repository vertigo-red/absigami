cmake_minimum_required(VERSION 3.20)

if(PROJECT_VERSION_OVERRIDE)
    set(GIT_VERSION "${PROJECT_VERSION_OVERRIDE}")
else()
    execute_process(COMMAND git describe --tags --always --dirty
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE GIT_VERSION
        OUTPUT_STRIP_TRAILING_WHITESPACE
        ERROR_QUIET)
    if(GIT_VERSION MATCHES "^[vV]?[0-9]+\\.[0-9]+")
        string(REGEX REPLACE "^v" "" GIT_VERSION "${GIT_VERSION}")
        string(REGEX REPLACE "-.*$" "" GIT_VERSION "${GIT_VERSION}")
    else()
        set(GIT_VERSION "0.0.1")
    endif()
endif()

project(absigami VERSION "${GIT_VERSION}")

find_package(Qt6 REQUIRED COMPONENTS Core Quick QuickControls2 Widgets Network Multimedia DBus)
find_package(Qt6WebEngineQuick REQUIRED)
find_package(KF6Kirigami REQUIRED)
find_package(KF6Config REQUIRED)

qt_standard_project_setup()

set(ABOUT_DEPS "")
macro(add_about_dep name version)
    string(APPEND ABOUT_DEPS "    DepInfo{\"${name}\", \"${version}\"},\n")
endmacro()

add_about_dep("Qt Core" "${Qt6Core_VERSION}")
add_about_dep("Qt Quick" "${Qt6Quick_VERSION}")
add_about_dep("Qt QuickControls2" "${Qt6QuickControls2_VERSION}")
add_about_dep("Qt Widgets" "${Qt6Widgets_VERSION}")
add_about_dep("Qt Network" "${Qt6Network_VERSION}")
add_about_dep("Qt Multimedia" "${Qt6Multimedia_VERSION}")
add_about_dep("Qt DBus" "${Qt6DBus_VERSION}")
add_about_dep("KF6 Kirigami" "${KF6Kirigami_VERSION}")
add_about_dep("KF6 Config" "${KF6Config_VERSION}")
add_about_dep("Qt6 WebEngine Quick" "${Qt6WebEngineQuick_VERSION}")

find_package(Qt6Keychain REQUIRED)
if(NOT Qt6Keychain_VERSION)
    file(STRINGS "${Qt6Keychain_DIR}/Qt6KeychainConfigVersion.cmake" _ver REGEX "^set\\(PACKAGE_VERSION")
    string(REGEX REPLACE ".*\"([^\"]+)\".*" "\\1" Qt6Keychain_VERSION "${_ver}")
endif()
add_about_dep("Qt6 Keychain" "${Qt6Keychain_VERSION}")
message(STATUS "Qt6Keychain: ${Qt6Keychain_VERSION}")

if(PROJECT_VERSION_OVERRIDE)
    set(GIT_DESCRIBE "${PROJECT_VERSION_OVERRIDE}")
else()
    execute_process(COMMAND git describe --tags --always --dirty
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE GIT_DESCRIBE
        OUTPUT_STRIP_TRAILING_WHITESPACE
        ERROR_QUIET)
    if(NOT GIT_DESCRIBE)
        set(GIT_DESCRIBE "${CMAKE_PROJECT_VERSION}")
    endif()
endif()

configure_file(src/about.h.in ${CMAKE_BINARY_DIR}/about.h @ONLY)

qt_add_executable(absigami
    src/main.cpp
    src/audiobookshelfapi.cpp
    src/jsoncache.cpp
    src/mediacache.cpp
    src/mprisplayer.cpp
    src/wallet.cpp
)
target_include_directories(absigami PRIVATE ${CMAKE_BINARY_DIR})

qt_add_qml_module(absigami
    URI abs
    VERSION 1.0
    QML_FILES
        qml/AudioEngine.qml
        qml/BookDetailPage.qml
        qml/BookUtils.js
        qml/FilteredBooksPage.qml
        qml/HomePage.qml
        qml/StyledTabButton.qml
        qml/LoginPage.qml
        qml/main.qml
        qml/PlayerBar.qml
        qml/Settings.qml
        qml/AboutPage.qml
        qml/TextBookReader.qml
)

target_link_libraries(absigami
    PRIVATE
    Qt6::Core
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Widgets
    Qt6::Network
    Qt6::Multimedia
    Qt6::DBus
    KF6::Kirigami
    KF6::ConfigCore
    KF6::ConfigQml
    Qt6Keychain::Qt6Keychain
    Qt6::WebEngineQuick
)

qt_add_resources(absigami "app_resources"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES audiobookshelf.svg
)

install(TARGETS absigami RUNTIME DESTINATION bin)

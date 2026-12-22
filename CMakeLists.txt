cmake_minimum_required(VERSION 3.20)

if(PROJECT_VERSION_OVERRIDE)
    set(GIT_VERSION "${PROJECT_VERSION_OVERRIDE}")
    set(GIT_DESCRIBE "${PROJECT_VERSION_OVERRIDE}")
else()
    execute_process(COMMAND git describe --tags --always --dirty
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE GIT_DESCRIBE
        OUTPUT_STRIP_TRAILING_WHITESPACE
        ERROR_QUIET)
    if(GIT_DESCRIBE MATCHES "^[vV]?[0-9]+\\.[0-9]+")
        string(REGEX REPLACE "^v" "" GIT_VERSION "${GIT_DESCRIBE}")
        string(REGEX REPLACE "-.*$" "" GIT_VERSION "${GIT_VERSION}")
    else()
        set(GIT_VERSION "0.0.1")
    endif()
endif()

project(absigami VERSION "${GIT_VERSION}")

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Quick QuickControls2 Widgets Network Multimedia)
find_package(KF6Kirigami REQUIRED)

find_package(KF6Archive REQUIRED)

if(ANDROID)
    set(Qt6LinguistTools_DIR "${QT_HOST_PATH}/lib/cmake/Qt6LinguistTools")
endif()
find_package(Qt6LinguistTools REQUIRED)

qt_standard_project_setup()
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0002 NEW)
qt_policy(SET QTP0004 NEW)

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
add_about_dep("KF6 Kirigami" "${KF6Kirigami_VERSION}")
add_about_dep("KF6 Archive" "${KF6Archive_VERSION}")
if(NOT ANDROID)
    find_package(Qt6 REQUIRED COMPONENTS DBus Pdf)
    find_package(KF6IdleTime REQUIRED)
    add_about_dep("Qt DBus" "${Qt6DBus_VERSION}")
    add_about_dep("KF6 IdleTime" "${KF6IdleTime_VERSION}")
    add_about_dep("Qt Pdf" "${Qt6Pdf_VERSION}")

    find_package(Qt6Keychain REQUIRED)
    if(NOT Qt6Keychain_VERSION)
        file(STRINGS "${Qt6Keychain_DIR}/Qt6KeychainConfigVersion.cmake" _ver REGEX "^set\\(PACKAGE_VERSION")
        string(REGEX REPLACE ".*\"([^\"]+)\".*" "\\1" Qt6Keychain_VERSION "${_ver}")
    endif()
    add_about_dep("Qt6 Keychain" "${Qt6Keychain_VERSION}")
    message(STATUS "Qt6Keychain: ${Qt6Keychain_VERSION}")
endif()

# Parse git submodules for about page
if(EXISTS "${CMAKE_SOURCE_DIR}/.gitmodules")
    file(STRINGS "${CMAKE_SOURCE_DIR}/.gitmodules" _gitmodules_lines)
    set(_submodule_name "")
    foreach(_line IN LISTS _gitmodules_lines)
        if(_line MATCHES "^\\[submodule \"([^\"]+)\"\\]")
            set(_submodule_name "${CMAKE_MATCH_1}")
        elseif(_line MATCHES "^[ \t]*url = (.+)$" AND _submodule_name)
            add_about_dep("${_submodule_name}" "${CMAKE_MATCH_1}")
            message(STATUS "Submodule: ${_submodule_name} -> ${CMAKE_MATCH_1}")
            set(_submodule_name "")
        endif()
    endforeach()
endif()

if(NOT GIT_DESCRIBE)
    set(GIT_DESCRIBE "${CMAKE_PROJECT_VERSION}")
endif()

configure_file(src/about.h.in ${CMAKE_BINARY_DIR}/about.h @ONLY)

qt_add_executable(absigami
    src/main.cpp
    src/api/audiobookshelfapi.cpp
    src/cache/jsoncache.cpp
    src/cache/mediacache.cpp
    src/core/settings.cpp
    src/core/singleinstance.cpp
    src/reader/xhtmltohtml.cpp
    src/reader/textbookdocument.cpp
    src/reader/cbzreader.cpp
    src/reader/bookdocumentbase.cpp
    src/reader/bookpageitem.cpp
)
if(ANDROID)
    target_sources(absigami PRIVATE
        src/core/credentialstore.h src/core/idledetector.h src/reader/pdfbookdocument.h
        src/android/credentialstore.cpp src/android/idledetector.cpp src/android/pdfbookdocument.cpp
    )
    set_target_properties(absigami PROPERTIES
        QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/android"
        QT_ANDROID_PACKAGE_NAME "org.absigami.app"
        QT_ANDROID_MIN_SDK_VERSION 28
        QT_ANDROID_TARGET_SDK_VERSION 35
    )
    if(POLICY CMP0135)
        cmake_policy(SET CMP0135 NEW)
    endif()
    include(FetchContent)
    FetchContent_Declare(android_openssl
        URL https://github.com/KDAB/android_openssl/archive/b71f1470962019bd89534a2919f5925f93bc5779.zip
    )
    FetchContent_MakeAvailable(android_openssl)
    include("${android_openssl_SOURCE_DIR}/android_openssl.cmake")
    add_android_openssl_libraries(absigami)

    # Kirigami links the NDK OpenMP runtime, which Android does not ship.
    execute_process(COMMAND "${CMAKE_CXX_COMPILER}" -print-resource-dir
        OUTPUT_VARIABLE clang_resources OUTPUT_STRIP_TRAILING_WHITESPACE)
    set(omp_runtime "${clang_resources}/lib/linux/${CMAKE_ANDROID_ARCH}/libomp.so")
    if(CMAKE_ANDROID_ARCH_ABI STREQUAL "arm64-v8a")
        set(omp_runtime "${clang_resources}/lib/linux/aarch64/libomp.so")
    endif()
    if(EXISTS "${omp_runtime}")
        set_property(TARGET absigami APPEND PROPERTY QT_ANDROID_EXTRA_LIBS "${omp_runtime}")
    endif()
else()
    target_sources(absigami PRIVATE
        src/player/mprisplayer.cpp
        src/core/credentialstore.cpp
        src/core/idledetector.cpp
        src/reader/pdfbookdocument.cpp
    )
    target_link_libraries(absigami PRIVATE Qt6::DBus Qt6::Pdf KF6::IdleTime Qt6Keychain::Qt6Keychain)
endif()
target_include_directories(absigami PRIVATE ${CMAKE_BINARY_DIR})
target_include_directories(absigami PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src/api
    ${CMAKE_CURRENT_SOURCE_DIR}/src/cache
    ${CMAKE_CURRENT_SOURCE_DIR}/src/player
    ${CMAKE_CURRENT_SOURCE_DIR}/src/core
    ${CMAKE_CURRENT_SOURCE_DIR}/src/reader
)

# NO_GENERATE_QTCONF exists only since Qt 6.12, where qt_add_qml_module
# started generating a qt.conf that shadows system QML imports and breaks
# the Plasma desktop theme. Older Qt (Leap) does not generate qt.conf at
# all and rejects the unknown argument, so pass it conditionally.
set(ABS_QML_MODULE_EXTRA "")
if(Qt6_VERSION VERSION_GREATER_EQUAL 6.12)
    list(APPEND ABS_QML_MODULE_EXTRA NO_GENERATE_QTCONF)
endif()

qt_add_qml_module(absigami
    URI abs
    VERSION 1.0
    ${ABS_QML_MODULE_EXTRA}
    QML_FILES
        qml/App.qml
        qml/pages/AboutPage.qml
        qml/pages/BookDetailPage.qml
        qml/pages/BookReaderPage.qml
        qml/pages/TextReaderPage.qml
        qml/pages/PdfReaderPage.qml
        qml/pages/ComicReaderPage.qml
        qml/pages/FilteredBooksPage.qml
        qml/pages/HomePage.qml
        qml/pages/LoginPage.qml
        qml/pages/OidcAuthPage.qml
        qml/components/BookCard.qml
        qml/components/CategoryCard.qml
        qml/components/PlayerBar.qml
        qml/components/DownloadQueueBar.qml
        qml/components/ProgressSlider.qml
        qml/components/ReaderToolBar.qml
        qml/components/StyledTabButton.qml
        qml/components/SslErrorDialog.qml
        qml/services/AudioEngine.qml
        qml/js/BookUtils.js
        qml/js/HomePageModels.js
)

qt_add_translations(absigami
    TS_FILES
        ${CMAKE_SOURCE_DIR}/locale/absigami_ru.ts
        ${CMAKE_SOURCE_DIR}/locale/absigami_uk.ts
        ${CMAKE_SOURCE_DIR}/locale/absigami_be.ts
    RESOURCE_PREFIX /translations
    LUPDATE_FLAGS -exclude */3rdparty/**
)

target_link_libraries(absigami
    PRIVATE
    Qt6::Core
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Widgets
    Qt6::Network
    Qt6::Multimedia
    KF6::Kirigami
    KF6::Archive
)

set_source_files_properties(
    "${CMAKE_CURRENT_SOURCE_DIR}/resources/absigami.svg" PROPERTIES QT_RESOURCE_ALIAS "absigami.svg"
)
set_source_files_properties(
    "${CMAKE_CURRENT_SOURCE_DIR}/resources/rsvp.svg" PROPERTIES QT_RESOURCE_ALIAS "rsvp.svg"
)
set_source_files_properties(
    "${CMAKE_CURRENT_SOURCE_DIR}/resources/rsvp-white.svg" PROPERTIES QT_RESOURCE_ALIAS "rsvp-white.svg"
)
qt_add_resources(absigami "app_resources"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES
        resources/absigami.svg
        resources/rsvp.svg
        resources/rsvp-white.svg
)

if(NOT ANDROID)
    install(TARGETS absigami RUNTIME DESTINATION bin)
endif()

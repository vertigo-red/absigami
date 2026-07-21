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

find_package(Qt6 REQUIRED COMPONENTS Core Quick QuickControls2 Widgets Network Multimedia DBus WebChannel WebChannelQuick)
find_package(Qt6WebEngineQuick REQUIRED)
find_package(KF6Kirigami REQUIRED)
find_package(KF6IdleTime REQUIRED)

find_package(Qt6LinguistTools)

qt_standard_project_setup()
qt_policy(SET QTP0001 NEW)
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
add_about_dep("Qt DBus" "${Qt6DBus_VERSION}")
add_about_dep("KF6 Kirigami" "${KF6Kirigami_VERSION}")
add_about_dep("KF6 IdleTime" "${KF6IdleTime_VERSION}")
add_about_dep("Qt6 WebEngine Quick" "${Qt6WebEngineQuick_VERSION}")

find_package(Qt6Keychain REQUIRED)
if(NOT Qt6Keychain_VERSION)
    file(STRINGS "${Qt6Keychain_DIR}/Qt6KeychainConfigVersion.cmake" _ver REGEX "^set\\(PACKAGE_VERSION")
    string(REGEX REPLACE ".*\"([^\"]+)\".*" "\\1" Qt6Keychain_VERSION "${_ver}")
endif()
add_about_dep("Qt6 Keychain" "${Qt6Keychain_VERSION}")
message(STATUS "Qt6Keychain: ${Qt6Keychain_VERSION}")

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
    src/server/bookserver.cpp
    src/cache/jsoncache.cpp
    src/cache/mediacache.cpp
    src/player/mprisplayer.cpp
    src/core/credentialstore.cpp
    src/core/settings.cpp
    src/core/singleinstance.cpp
    src/core/idledetector.cpp
)
target_include_directories(absigami PRIVATE ${CMAKE_BINARY_DIR})
target_include_directories(absigami PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src/api
    ${CMAKE_CURRENT_SOURCE_DIR}/src/server
    ${CMAKE_CURRENT_SOURCE_DIR}/src/cache
    ${CMAKE_CURRENT_SOURCE_DIR}/src/player
    ${CMAKE_CURRENT_SOURCE_DIR}/src/core
)

qt_add_qml_module(absigami
    URI abs
    VERSION 1.0
    QML_FILES
        qml/App.qml
        qml/pages/AboutPage.qml
        qml/pages/BookDetailPage.qml
        qml/pages/EpubReaderPage.qml
        qml/pages/FilteredBooksPage.qml
        qml/pages/HomePage.qml
        qml/pages/LoginPage.qml
        qml/pages/OidcAuthPage.qml
        qml/components/BookCard.qml
        qml/components/PlayerBar.qml
        qml/components/DownloadQueueBar.qml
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
    Qt6::DBus
    KF6::Kirigami
    KF6::IdleTime
    Qt6Keychain::Qt6Keychain
    Qt6::WebEngineQuick
    Qt6::WebChannel
    Qt6::WebChannelQuick
)

set_source_files_properties(
    "${CMAKE_CURRENT_SOURCE_DIR}/resources/absigami.svg" PROPERTIES QT_RESOURCE_ALIAS "absigami.svg"
)
qt_add_resources(absigami "app_resources"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES resources/absigami.svg
)

set(_reader_dir "${CMAKE_CURRENT_SOURCE_DIR}/resources/reader")
set_source_files_properties(
    "${_reader_dir}/index.html" PROPERTIES QT_RESOURCE_ALIAS "index.html"
)
set_source_files_properties(
    "${_reader_dir}/abs-reader.js" PROPERTIES QT_RESOURCE_ALIAS "abs-reader.js"
)
set_source_files_properties(
    "${_reader_dir}/vendor/qwebchannel.js" PROPERTIES QT_RESOURCE_ALIAS "vendor/qwebchannel.js"
)
qt_add_resources(absigami "reader_resources"
    PREFIX "/abs"
    FILES
        "${_reader_dir}/index.html"
        "${_reader_dir}/abs-reader.js"
        "${_reader_dir}/vendor/qwebchannel.js"
)

if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/3rdparty/foliate-js/view.js")
    message(FATAL_ERROR "Submodule 3rdparty/foliate-js not initialized. "
                        "Run: git submodule update --init --recursive")
endif()
set(_folio_dir "${CMAKE_CURRENT_SOURCE_DIR}/3rdparty/foliate-js")
foreach(_f view.js epub.js epubcfi.js paginator.js progress.js
           overlayer.js text-walker.js fixed-layout.js
           pdf.js mobi.js fb2.js comic-book.js)
    set_source_files_properties("${_folio_dir}/${_f}" PROPERTIES QT_RESOURCE_ALIAS "${_f}")
endforeach()
set_source_files_properties(
    "${_folio_dir}/vendor/zip.js" PROPERTIES QT_RESOURCE_ALIAS "vendor/zip.js"
)
set_source_files_properties(
    "${_folio_dir}/vendor/fflate.js" PROPERTIES QT_RESOURCE_ALIAS "vendor/fflate.js"
)
set_source_files_properties(
    "${_folio_dir}/vendor/pdfjs/pdf.mjs" PROPERTIES QT_RESOURCE_ALIAS "vendor/pdfjs/pdf.mjs"
)
set_source_files_properties(
    "${_folio_dir}/vendor/pdfjs/pdf.worker.mjs"
    PROPERTIES QT_RESOURCE_ALIAS "vendor/pdfjs/pdf.worker.mjs"
)
set_source_files_properties(
    "${_folio_dir}/vendor/pdfjs/text_layer_builder.css"
    PROPERTIES QT_RESOURCE_ALIAS "vendor/pdfjs/text_layer_builder.css"
)
set_source_files_properties(
    "${_folio_dir}/vendor/pdfjs/annotation_layer_builder.css"
    PROPERTIES QT_RESOURCE_ALIAS "vendor/pdfjs/annotation_layer_builder.css"
)
file(GLOB _pdfjs_cmaps "${_folio_dir}/vendor/pdfjs/cmaps/*.bcmap")
foreach(_f ${_pdfjs_cmaps})
    get_filename_component(_fname "${_f}" NAME)
    set_source_files_properties("${_f}"
        PROPERTIES QT_RESOURCE_ALIAS "vendor/pdfjs/cmaps/${_fname}")
endforeach()
file(GLOB _pdfjs_fonts "${_folio_dir}/vendor/pdfjs/standard_fonts/*")
foreach(_f ${_pdfjs_fonts})
    get_filename_component(_fname "${_f}" NAME)
    set_source_files_properties("${_f}"
        PROPERTIES QT_RESOURCE_ALIAS "vendor/pdfjs/standard_fonts/${_fname}")
endforeach()
qt_add_resources(absigami "foliate_resources"
    PREFIX "/abs/foliate"
    FILES
        "${_folio_dir}/view.js"
        "${_folio_dir}/epub.js"
        "${_folio_dir}/epubcfi.js"
        "${_folio_dir}/paginator.js"
        "${_folio_dir}/progress.js"
        "${_folio_dir}/overlayer.js"
        "${_folio_dir}/text-walker.js"
        "${_folio_dir}/fixed-layout.js"
        "${_folio_dir}/pdf.js"
        "${_folio_dir}/mobi.js"
        "${_folio_dir}/fb2.js"
        "${_folio_dir}/comic-book.js"
        "${_folio_dir}/vendor/zip.js"
        "${_folio_dir}/vendor/fflate.js"
        "${_folio_dir}/vendor/pdfjs/pdf.mjs"
        "${_folio_dir}/vendor/pdfjs/pdf.worker.mjs"
        "${_folio_dir}/vendor/pdfjs/text_layer_builder.css"
        "${_folio_dir}/vendor/pdfjs/annotation_layer_builder.css"
        ${_pdfjs_cmaps}
        ${_pdfjs_fonts}
)

install(TARGETS absigami RUNTIME DESTINATION bin)

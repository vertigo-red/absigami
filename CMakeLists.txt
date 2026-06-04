cmake_minimum_required(VERSION 3.20)
project(absigami VERSION 0.0.1)

find_package(Qt6 REQUIRED COMPONENTS Core Quick QuickControls2 Widgets Network Multimedia DBus)
find_package(KF6Kirigami REQUIRED)
find_package(KF6Config REQUIRED)

qt_standard_project_setup()

qt_add_executable(absigami
    src/main.cpp
    src/audiobookshelfapi.cpp
    src/jsoncache.cpp
    src/mediacache.cpp
    src/mprisplayer.cpp
    src/wallet.cpp
)

qt_add_qml_module(absigami
    URI abs
    VERSION 1.0
    QML_FILES
        qml/AudioEngine.qml
        qml/BookDetailPage.qml
        qml/HomePage.qml
        qml/LibraryPage.qml
        qml/LoginPage.qml
        qml/main.qml
        qml/PlayerBar.qml
        qml/Settings.qml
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
)

find_path(KWALLET_INCLUDE_DIR_KF6 "Wallet"
    PATHS /usr/include/KF6/KWallet
    NO_DEFAULT_PATH)
find_path(KWALLET_INCLUDE_DIR_KF5 "kwallet.h"
    PATHS /usr/include/KF5/KWallet
    NO_DEFAULT_PATH)

find_library(KWALLET_LIBRARY
    NAMES KF6Wallet KF5Wallet
    PATHS /usr/lib64 /usr/lib)
if(NOT KWALLET_LIBRARY)
    message(FATAL_ERROR "\n"
        "KWallet library not found.\n"
        "Install: kwallet-devel (KF5) or kf6-kwallet-devel (KF6)")
endif()

if(KWALLET_INCLUDE_DIR_KF6)
    target_include_directories(absigami PRIVATE /usr/include/KF6)
    target_compile_definitions(absigami PRIVATE HAS_KWALLET)
    message(STATUS "KWallet: KF6")
elseif(KWALLET_INCLUDE_DIR_KF5)
    target_include_directories(absigami PRIVATE /usr/include/KF5 /usr/include/KF5/KWallet)
    target_compile_definitions(absigami PRIVATE HAS_KWALLET KWALLET_IS_KF5)
    message(STATUS "KWallet: KF5")
else()
    message(FATAL_ERROR "\n"
        "KWallet header not found.\n"
        "Install: kwallet-devel (KF5) or kf6-kwallet-devel (KF6)")
endif()
target_link_libraries(absigami PRIVATE ${KWALLET_LIBRARY})

qt_add_resources(absigami "app_resources"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES audiobookshelf.svg
)

install(TARGETS absigami RUNTIME DESTINATION bin)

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

find_package(KF6Wallet REQUIRED)
target_link_libraries(absigami PRIVATE KF6::Wallet)
target_compile_definitions(absigami PRIVATE HAS_KWALLET)
message(STATUS "KWallet: KF6")

qt_add_resources(absigami "app_resources"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES audiobookshelf.svg
)

install(TARGETS absigami RUNTIME DESTINATION bin)

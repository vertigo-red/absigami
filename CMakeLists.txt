cmake_minimum_required(VERSION 3.20)
project(absigami VERSION 0.0.1)

find_package(Qt6 REQUIRED COMPONENTS Core Quick QuickControls2 Widgets Network Multimedia)
find_package(KF6Kirigami REQUIRED)
find_package(KF6Config REQUIRED)
find_package(KF6Wallet QUIET)

qt_standard_project_setup()

qt_add_executable(absigami
    src/main.cpp
    src/audiobookshelfapi.cpp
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
    KF6::Kirigami
    KF6::ConfigCore
    KF6::ConfigQml
)

if(KF6Wallet_FOUND)
    target_link_libraries(absigami PRIVATE KF6::Wallet)
    target_compile_definitions(absigami PRIVATE HAS_KWALLET)
endif()

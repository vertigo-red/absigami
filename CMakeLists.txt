cmake_minimum_required(VERSION 3.20)
project(absigami VERSION 0.0.1)

find_package(Qt6 REQUIRED COMPONENTS Core Quick Widgets)
find_package(KF6Kirigami REQUIRED)
find_package(KF6Config REQUIRED)

qt_standard_project_setup()

qt_add_executable(absigami src/main.cpp)

qt_add_qml_module(absigami
    URI abs
    VERSION 1.0
    QML_FILES
        qml/main.qml
        qml/Settings.qml
        qml/LoginPage.qml
        qml/HomePage.qml
)

target_link_libraries(absigami
    PRIVATE
    Qt6::Core
    Qt6::Quick
    Qt6::Widgets
    KF6::Kirigami
    KF6::ConfigCore
    KF6::ConfigQml
)

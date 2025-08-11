cmake_minimum_required(VERSION 3.20)
project(absigami VERSION 0.0.1)

find_package(Qt6 REQUIRED COMPONENTS Core Quick Widgets)
find_package(KF6Kirigami REQUIRED)

qt_standard_project_setup()

# 1. создаём исполняемый файл
qt_add_executable(absigami src/main.cpp)

# 2. подключаем QML-модуль к той же цели
qt_add_qml_module(absigami
    URI abs
    VERSION 1.0
    QML_FILES qml/main.qml
)

target_link_libraries(absigami
    PRIVATE
    Qt6::Core
    Qt6::Quick
    Qt6::Widgets
    KF6::Kirigami
)

cmake_minimum_required(VERSION 3.21)
project(kiln-apps LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 6.5 REQUIRED COMPONENTS Quick QuickControls2 ShaderTools)
qt_standard_project_setup(REQUIRES 6.5)
qt_policy(SET QTP0004 NEW)

qt_add_executable(kiln-hub hub/main.cpp common/runner.cpp common/runner.h)
# NO_IMPORT_SCAN: imports (Kirigami) resolve at run time; the scan is for static builds.
qt_add_qml_module(kiln-hub URI KilnHub NO_IMPORT_SCAN QML_FILES hub/Main.qml)
target_include_directories(kiln-hub PRIVATE common)
target_link_libraries(kiln-hub PRIVATE Qt6::Quick Qt6::QuickControls2)

qt_add_executable(kiln-welcome welcome/main.cpp common/runner.cpp common/runner.h)
qt_add_qml_module(kiln-welcome URI KilnWelcome NO_IMPORT_SCAN QML_FILES welcome/Main.qml
    RESOURCES welcome/mars.jpg)
# The globe shader: compiled to welcome/globe.frag.qsb, beside welcome/Main.qml
# and welcome/mars.jpg in the module's resources, where Main.qml looks for it.
qt_add_shaders(kiln-welcome "welcome-shaders" PREFIX "/qt/qml/KilnWelcome" FILES welcome/globe.frag)
target_include_directories(kiln-welcome PRIVATE common)
target_link_libraries(kiln-welcome PRIVATE Qt6::Quick Qt6::QuickControls2)

install(TARGETS kiln-hub kiln-welcome RUNTIME DESTINATION bin)
install(FILES data/kiln-hub.desktop data/kiln-welcome.desktop DESTINATION share/applications)
install(FILES data/kiln-welcome.desktop DESTINATION /etc/xdg/autostart)
install(FILES data/org.kilnlinux.distroctl.policy DESTINATION share/polkit-1/actions)

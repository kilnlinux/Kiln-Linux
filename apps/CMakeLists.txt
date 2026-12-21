cmake_minimum_required(VERSION 3.21)
project(kiln-apps LANGUAGES CXX)
# Kiln Hub and Kiln Welcome live in their own repositories, checked out here as
# git submodules (git clone --recursive). Each builds and installs itself.
add_subdirectory(control-hub)
add_subdirectory(Kiln-Welcome)

# Lets Kiln Hub run kilnctl as root after admin authentication.
install(FILES data/org.kilnlinux.kilnctl.policy DESTINATION share/polkit-1/actions)

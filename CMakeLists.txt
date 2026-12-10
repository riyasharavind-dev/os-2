cmake_minimum_required(VERSION 3.22)

project(os-desktop-v0.1 VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick Network Concurrent)
find_package(Qt6 QUIET COMPONENTS Svg)
find_package(Qt6 QUIET COMPONENTS WebEngineQuick)
if(Qt6WebEngineQuick_FOUND)
    message(STATUS "Qt6::WebEngineQuick found - full Browser rendering enabled")
else()
    message(STATUS "Qt6::WebEngineQuick not found - Browser using Qt6::Network fallback")
endif()
find_package(PkgConfig REQUIRED)
pkg_check_modules(LIBDRM REQUIRED IMPORTED_TARGET libdrm)

# Capture installed Git commit at build time for update comparison
set(OS_BUILD_COMMIT "unknown")
execute_process(
    COMMAND git rev-parse HEAD
    WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
    OUTPUT_VARIABLE OS_GIT_COMMIT_RAW
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
)
if(OS_GIT_COMMIT_RAW)
    set(OS_BUILD_COMMIT "${OS_GIT_COMMIT_RAW}")
endif()

# PAM library
find_library(PAM_LIBRARY pam REQUIRED)
find_path(PAM_INCLUDE_DIR security/pam_appl.h REQUIRED)

# Default installation paths (overridable at build/runtime)
set(OS_SYSCONF_DIR "/etc/os" CACHE STRING "System configuration directory")
set(OS_DATA_DIR "/usr/share/os" CACHE STRING "System data and assets directory")

add_compile_definitions(
    OS_DEFAULT_CONF_PATH="${OS_SYSCONF_DIR}/os.conf"
    OS_DEFAULT_DESKTOP_CONF_PATH="${OS_SYSCONF_DIR}/desktop.conf"
    OS_DEFAULT_DATA_DIR="${OS_DATA_DIR}"
    OS_BUILD_VERSION="${PROJECT_VERSION}"
    OS_BUILD_COMMIT="${OS_BUILD_COMMIT}"
)

# Modular libraries
add_subdirectory(src/common)
add_subdirectory(src/display)
add_subdirectory(src/auth)
add_subdirectory(src/session)
add_subdirectory(src/wallpaper)
enable_testing()
add_subdirectory(src/bootgfx)

# Executables
add_subdirectory(src/audio)
add_subdirectory(src/probe)
add_subdirectory(src/photos)
add_subdirectory(src/apps/system-monitor)
add_subdirectory(src/shell)

# Install configuration, assets, and systemd unit
install(FILES
    config/os.conf
    config/desktop.conf
    DESTINATION ${OS_SYSCONF_DIR}
)

install(FILES
    config/pam/os-login
    DESTINATION /etc/pam.d
)

install(FILES
    assets/logo.png
    assets/wallpaper.png
    assets/settings.png
    assets/files.png
    DESTINATION ${OS_DATA_DIR}/assets
)

install(FILES
    config/applications/os-settings.desktop
    config/applications/os-files.desktop
    config/applications/os-browser.desktop
    config/applications/os-photos.desktop
    config/applications/os-system-monitor.desktop
    DESTINATION /usr/share/applications
)

set(OS_SHELL_EXEC_PATH "${CMAKE_INSTALL_PREFIX}/bin/os-shell")
configure_file(
    ${CMAKE_CURRENT_SOURCE_DIR}/systemd/os-session.service.in
    ${CMAKE_CURRENT_BINARY_DIR}/os-session.service
    @ONLY
)

install(FILES
    ${CMAKE_CURRENT_BINARY_DIR}/os-session.service
    DESTINATION /etc/systemd/system
)

install(PROGRAMS
    scripts/apply-update.sh
    DESTINATION bin
    RENAME os-apply-update
)

install(PROGRAMS
    scripts/os-update.sh
    DESTINATION bin
    RENAME os-update
)

install(PROGRAMS
    scripts/verify-package.sh
    DESTINATION bin
    RENAME os-verify-package
)

install(PROGRAMS
    scripts/os-health-check.sh
    DESTINATION bin
    RENAME os-health-check
)

install(PROGRAMS
    scripts/os-rollback.sh
    DESTINATION bin
    RENAME os-rollback
)

install(FILES
    plymouth/os-minimal/os-minimal.plymouth
    plymouth/os-minimal/os-minimal.script
    plymouth/os-minimal/track.png
    plymouth/os-minimal/fill.png
    DESTINATION /usr/share/plymouth/themes/os-minimal
)

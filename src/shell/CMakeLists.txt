add_executable(os-shell
    main.cpp
    AddressResolver.cpp
    AddressResolver.hpp
    AppRegistry.cpp
    AppRegistry.hpp
    BatteryMonitor.cpp
    BatteryMonitor.hpp
    BiometricAuthManager.cpp
    BiometricAuthManager.hpp
    BrowserController.cpp
    BrowserController.hpp
    ControlCenterController.cpp
    ControlCenterController.hpp
    DepthEffectService.cpp
    DepthEffectService.hpp
    FileIndexService.cpp
    FileIndexService.hpp
    FilesController.cpp
    FilesController.hpp
    LockScreenSettings.cpp
    LockScreenSettings.hpp
    NotificationManager.cpp
    NotificationManager.hpp
    SearchService.cpp
    SearchService.hpp
    ShellController.cpp
    ShellController.hpp
    StorageMonitor.cpp
    StorageMonitor.hpp
    UpdateChecker.cpp
    UpdateChecker.hpp
    UserAccounts.cpp
    UserAccounts.hpp
    WifiService.cpp
    WifiService.hpp
    shell.qrc
)

target_link_libraries(os-shell
    PRIVATE
        os_audio
        os_common
        os_display
        os_photos
        os_session
        os_system_monitor
        os_wallpaper
        Qt6::Concurrent
        Qt6::Core
        Qt6::Gui
        Qt6::Network
        Qt6::Qml
        Qt6::Quick
)

if(Qt6WebEngineQuick_FOUND)
    target_link_libraries(os-shell PRIVATE Qt6::WebEngineQuick)
    target_compile_definitions(os-shell PRIVATE OS_HAS_WEBENGINE=1)
else()
    target_compile_definitions(os-shell PRIVATE OS_HAS_WEBENGINE=0)
endif()

install(TARGETS os-shell
    RUNTIME DESTINATION bin
)

add_executable(os-update-checker-test
    tests/test_update_checker.cpp
    UpdateChecker.cpp
    UpdateChecker.hpp
    ShellController.cpp
    ShellController.hpp
)

target_include_directories(os-update-checker-test
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os-update-checker-test
    PRIVATE
        os_common
        os_display
        os_session
        os_wallpaper
        Qt6::Core
        Qt6::Gui
        Qt6::Network
)

add_test(NAME update_checker_test COMMAND os-update-checker-test)

add_executable(os-biometric-auth-test
    tests/test_biometric_auth.cpp
    BiometricAuthManager.cpp
    BiometricAuthManager.hpp
    ShellController.cpp
    ShellController.hpp
)

target_include_directories(os-biometric-auth-test
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os-biometric-auth-test
    PRIVATE
        os_common
        os_display
        os_session
        os_wallpaper
        Qt6::Core
        Qt6::Gui
)

add_test(NAME biometric_auth_test COMMAND os-biometric-auth-test)

add_executable(os-files-controller-test
    tests/test_files_controller.cpp
    FileIndexService.cpp
    FileIndexService.hpp
    FilesController.cpp
    FilesController.hpp
    StorageMonitor.cpp
    StorageMonitor.hpp
)

target_include_directories(os-files-controller-test
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os-files-controller-test
    PRIVATE
        os_photos
        Qt6::Core
        Qt6::Gui
)

add_test(NAME files_controller_test COMMAND os-files-controller-test)

add_executable(os-battery-monitor-test
    tests/test_battery_monitor.cpp
    BatteryMonitor.cpp
    BatteryMonitor.hpp
)

target_include_directories(os-battery-monitor-test
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os-battery-monitor-test
    PRIVATE
        Qt6::Core
)

add_test(NAME battery_monitor_test COMMAND os-battery-monitor-test)

add_executable(os-browser-and-index-test
    tests/test_browser_and_index.cpp
    AddressResolver.cpp
    AddressResolver.hpp
    BrowserController.cpp
    BrowserController.hpp
    FileIndexService.cpp
    FileIndexService.hpp
    FilesController.cpp
    FilesController.hpp
    StorageMonitor.cpp
    StorageMonitor.hpp
)

target_include_directories(os-browser-and-index-test
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os-browser-and-index-test
    PRIVATE
        os_common
        os_photos
        Qt6::Core
        Qt6::Gui
        Qt6::Network
)

add_test(NAME browser_and_index_test COMMAND os-browser-and-index-test)

add_executable(os-control-center-test
    tests/test_control_center.cpp
    ControlCenterController.cpp
    ControlCenterController.hpp
    BatteryMonitor.cpp
    BatteryMonitor.hpp
    FileIndexService.cpp
    FileIndexService.hpp
    NotificationManager.cpp
    NotificationManager.hpp
    WifiService.cpp
    WifiService.hpp
)

target_include_directories(os-control-center-test
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os-control-center-test
    PRIVATE
        os_common
        Qt6::Concurrent
        Qt6::Core
        Qt6::Gui
)

add_test(NAME control_center_test COMMAND os-control-center-test)

add_executable(os-control-bar-test
    tests/test_control_bar.cpp
    shell.qrc
)

target_link_libraries(os-control-bar-test
    PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

add_test(NAME control_bar_test COMMAND os-control-bar-test)

add_executable(os-control-center-ui-test
    tests/test_control_center_ui.cpp
    shell.qrc
)

target_link_libraries(os-control-center-ui-test
    PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

add_test(NAME control_center_ui_test COMMAND os-control-center-ui-test)
set_tests_properties(control_center_ui_test PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
)

add_executable(os-lockscreen-settings-test
    tests/test_lockscreen_settings.cpp
    DepthEffectService.cpp
    DepthEffectService.hpp
    LockScreenSettings.cpp
    LockScreenSettings.hpp
)

target_include_directories(os-lockscreen-settings-test
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os-lockscreen-settings-test
    PRIVATE
        os_common
        Qt6::Concurrent
        Qt6::Core
        Qt6::Gui
)

add_test(NAME lockscreen_settings_test COMMAND os-lockscreen-settings-test)

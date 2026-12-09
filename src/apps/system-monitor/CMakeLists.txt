add_library(os_system_monitor STATIC
    ProcessManager.cpp
    ProcessManager.hpp
    ResourceHistoryManager.cpp
    ResourceHistoryManager.hpp
    ServiceStartupMonitor.cpp
    ServiceStartupMonitor.hpp
    SystemAuditEngine.cpp
    SystemAuditEngine.hpp
    SystemMetricsProvider.cpp
    SystemMetricsProvider.hpp
    SystemMonitorController.cpp
    SystemMonitorController.hpp
)

target_include_directories(os_system_monitor
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/src/audio
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os_system_monitor
    PUBLIC
        os_audio
        Qt6::Core
        Qt6::Gui
        Qt6::Network
        Qt6::Quick
        Qt6::Concurrent
)

add_executable(os-system-monitor
    main.cpp
    system_monitor.qrc
)

target_link_libraries(os-system-monitor
    PRIVATE
        os_system_monitor
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

install(TARGETS os-system-monitor
    RUNTIME DESTINATION bin
)

add_executable(os-system-monitor-test
    tests/test_system_monitor.cpp
    system_monitor.qrc
)

target_link_libraries(os-system-monitor-test
    PRIVATE
        os_system_monitor
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

add_test(NAME system_monitor_test COMMAND os-system-monitor-test)

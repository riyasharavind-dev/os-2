add_executable(os-display-probe
    main.cpp
    probe.qrc
)

target_link_libraries(os-display-probe
    PRIVATE
        os_common
        os_display
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

install(TARGETS os-display-probe
    RUNTIME DESTINATION bin
)

add_executable(os-shell
    main.cpp
    ShellController.cpp
    ShellController.hpp
    shell.qrc
)

target_link_libraries(os-shell
    PRIVATE
        os_common
        os_display
        os_session
        os_wallpaper
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

install(TARGETS os-shell
    RUNTIME DESTINATION bin
)

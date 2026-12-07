add_library(os_display STATIC
    DisplayManager.cpp
)

target_include_directories(os_display PUBLIC
    ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os_display
    PUBLIC
        os_common
        PkgConfig::LIBDRM
)

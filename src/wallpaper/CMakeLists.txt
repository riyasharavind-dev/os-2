add_library(os_wallpaper STATIC
    WallpaperManager.cpp
)

target_include_directories(os_wallpaper PUBLIC
    ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os_wallpaper
    PUBLIC
        os_common
)

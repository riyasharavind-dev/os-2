add_library(os_common STATIC
    Config.cpp
    Logger.cpp
)

target_include_directories(os_common PUBLIC
    ${CMAKE_SOURCE_DIR}/include
)

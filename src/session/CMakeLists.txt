add_library(os_session STATIC
    SessionManager.cpp
)

target_include_directories(os_session PUBLIC
    ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os_session
    PUBLIC
        os_common
        os_auth
)

add_library(os_auth STATIC
    PamAuthenticator.cpp
)

target_include_directories(os_auth PUBLIC
    ${CMAKE_SOURCE_DIR}/include
    ${PAM_INCLUDE_DIR}
)

target_link_libraries(os_auth
    PUBLIC
        os_common
    PRIVATE
        ${PAM_LIBRARY}
)

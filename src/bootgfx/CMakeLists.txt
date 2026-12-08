add_library(os_bootgfx_core STATIC
    core/BootRenderer.cpp
)

target_include_directories(os_bootgfx_core PUBLIC
    ${CMAKE_SOURCE_DIR}/include
)

add_library(os_bootgfx_drm STATIC
    linux/DrmDisplayBackend.cpp
)

target_include_directories(os_bootgfx_drm PUBLIC
    ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os_bootgfx_drm
    PUBLIC
        os_bootgfx_core
        os_common
        PkgConfig::LIBDRM
)

add_executable(os-boot-renderer
    main.cpp
)

target_link_libraries(os-boot-renderer
    PRIVATE
        os_bootgfx_drm
)

install(TARGETS os-boot-renderer
    RUNTIME DESTINATION bin
)

add_executable(os-bootgfx-test
    tests/test_bootgfx_core.cpp
)

target_link_libraries(os-bootgfx-test
    PRIVATE
        os_bootgfx_core
)

add_test(NAME bootgfx_core_test COMMAND os-bootgfx-test)

add_library(os_audio STATIC
    AudioManager.cpp
    AudioManager.hpp
)

target_include_directories(os_audio
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os_audio
    PUBLIC
        os_common
        Qt6::Core
)

add_executable(os-audio-test
    tests/test_audio.cpp
)

target_link_libraries(os-audio-test
    PRIVATE
        os_audio
        Qt6::Core
)

add_test(NAME audio_test COMMAND os-audio-test)

add_library(os_photos STATIC
    PhotoDecoder.cpp
    PhotoDecoder.hpp
    PhotoIndexService.cpp
    PhotoIndexService.hpp
    PhotosController.cpp
    PhotosController.hpp
)

target_include_directories(os_photos
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/include
)

target_link_libraries(os_photos
    PUBLIC
        Qt6::Core
        Qt6::Gui
        Qt6::Quick
        Qt6::Concurrent
)

if(Qt6Svg_FOUND)
    target_link_libraries(os_photos PUBLIC Qt6::Svg)
endif()

add_executable(os-photos
    main.cpp
    photos.qrc
)

target_link_libraries(os-photos
    PRIVATE
        os_photos
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

install(TARGETS os-photos
    RUNTIME DESTINATION bin
)

add_executable(os-photos-test
    tests/test_photos.cpp
    photos.qrc
)

target_link_libraries(os-photos-test
    PRIVATE
        os_photos
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

add_test(NAME photos_test COMMAND os-photos-test)
set_tests_properties(photos_test PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
)

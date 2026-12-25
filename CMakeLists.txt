cmake_minimum_required(VERSION 3.21)

project(FastEditor VERSION 1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.3 REQUIRED COMPONENTS Quick)
if(QT_KNOWN_POLICY_QTP0001)
    qt_policy(SET QTP0001 NEW)
endif()
qt_standard_project_setup()

# Recursively discover source files. CONFIGURE_DEPENDS makes CMake
# re-check these lists when files are added or removed.
file(GLOB_RECURSE APP_CPP CONFIGURE_DEPENDS
    "${CMAKE_CURRENT_SOURCE_DIR}/src/*.c"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/*.cc"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/*.cxx"
)


file(GLOB_RECURSE APP_QML CONFIGURE_DEPENDS
    "${CMAKE_CURRENT_SOURCE_DIR}/src/*.qml"
)

foreach(qml_file IN LISTS APP_QML)
    file(RELATIVE_PATH qml_alias
        "${CMAKE_CURRENT_SOURCE_DIR}/src"
        "${qml_file}"
    )
    set_source_files_properties("${qml_file}"
        PROPERTIES QT_RESOURCE_ALIAS "${qml_alias}"
    )
endforeach()

if(NOT APP_CPP)
    message(FATAL_ERROR "No C/C++ source files found under src/")
endif()

if(NOT APP_QML)
    message(FATAL_ERROR "No QML files found under src/")
endif()

qt_add_executable(FastEditor
    ${APP_CPP}
)
# removes the pesky background console
if(WIN32)
	set_target_properties(FastEditor PROPERTIES WIN32_EXECUTABLE TRUE)
endif()
qt_add_qml_module(FastEditor
    URI FastEditor
    VERSION 1.0
    QML_FILES
        ${APP_QML}
)
target_include_directories(FastEditor PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_link_libraries(FastEditor
    PRIVATE Qt6::Quick
)

# put output in bin/
set_target_properties(FastEditor PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")


include(GNUInstallDirs)

install(TARGETS FastEditor
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

# Qt's install-time deployment handles Windows/macOS. On Linux the build
# script bundles Qt libraries/plugins/QML modules into a portable folder.
if(WIN32 OR APPLE)
    qt_generate_deploy_qml_app_script(
        TARGET FastEditor
        OUTPUT_SCRIPT deploy_script
        NO_UNSUPPORTED_PLATFORM_ERROR
    )

    install(SCRIPT ${deploy_script})
endif()

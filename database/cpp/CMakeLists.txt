cmake_minimum_required(VERSION 3.16)
project(plantcare_db VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# Find dependencies
find_package(PkgConfig REQUIRED)
pkg_check_modules(PQXX REQUIRED libpqxx)
pkg_check_modules(PQ REQUIRED libpq)

# Find nlohmann_json (try multiple methods)
find_package(nlohmann_json QUIET)
if(NOT nlohmann_json_FOUND)
    # Try pkg-config
    pkg_check_modules(NLOHMANN_JSON nlohmann_json)
    if(NOT NLOHMANN_JSON_FOUND)
        message(STATUS "nlohmann_json not found via cmake or pkg-config, using header-only")
        # Assume it's installed as header-only
        set(NLOHMANN_JSON_INCLUDE_DIRS "/usr/include")
    endif()
endif()

# Library
add_library(plantcare_db 
    plantcare_db.cpp
)

target_include_directories(plantcare_db PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}
    ${PQXX_INCLUDE_DIRS}
    ${PQ_INCLUDE_DIRS}
    ${NLOHMANN_JSON_INCLUDE_DIRS}
)

target_link_libraries(plantcare_db PUBLIC
    ${PQXX_LIBRARIES}
    ${PQ_LIBRARIES}
)

target_compile_options(plantcare_db PRIVATE
    ${PQXX_CFLAGS_OTHER}
)

# Example executable
add_executable(plantcare_example main.cpp)
target_link_libraries(plantcare_example PRIVATE plantcare_db)

# Install
install(TARGETS plantcare_db
    LIBRARY DESTINATION lib
    ARCHIVE DESTINATION lib
)

install(FILES plantcare_db.hpp
    DESTINATION include/plantcare
)

# Print configuration
message(STATUS "")
message(STATUS "Plant Care DB Configuration:")
message(STATUS "  C++ Standard: ${CMAKE_CXX_STANDARD}")
message(STATUS "  libpqxx: ${PQXX_LIBRARIES}")
message(STATUS "  libpq: ${PQ_LIBRARIES}")
message(STATUS "")
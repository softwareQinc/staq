cmake_minimum_required(VERSION 3.20)

# ----------------------------------------------------------------------------
# Project version
# ----------------------------------------------------------------------------
project(
  staq
  VERSION 3.6.0
  LANGUAGES CXX)

# ----------------------------------------------------------------------------
# C++ standard
# ----------------------------------------------------------------------------
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# ----------------------------------------------------------------------------
# Global install & packaging helpers
# ----------------------------------------------------------------------------
include(GNUInstallDirs)
include(CMakePackageConfigHelpers)
include(FetchContent)

# ---------------------------------------------------------------------------
# Version definitions
# ---------------------------------------------------------------------------
# Default patch to 0 if not provided
if("${PROJECT_VERSION_PATCH}" STREQUAL "")
  set(PROJECT_VERSION_PATCH 0)
endif()

# The project() command automatically creates PROJECT_VERSION_MAJOR, _MINOR, and
# _PATCH. Define STAQ_VERSION_NUM as an integer (e.g., 30600 for 3.6.0, 30603
# for 3.6.3)
math(EXPR STAQ_VERSION_NUM
     "${PROJECT_VERSION_MAJOR}*10000 + ${PROJECT_VERSION_MINOR}*100 +
  ${PROJECT_VERSION_PATCH}")

# Define STAQ_VERSION_STR as the unquoted string representation of
# ${PROJECT_VERSION}, e.g., 3.6.0
set(STAQ_VERSION_STR ${PROJECT_VERSION})

# ----------------------------------------------------------------------------
# Guard against in-source builds
# ----------------------------------------------------------------------------
if(PROJECT_SOURCE_DIR STREQUAL PROJECT_BINARY_DIR)
  message(
    FATAL_ERROR
      "In-source builds not allowed. Please instruct CMake to use an\
      out-of-source build, e.g.,\n\
      cmake -B build && cmake --build build\n\
You may need to remove CMakeCache.txt.")
endif()

# ----------------------------------------------------------------------------
# staq interface library and headers
# ----------------------------------------------------------------------------
# Use INTERFACE library for headers-only libraries
add_library(staq_core INTERFACE)
add_library(staq::core ALIAS staq_core)

# Interface definitions using derived version variables
target_compile_definitions(
  staq_core
  INTERFACE "STAQ_VERSION_NUM=${STAQ_VERSION_NUM}"
            "STAQ_VERSION_STR=\"${STAQ_VERSION_STR}\""
            $<BUILD_INTERFACE:PROJECT_ROOT_DIR=\"${PROJECT_SOURCE_DIR}\">)

# GMP warnings for literal operators with white-space
target_compile_options(
  staq_core
  INTERFACE $<$<CXX_COMPILER_ID:Clang,GNU>:-Wno-deprecated-literal-operator>)

# staq & qasmtools library headers
target_include_directories(
  staq_core
  INTERFACE $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
            $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/qasmtools/include>
            $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}/staq>)

# --- nlohmann/json ---
find_package(nlohmann_json QUIET)
if(NOT nlohmann_json_FOUND)
  message(STATUS "nlohmann/json not found, fetching it...")
  FetchContent_Declare(
    json
    GIT_REPOSITORY https://github.com/nlohmann/json.git
    GIT_TAG v3.11.3)
  FetchContent_MakeAvailable(json)
  # nlohmann_json provides an alias 'nlohmann_json::nlohmann_json'
endif()

# --- CLI11 ---
find_package(CLI11 QUIET)
if(NOT CLI11_FOUND)
  message(STATUS "CLI11 not found, fetching it...")
  FetchContent_Declare(
    cli11
    GIT_REPOSITORY https://github.com/CLIUtils/CLI11.git
    GIT_TAG v2.6.2)
  FetchContent_MakeAvailable(cli11)
  # CLI11 provides an alias 'CLI11::CLI11'
endif()

# Logic synthesis libs, locally pinned, required by
# `staq/synthesis/staq_logic_synthesis.hpp` when used in
# `include/staq/transformations/oracle_synthesizer.hpp`
add_library(epfl INTERFACE)
target_include_directories(
  epfl SYSTEM
  INTERFACE $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/libs/epfl>
            $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}/staq/epfl>)

# MSVC Specifics
if(MSVC)
  target_compile_definitions(staq_core INTERFACE NOMINMAX)
  target_compile_options(staq_core INTERFACE /bigobj /utf-8)
  if(MSVC_VERSION GREATER_EQUAL 1914)
    target_compile_options(staq_core INTERFACE "/Zc:__cplusplus")
  endif()

  # Modernized pthreadwin32
  add_library(staq_pthreads INTERFACE)
  target_include_directories(
    staq_pthreads SYSTEM
    INTERFACE
      $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/libs/epfl/pthreadwin32>)
  target_link_libraries(staq_core INTERFACE staq_pthreads)
endif()

# Compiler warnings & options
if(NOT MSVC)
  target_compile_options(
    staq_core
    INTERFACE -pedantic -Wall -Wextra -Weffc++
              $<$<CXX_COMPILER_ID:Clang,GNU>:-Wno-deprecated-literal-operator>)
endif()

# Enable OpenQASM 2.0 specs
option(USE_OPENQASM2_SPECS
       "Use OpenQASM 2.0 standard instead of Qiskit gate specifications" OFF)
if(${USE_OPENQASM2_SPECS})
  target_compile_definitions(staq_core INTERFACE -DUSE_OPENQASM2_SPECS=true)
  message(STATUS "OpenQASM2 specs - ON")
else()
  target_compile_definitions(staq_core INTERFACE -DUSE_OPENQASM2_SPECS=false)
  message(STATUS "OpenQASM2 specs - OFF")
endif()

# staq compiler
add_executable(staq src/staq/main.cpp)
target_link_libraries(staq PRIVATE staq::core epfl CLI11::CLI11
                                   nlohmann_json::nlohmann_json)

# staq tools
add_subdirectory(src/tools)

# ----------------------------------------------------------------------------
# Unit tests, disabled by default
# ----------------------------------------------------------------------------
option(STAQ_ENABLE_TESTING "Enable staq unit tests" OFF)
if(STAQ_ENABLE_TESTING)
  enable_testing()
  add_subdirectory(unit_tests EXCLUDE_FROM_ALL)
endif()

# ----------------------------------------------------------------------------
# pystaq C++ development, disabled by default
# ----------------------------------------------------------------------------
option(STAQ_ENABLE_PYSTAQ "Enable pystaq development" OFF)
if(STAQ_ENABLE_PYSTAQ)
  add_subdirectory(pystaq EXCLUDE_FROM_ALL)
endif()

# ----------------------------------------------------------------------------
# pystaq PACKAGE BUILD: Bypass EXCLUDE_FROM_ALL
# ----------------------------------------------------------------------------
# If this flag is defined by an external package manager (e.g., scikit-build),
# the pystaq target is explicitly included in the default 'ALL' build target,
# overriding any 'EXCLUDE_FROM_ALL' used for C++ development builds
if(__INTERNAL_PYSTAQ_SCIKIT_BUILD__)
  add_subdirectory(pystaq)
endif()

# Default build type
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE
      "Release"
      CACHE
        STRING
        "Choose the type of build: None Debug Release MinSizeRel RelWithDebInfo."
        FORCE)
endif()
message(STATUS "Build type: ${CMAKE_BUILD_TYPE}${CMAKE_CONFIGURATION_TYPES}")

# ----------------------------------------------------------------------------
# Install logic
# ----------------------------------------------------------------------------
install(TARGETS staq DESTINATION ${CMAKE_INSTALL_BINDIR})

option(INSTALL_SOURCES "Enable source code installation" OFF)
if(INSTALL_SOURCES)
  set(STAQ_INSTALL_DIR "${CMAKE_INSTALL_INCLUDEDIR}/${PROJECT_NAME}")

  install(TARGETS staq_core EXPORT staq_targets)
  install(DIRECTORY include/ qasmtools/include/ DESTINATION ${STAQ_INSTALL_DIR})
  install(DIRECTORY libs/epfl DESTINATION ${STAQ_INSTALL_DIR})

  install(
    EXPORT staq_targets
    NAMESPACE staq::
    DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/${PROJECT_NAME})

  configure_package_config_file(
    "cmake/staqConfig.cmake.in" "${CMAKE_CURRENT_BINARY_DIR}/staqConfig.cmake"
    INSTALL_DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/${PROJECT_NAME}")

  install(FILES "${CMAKE_CURRENT_BINARY_DIR}/staqConfig.cmake"
          DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/${PROJECT_NAME}")
endif()

# Uninstall
# https://gitlab.kitware.com/cmake/community/-/wikis/FAQ#can-i-do-make-uninstall-with-cmake
#
# UNIX/Linux: sudo cmake --build build --target uninstall
#
# Windows: cmake --build build --target uninstall
if(NOT TARGET uninstall)
  configure_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/cmake/staq_uninstall.cmake.in"
    "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake" IMMEDIATE @ONLY)
  set(UNINSTALL_COMMANDS ${CMAKE_COMMAND} -P
                         "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake")
  list(
    APPEND
    UNINSTALL_COMMANDS
    COMMAND
    ${CMAKE_COMMAND}
    -E
    remove_directory
    "${CMAKE_INSTALL_PREFIX}/lib/cmake/${PROJECT_NAME}"
    "${STAQ_INSTALL_DIR}")

  add_custom_target(
    uninstall
    COMMAND ${UNINSTALL_COMMANDS}
    COMMENT "Uninstalling staq..."
    VERBATIM)
endif()

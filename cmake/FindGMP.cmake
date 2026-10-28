set(GMP_PREFIX
    ""
    CACHE PATH "Path to GMP installation prefix")

list(APPEND CMAKE_MODULE_PATH "/usr/local/lib/cmake/staq")

find_path(
  GMP_INCLUDE_DIR
  NAMES gmp.h gmpxx.h
  PATHS ${GMP_PREFIX}/include /usr/include /usr/local/include
        /opt/homebrew/include)

find_library(
  GMP_LIBRARY
  NAMES gmp
  PATHS ${GMP_PREFIX}/lib /usr/lib /usr/local/lib /opt/homebrew/lib)

include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(
  GMP
  REQUIRED_VARS GMP_LIBRARY GMP_INCLUDE_DIR
  FAIL_MESSAGE "Could not find GMP. Please set GMP_PREFIX to the correct path.")

if(GMP_FOUND)
  set(GMP_LIBRARIES ${GMP_LIBRARY})
  set(GMP_INCLUDE_DIRS ${GMP_INCLUDE_DIR})

  if(NOT TARGET GMP::GMP)
    add_library(GMP::GMP UNKNOWN IMPORTED)
    set_target_properties(
      GMP::GMP PROPERTIES INTERFACE_INCLUDE_DIRECTORIES "${GMP_INCLUDE_DIRS}"
                          IMPORTED_LOCATION "${GMP_LIBRARIES}")
  endif()
endif()

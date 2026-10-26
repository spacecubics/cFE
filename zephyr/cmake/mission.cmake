# Zephyr mission setup and app discovery. Reuses cFE defaults and helpers;
# adapts CPU selection and discovery from cmake/mission_build.cmake.

# The cFE sample mission definitions are the usual starting point for a
# mission's own <mission>_defs directory. An application may set
# CFE_MISSION_DEFS as a normal variable, which set(CACHE) would hide on
# the first configure (CMP0126).
set(CFE_SAMPLE_DEFS "${CFE_SOURCE_DIR}/cmake/sample_defs")
if(NOT DEFINED CFE_MISSION_DEFS)
  set(CFE_MISSION_DEFS "${CFE_SAMPLE_DEFS}" CACHE PATH
      "cFE mission definitions directory")
endif()

# Both cFE builds write generated files to inc/ and src/ below
# CMAKE_BINARY_DIR. Keep them in this module's build directory.
set(CMAKE_BINARY_DIR ${CMAKE_CURRENT_BINARY_DIR})
set(MISSION_BINARY_DIR ${CMAKE_CURRENT_BINARY_DIR})
set(MISSION_SOURCE_DIR ${APPLICATION_SOURCE_DIR})
get_filename_component(MISSION_DEFS ${CFE_MISSION_DEFS} ABSOLUTE)
get_filename_component(MISSIONCONFIG ${MISSION_DEFS} NAME)
string(REGEX REPLACE "_defs$" "" MISSIONCONFIG ${MISSIONCONFIG})
set(TARGETSYSTEM zephyr)
set(TGTNAME ${CONFIG_CFS_CFE_CPU_NAME})
set(BUILD_CONFIG default ${TGTNAME})

# Initialize defaults before the mission extends or overrides them, as
# in the cFE mission build. Zephyr does not implicitly build the test
# apps used by the cFE sample startup script; missions may select them.
include(${CFE_SOURCE_DIR}/cmake/mission_defaults.cmake)
set(MISSION_GLOBAL_APPLIST)
if(WEST_TOPDIR)
  list(APPEND MISSION_MODULE_SEARCH_PATH "${WEST_TOPDIR}/modules/apps")
endif()

# A mission's targets.cmake is shared with the cFE mission build of its
# other CPUs. It defines the mission name and the spacecraft ID, and for
# this CPU (named by CONFIG_CFS_CFE_CPU_NAME) the processor ID and the
# applications. The CPU need not be in MISSION_CPUNAMES, which lists the
# CPUs of the mission build. The Kconfig options apply without mission
# definitions: the CPUs of the sample definitions do not describe a
# Zephyr image.
if(NOT MISSION_DEFS STREQUAL CFE_SAMPLE_DEFS AND EXISTS ${MISSION_DEFS}/targets.cmake)
  include(${MISSION_DEFS}/targets.cmake)
  if(NOT DEFINED ${TGTNAME}_PROCESSORID)
    message(FATAL_ERROR
      "cFE: ${MISSION_DEFS}/targets.cmake does not define ${TGTNAME}_PROCESSORID "
      "for CPU '${TGTNAME}' (CONFIG_CFS_CFE_CPU_NAME)")
  endif()
  set(CFE_CPU_ID ${${TGTNAME}_PROCESSORID})
  if(NOT DEFINED CFE_APPS)
    set(CFE_APPS ${MISSION_GLOBAL_APPLIST} ${MISSION_GLOBAL_STATIC_APPLIST}
                 ${${TGTNAME}_APPLIST} ${${TGTNAME}_STATIC_APPLIST})
    list(REMOVE_DUPLICATES CFE_APPS)
  endif()
  if(NOT DEFINED CFE_STATIC_SYMLIST)
    set(CFE_STATIC_SYMLIST ${${TGTNAME}_STATIC_SYMLIST})
  endif()
else()
  set(CFE_CPU_ID ${CONFIG_CFS_CFE_CPU_ID})
endif()
if(NOT DEFINED MISSION_NAME)
  set(MISSION_NAME ${CONFIG_CFS_CFE_MISSION_NAME})
endif()
if(NOT DEFINED SPACECRAFT_ID)
  set(SPACECRAFT_ID ${CONFIG_CFS_CFE_SPACECRAFT_ID})
endif()
message(STATUS "cFE: mission ${MISSION_NAME} (${MISSION_DEFS}), "
               "CPU ${TGTNAME} ${CFE_CPU_ID}, spacecraft ${SPACECRAFT_ID}")
file(MAKE_DIRECTORY ${MISSION_BINARY_DIR}/inc ${MISSION_BINARY_DIR}/src)

include(${CFE_SOURCE_DIR}/cmake/global_functions.cmake)
include(${CFE_SOURCE_DIR}/cmake/arch_build.cmake)

# Header checks are a separate cFE build target, not part of the image,
# and app tests belong to the mission build.
function(cfs_app_check_intf MODULE_NAME)
endfunction()
function(add_cfe_app_test)
endfunction()

set(osal_MISSION_DIR ${ZEPHYR_OSAL_MODULE_DIR})
set(psp_MISSION_DIR ${ZEPHYR_PSP_MODULE_DIR})
set(MISSION_DEPS ${MISSION_CORE_INTERFACES} ${MISSION_CORE_MODULES})
foreach(DEP ${MISSION_DEPS})
  if(NOT DEFINED ${DEP}_MISSION_DIR)
    set(${DEP}_MISSION_DIR ${CFE_SOURCE_DIR}/modules/${DEP})
  endif()
endforeach()

# The applications to link into the image: CFE_APPS, or else the lists of
# this CPU in targets.cmake (see above). Use the mission build's search
# conventions, retaining CFE_APP_SEARCH_PATH as a compatibility override
# and explicit <app>_MISSION_DIR values. Relative paths are based on
# MISSION_SOURCE_DIR, as in the cFE mission build.
set(CFS_APP_PATH "$ENV{CFS_APP_PATH}" CACHE STRING
    "Extra search path for code modules")
string(REPLACE ":" ";" CFS_APP_PATH "${CFS_APP_PATH}")
foreach(APP ${CFE_APPS})
  if(NOT DEFINED ${APP}_MISSION_DIR)
    foreach(DIR ${CFS_APP_PATH} ${CFE_APP_SEARCH_PATH}
                ${MISSION_MODULE_SEARCH_PATH} ${${APP}_SEARCH_PATH})
      if(NOT IS_ABSOLUTE "${DIR}")
        set(DIR "${MISSION_SOURCE_DIR}/${DIR}")
      endif()
      if(EXISTS "${DIR}/${APP}/CMakeLists.txt")
        get_filename_component(${APP}_MISSION_DIR "${DIR}/${APP}" ABSOLUTE)
        break()
      endif()
    endforeach()
  endif()
  if(NOT DEFINED ${APP}_MISSION_DIR)
    message(FATAL_ERROR
      "cFE: application '${APP}' not found; searched CFS_APP_PATH (${CFS_APP_PATH}), "
      "CFE_APP_SEARCH_PATH (${CFE_APP_SEARCH_PATH}), "
      "MISSION_MODULE_SEARCH_PATH (${MISSION_MODULE_SEARCH_PATH}) and "
      "${APP}_SEARCH_PATH (${${APP}_SEARCH_PATH}) relative to ${MISSION_SOURCE_DIR}")
  endif()
endforeach()
set(MISSION_APPS ${CFE_APPS})
list(APPEND MISSION_DEPS ${MISSION_APPS})

# As in the arch build, the global build options see the applications
# (MISSION_APPS, <app>_MISSION_DIR). arch_build_custom.cmake is not used:
# its flags are for cFE's own toolchains, Zephyr sets the flags here.
include(${MISSION_DEFS}/global_build_options.cmake OPTIONAL)


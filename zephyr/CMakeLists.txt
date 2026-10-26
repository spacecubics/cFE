if(CONFIG_CFS_CFE)
  # cFE normally builds through its own mission build (host side, config
  # headers and tools) and one arch build per CPU (cmake/mission_build.cmake,
  # cmake/arch_build.cmake). Here Zephyr owns the build, so this file does
  # the parts of both that a single Zephyr image needs, reusing the cFE
  # module listfiles where it can. The cmake/ includes keep the same scope
  # and execution order; their headers identify the upstream origins.

  set(CFE_SOURCE_DIR ${ZEPHYR_CURRENT_MODULE_DIR})
  set(CFE_ZEPHYR_DIR ${CMAKE_CURRENT_LIST_DIR})
  set(CFE_EDS_ENABLED OFF)
  set(ENABLE_UNIT_TESTS OFF)

  include(${CFE_ZEPHYR_DIR}/cmake/mission.cmake)

  include(${CFE_ZEPHYR_DIR}/cmake/configuration.cmake)

  # Core modules, as process_arch() in arch_build.cmake. OSAL and the PSP
  # are Zephyr modules of their own.
  include_directories(${MISSION_BINARY_DIR}/inc)

  # TIME uses gmtime_r, which strict ISO C mode does not declare.
  add_definitions(-D_POSIX_C_SOURCE=200809L)

  if(NOT TARGET psp)
    add_library(psp ALIAS psp-generic-zephyr)
  endif()

  foreach(DEP ${MISSION_CORE_INTERFACES} ${MISSION_CORE_MODULES})
    if(NOT DEP MATCHES "^(osal|psp)$")
      add_subdirectory(${${DEP}_MISSION_DIR} ${DEP})
    endif()
  endforeach()

  target_include_directories(core_api INTERFACE ${MISSION_BINARY_DIR}/inc)

  foreach(DEP ${MISSION_CORE_MODULES})
    if(NOT DEP MATCHES "^(osal|psp)$")
      target_link_libraries(${DEP} PRIVATE zephyr_interface)
      add_dependencies(${DEP} zephyr_generated_headers)
      zephyr_append_cmake_library(${DEP})
    endif()
  endforeach()
  add_dependencies(config cfeconfig_platformdata)

  include(${CFE_ZEPHYR_DIR}/cmake/tables.cmake)

  # Applications, as process_arch() in arch_build.cmake
  foreach(APP ${CFE_APPS})
    add_subdirectory(${${APP}_MISSION_DIR} apps/${APP})
    # add_cfe_app() links core_api with the plain signature.
    target_link_libraries(${APP} zephyr_interface)
    add_dependencies(${APP} zephyr_generated_headers)
    zephyr_append_cmake_library(${APP})
  endforeach()

  include(${CFE_ZEPHYR_DIR}/cmake/metadata.cmake)

  include(${CFE_ZEPHYR_DIR}/cmake/target.cmake)

  include(${CFE_ZEPHYR_DIR}/cmake/filesystem.cmake)

  add_library(cfe_target STATIC
    ${CFE_TARGET_SOURCES}
    ${MISSION_BINARY_DIR}/src/cfe_mission_strings.c
    ${MISSION_BINARY_DIR}/src/cfe_module_version_table.c
    ${MISSION_BINARY_DIR}/src/cfe_build_env_table.c
    ${MISSION_BINARY_DIR}/src/cfe_psp_module_list.c
    ${MISSION_BINARY_DIR}/src/cfe_static_module_list.c
    ${CFE_SOURCE_DIR}/cmake/target/src/target_config.c
  )
  target_compile_definitions(cfe_target PRIVATE
    CFE_DEFAULT_MODULE_EXTENSION="${CMAKE_SHARED_MODULE_SUFFIX}"
    CFE_DEFAULT_CORE_FILENAME="${KERNEL_ELF_NAME}"
    CFE_CPU_NAME_VALUE="${TGTNAME}"
    CFE_SPACECRAFT_ID_VALUE=${SPACECRAFT_ID}
    CFE_CPU_ID_VALUE=${CFE_CPU_ID}
  )
  target_link_libraries(cfe_target PRIVATE core_private zephyr_interface)
  add_dependencies(cfe_target zephyr_generated_headers cfe-module-version cfe-build-env)
  target_include_directories(cfe_target PRIVATE
    ${CFE_ZEPHYR_DIR}/src
    ${ZEPHYR_OSAL_MODULE_DIR}/src/bsp/shared/inc  # bsp-impl.h
  )
  get_property(CF_FILE_TARGETS GLOBAL PROPERTY CFE_CF_FILE_TARGETS)
  if(CF_FILE_TARGETS)
    add_dependencies(cfe_target ${CF_FILE_TARGETS})
  endif()
  foreach(NAME ${CF_FILES})
    generate_inc_file_for_target(cfe_target ${CFE_CF_DIR}/${NAME} ${MISSION_BINARY_DIR}/inc/cf/${NAME}.inc)
  endforeach()

  zephyr_append_cmake_library(cfe_target)

  add_library(cfe_public_api INTERFACE)
  target_link_libraries(cfe_public_api INTERFACE core_api)
  set_property(GLOBAL APPEND PROPERTY ZEPHYR_INTERFACE_LIBS cfe_public_api)
endif()

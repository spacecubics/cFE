if(CONFIG_CFS_CFE)
  # cFE normally builds through its own mission build (host side, config
  # headers and tools) and one arch build per CPU (cmake/mission_build.cmake,
  # cmake/arch_build.cmake). Here Zephyr owns the build, so this file does
  # the parts of both that a single Zephyr image needs, reusing the cFE
  # module listfiles where it can.

  set(CFE_SOURCE_DIR ${ZEPHYR_CURRENT_MODULE_DIR})
  set(CFE_EDS_ENABLED OFF)
  set(ENABLE_UNIT_TESTS OFF)

  # The cFE sample mission definitions are the usual starting point for a
  # mission's own <mission>_defs directory.
  set(CFE_MISSION_DEFS "${CFE_SOURCE_DIR}/cmake/sample_defs" CACHE PATH
      "cFE mission definitions directory")

  # Both cFE builds write generated files to inc/ and src/ below
  # CMAKE_BINARY_DIR. Keep them in this module's build directory.
  set(CMAKE_BINARY_DIR ${CMAKE_CURRENT_BINARY_DIR})
  set(MISSION_BINARY_DIR ${CMAKE_CURRENT_BINARY_DIR})
  set(MISSION_SOURCE_DIR ${APPLICATION_SOURCE_DIR})
  set(MISSION_DEFS ${CFE_MISSION_DEFS})
  get_filename_component(MISSIONCONFIG ${MISSION_DEFS} NAME)
  string(REGEX REPLACE "_defs$" "" MISSIONCONFIG ${MISSIONCONFIG})
  set(MISSION_NAME ${CONFIG_CFS_CFE_MISSION_NAME})
  set(TARGETSYSTEM zephyr)
  set(TGTNAME ${CONFIG_CFS_CFE_CPU_NAME})
  set(BUILD_CONFIG default ${TGTNAME})
  file(MAKE_DIRECTORY ${MISSION_BINARY_DIR}/inc ${MISSION_BINARY_DIR}/src)

  include(${CFE_SOURCE_DIR}/cmake/global_functions.cmake)
  include(${CFE_SOURCE_DIR}/cmake/arch_build.cmake)
  include(${CFE_SOURCE_DIR}/cmake/mission_defaults.cmake)
  # arch_build_custom.cmake is not used: its flags are for cFE's own
  # toolchains, Zephyr sets the flags here.
  include(${MISSION_DEFS}/global_build_options.cmake OPTIONAL)

  # Header checks are a separate cFE build target, not part of the image.
  function(cfs_app_check_intf MODULE_NAME)
  endfunction()

  set(osal_MISSION_DIR ${ZEPHYR_OSAL_MODULE_DIR})
  set(psp_MISSION_DIR ${ZEPHYR_PSP_MODULE_DIR})
  set(MISSION_DEPS ${MISSION_CORE_INTERFACES} ${MISSION_CORE_MODULES})
  foreach(DEP ${MISSION_DEPS})
    if(NOT DEFINED ${DEP}_MISSION_DIR)
      set(${DEP}_MISSION_DIR ${CFE_SOURCE_DIR}/modules/${DEP})
    endif()
  endforeach()

  # Mission scope configuration headers. config/mission_build.cmake also
  # adds the host tool of the mission build, so generate its config IDs
  # here instead.
  set(IS_CFS_ARCH_BUILD FALSE)
  foreach(DEP ${MISSION_DEPS})
    if(NOT DEP STREQUAL "config")
      include(${${DEP}_MISSION_DIR}/mission_build.cmake OPTIONAL)
    endif()
  endforeach()

  set(CFE_CONFIG_IDS)
  include(${config_MISSION_DIR}/config_ids_base.cmake)
  include(${config_MISSION_DIR}/tool/config_ids_dynamic.cmake)
  include(${MISSION_DEFS}/config_ids_custom.cmake OPTIONAL)
  set(GENERATED_ID_MACRO_LIST)
  set(GENERATED_CONSTANT_DEFINE_LIST)
  foreach(CFGID ${CFE_CONFIG_IDS})
    list(APPEND GENERATED_ID_MACRO_LIST "CFE_CONFIGID_DEFINE(${CFGID})\n")
    list(APPEND GENERATED_CONSTANT_DEFINE_LIST
         "#define CFE_CONFIGID_${CFGID} CFE_CONFIGID_FROM_OFFSET(${CFGID})\n")
  endforeach()
  string(CONCAT GENERATED_ID_MACRO_LIST ${GENERATED_ID_MACRO_LIST})
  string(CONCAT GENERATED_CONSTANT_DEFINE_LIST ${GENERATED_CONSTANT_DEFINE_LIST})
  foreach(CFGFILE inc/cfe_configid_offset.h src/cfe_configid_nametable.c inc/cfe_config_ids.h)
    get_filename_component(CFGNAME ${CFGFILE} NAME)
    configure_file(${config_MISSION_DIR}/cmake/${CFGNAME}.in ${MISSION_BINARY_DIR}/${CFGFILE} @ONLY)
  endforeach()

  # Platform scope configuration headers, as prepare() in arch_build.cmake
  set(IS_CFS_ARCH_BUILD TRUE)
  setup_platform_msgids()
  foreach(DEP ${MISSION_DEPS})
    include(${${DEP}_MISSION_DIR}/arch_build.cmake OPTIONAL)
  endforeach()

  # The config module tables need the platform data that the mission build
  # extracts from cfe_platform_cfg.h with a tool that runs on the build host.
  set(SYM_PREFIX CFECONFIG_PLATFORMDATA)
  set(PLATFORM_OBJ_NAMES "CFE_PLATFORM(${TARGETSYSTEM})\n")
  configure_file(${config_MISSION_DIR}/tool/cmake/cfe_platform_list.c.in
                 ${MISSION_BINARY_DIR}/src/cfe_platform_list.c)

  file(GENERATE OUTPUT ${MISSION_BINARY_DIR}/cfeconfig_tool_settings.cmake CONTENT
"set(CFE_CONFIG_DIR \"${config_MISSION_DIR}\")
set(MAP_ENTRY_LIST ${SYM_PREFIX}_${TARGETSYSTEM})
set(GENERATED_SOURCES
    \"${MISSION_BINARY_DIR}/src/cfe_configid_nametable.c\"
    \"${MISSION_BINARY_DIR}/src/cfe_platform_list.c\")
set(INCLUDE_DIRS
    \"${MISSION_BINARY_DIR}/inc\"
    \"${core_api_MISSION_DIR}/fsw/inc\"
    \"${es_MISSION_DIR}/fsw/inc\"
    \"${evs_MISSION_DIR}/fsw/inc\"
    \"${fs_MISSION_DIR}/fsw/inc\"
    \"${sb_MISSION_DIR}/fsw/inc\"
    \"${tbl_MISSION_DIR}/fsw/inc\"
    \"${time_MISSION_DIR}/fsw/inc\"
    \"$<TARGET_PROPERTY:psp_public_api,INTERFACE_INCLUDE_DIRECTORIES>\")
")

  include(ExternalProject)
  set(CFECONFIG_TOOL ${MISSION_BINARY_DIR}/cfeconfig_tool/cfeconfig_platformdata_tool)
  ExternalProject_Add(cfeconfig_tool
    SOURCE_DIR ${CMAKE_CURRENT_LIST_DIR}/cfeconfig_tool
    BINARY_DIR ${MISSION_BINARY_DIR}/cfeconfig_tool
    CMAKE_ARGS -DCFECONFIG_TOOL_SETTINGS=${MISSION_BINARY_DIR}/cfeconfig_tool_settings.cmake
    INSTALL_COMMAND ""
    BUILD_ALWAYS TRUE
    BUILD_BYPRODUCTS ${CFECONFIG_TOOL}
  )

  set(PLATFORM_DATA ${MISSION_BINARY_DIR}/src/cfeconfig_platformdata_${TARGETSYSTEM})
  add_custom_command(
    OUTPUT ${PLATFORM_DATA}.c
    COMMAND ${CFECONFIG_TOOL} initcode ${TARGETSYSTEM} > ${PLATFORM_DATA}.c
    DEPENDS cfeconfig_tool ${CFECONFIG_TOOL}
  )
  add_custom_command(
    OUTPUT ${PLATFORM_DATA}.list
    COMMAND ${CFECONFIG_TOOL} entrylist ${TARGETSYSTEM} > ${PLATFORM_DATA}.list
    DEPENDS cfeconfig_tool ${CFECONFIG_TOOL}
  )
  add_custom_target(cfeconfig_platformdata DEPENDS ${PLATFORM_DATA}.c ${PLATFORM_DATA}.list)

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

  # Build information, as generate_build_version_templates() in
  # mission_build.cmake. The tables are refreshed on every build.
  string(CONCAT GENERATED_FILE_HEADER
      "/* This file is auto-generated from CMake build system.  Do not manually edit! */\n"
      "#include \"target_config.h\"\n"
      "const CFE_ConfigKeyValue_t @CFE_KEYVALUE_TABLE_NAME@[] = {\n"
  )
  string(CONCAT GENERATED_FILE_TRAILER
      "{ NULL, NULL } /* End of list */\n"
      "};\n"
      "/* End of file */\n"
  )
  set(GENERATED_FILE_CONTENT)
  foreach(VAR BUILDDATE BUILDUSER BUILDHOST)
    list(APPEND GENERATED_FILE_CONTENT "{ \"${VAR}\", \"@${VAR}@\" },")
  endforeach()
  string(REPLACE ";" "\n" GENERATED_FILE_CONTENT "${GENERATED_FILE_CONTENT}")
  configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/cfe_build_env.in)

  set(GENERATED_FILE_CONTENT)
  foreach(DEP "MISSION" ${MISSION_DEPS})
    list(APPEND GENERATED_FILE_CONTENT "{ \"${DEP}\", @${DEP}_VERSION@ },")
  endforeach()
  string(REPLACE ";" "\n" GENERATED_FILE_CONTENT "${GENERATED_FILE_CONTENT}")
  configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/cfe_module_version.in)

  set(GENERATED_FILE_HEADER "/* Automatically generated from CMake build system */")
  string(CONCAT GENERATED_FILE_CONTENT
      "const char CFE_MISSION_NAME[] = \"${MISSION_NAME}\";\n"
      "const char CFE_MISSION_CONFIG[] = \"${MISSIONCONFIG}\";\n"
  )
  set(GENERATED_FILE_TRAILER "/* End of file */")
  configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/src/cfe_mission_strings.c)

  # generate_git_module_version.cmake reads the mission variables from here
  set(MISSION_VARCACHE)
  foreach(VARL MISSION_NAME MISSION_SOURCE_DIR MISSION_DEPS)
    string(APPEND MISSION_VARCACHE "${VARL}\n${${VARL}}\n")
  endforeach()
  foreach(DEP ${MISSION_DEPS})
    string(APPEND MISSION_VARCACHE "${DEP}_MISSION_DIR\n${${DEP}_MISSION_DIR}\n")
  endforeach()
  file(WRITE ${MISSION_BINARY_DIR}/mission_vars.cache "${MISSION_VARCACHE}")

  if(EXISTS "${MISSION_DEFS}/generate_module_version.cmake")
    set(VERSION_SCRIPT "${MISSION_DEFS}/generate_module_version.cmake")
  else()
    set(VERSION_SCRIPT "${CFE_SOURCE_DIR}/cmake/generate_git_module_version.cmake")
  endif()

  add_custom_target(cfe-module-version
    COMMAND ${CMAKE_COMMAND} -D BIN=${MISSION_BINARY_DIR} -P ${VERSION_SCRIPT}
    BYPRODUCTS ${MISSION_BINARY_DIR}/src/cfe_module_version_table.c
    WORKING_DIRECTORY ${MISSION_SOURCE_DIR}
    VERBATIM
  )
  add_custom_target(cfe-build-env
    COMMAND ${CMAKE_COMMAND} -D BIN=${MISSION_BINARY_DIR}
            -P ${CFE_SOURCE_DIR}/cmake/generate_build_env.cmake
    BYPRODUCTS ${MISSION_BINARY_DIR}/src/cfe_build_env_table.c
    WORKING_DIRECTORY ${MISSION_SOURCE_DIR}
    VERBATIM
  )

  # Target configuration, as cmake/target/CMakeLists.txt. Zephyr links the
  # image, and OS_STATIC_SYMBOL_TABLE stays with the application.
  string(CONCAT GENERATED_FILE_HEADER
      "/* This file is auto-generated from CMake build system.  Do not manually edit! */\n"
      "#include \"target_config.h\"\n"
  )
  string(CONCAT GENERATED_FILE_TRAILER
      "/* End of file */\n"
  )
  string(CONCAT GENERATED_FILE_CONTENT
      "const CFE_StaticModuleLoadEntry_t CFE_PSP_MODULE_LIST[] = {\n"
      "{ NULL } /* End of list */\n"
      "};\n"
  )
  configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/src/cfe_psp_module_list.c)

  set(GENERATED_ENTRIES_CORE_MODULES)
  set(GENERATED_ENTRIES_CORE_OBJTAB)
  set(GENERATED_ENTRIES_CORE_EXTERNS)
  foreach(DEP core_api ${MISSION_CORE_MODULES})
    list(APPEND GENERATED_ENTRIES_CORE_MODULES "{ \"${DEP}\" },\n")
    get_target_property(MODULE_SOURCES ${DEP} SOURCES)
    foreach(SRC ${MODULE_SOURCES})
      if(SRC MATCHES "_objtab\\.c$")
        string(TOUPPER "CFE_${DEP}" ENTRY_NAME)
        list(APPEND GENERATED_ENTRIES_CORE_EXTERNS
             "extern Target_ObjectTable_t ${ENTRY_NAME}_ModuleEntry\;\n")
        list(APPEND GENERATED_ENTRIES_CORE_OBJTAB "&${ENTRY_NAME}_ModuleEntry,\n")
        break()
      endif()
    endforeach()
  endforeach()

  string(CONCAT GENERATED_FILE_HEADER
      "/* This file is auto-generated from CMake build system.  Do not manually edit! */\n"
      "#include \"target_config.h\"\n"
      "#include \"target_objtab.h\"\n"
      "\n"
      ${GENERATED_ENTRIES_CORE_EXTERNS}
  )
  string(CONCAT GENERATED_FILE_CONTENT
      "CFE_ConfigName_t CFE_CORE_MODULE_LIST[] = {\n"
      ${GENERATED_ENTRIES_CORE_MODULES}
      "{ NULL } /* End of list */\n"
      "};\n"
      "CFE_ConfigName_t CFE_STATIC_APP_LIST[] = {\n"
      "{ NULL } /* End of list */\n"
      "};\n"
      "const Target_ObjectTable_t * const CFE_CORE_MODULE_OBJTAB[] = {\n"
      ${GENERATED_ENTRIES_CORE_OBJTAB}
      "NULL /* End of list */\n"
      "};\n"
  )
  configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/src/cfe_static_module_list.c)

  add_library(cfe_target STATIC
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
    CFE_SPACECRAFT_ID_VALUE=${CONFIG_CFS_CFE_SPACECRAFT_ID}
    CFE_CPU_ID_VALUE=${CONFIG_CFS_CFE_CPU_ID}
  )
  target_link_libraries(cfe_target PRIVATE core_private zephyr_interface)
  add_dependencies(cfe_target zephyr_generated_headers cfe-module-version cfe-build-env)

  zephyr_append_cmake_library(cfe_target)

  add_library(cfe_public_api INTERFACE)
  target_link_libraries(cfe_public_api INTERFACE core_api)
  set_property(GLOBAL APPEND PROPERTY ZEPHYR_INTERFACE_LIBS cfe_public_api)
endif()

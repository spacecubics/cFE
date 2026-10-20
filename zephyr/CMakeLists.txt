if(CONFIG_CFS_CFE)
  # cFE normally builds through its own mission build (host side, config
  # headers and tools) and one arch build per CPU (cmake/mission_build.cmake,
  # cmake/arch_build.cmake). Here Zephyr owns the build, so this file does
  # the parts of both that a single Zephyr image needs, reusing the cFE
  # module listfiles where it can.

  set(CFE_SOURCE_DIR ${ZEPHYR_CURRENT_MODULE_DIR})
  set(CFE_ZEPHYR_DIR ${CMAKE_CURRENT_LIST_DIR})
  set(CFE_EDS_ENABLED OFF)
  set(ENABLE_UNIT_TESTS OFF)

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
  include(${CFE_SOURCE_DIR}/cmake/mission_defaults.cmake)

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
  # this CPU in targets.cmake (see above). Each one is looked up in
  # CFE_APP_SEARCH_PATH unless <app>_MISSION_DIR is set. The application
  # sets these before find_package(Zephyr).
  if(NOT DEFINED CFE_APP_SEARCH_PATH)
    set(CFE_APP_SEARCH_PATH ${WEST_TOPDIR}/modules/apps)
  endif()
  foreach(APP ${CFE_APPS})
    if(NOT DEFINED ${APP}_MISSION_DIR)
      foreach(DIR ${CFE_APP_SEARCH_PATH})
        if(EXISTS ${DIR}/${APP}/CMakeLists.txt)
          set(${APP}_MISSION_DIR ${DIR}/${APP})
          break()
        endif()
      endforeach()
    endif()
    if(NOT DEFINED ${APP}_MISSION_DIR)
      message(FATAL_ERROR
        "cFE: application '${APP}' not found in CFE_APP_SEARCH_PATH (${CFE_APP_SEARCH_PATH})")
    endif()
  endforeach()
  set(MISSION_APPS ${CFE_APPS})
  list(APPEND MISSION_DEPS ${MISSION_APPS})

  # As in the arch build, the global build options see the applications
  # (MISSION_APPS, <app>_MISSION_DIR). arch_build_custom.cmake is not used:
  # its flags are for cFE's own toolchains, Zephyr sets the flags here.
  include(${MISSION_DEFS}/global_build_options.cmake OPTIONAL)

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

  # Files the image writes to the /cf volume at boot (cfe_cf_files.c): the
  # ES startup script and the table files. They are collected in cf/ with
  # their names on the target.
  set(CFE_CF_DIR ${MISSION_BINARY_DIR}/cf)
  file(MAKE_DIRECTORY ${CFE_CF_DIR})

  # Tables, as the elf2cfetbl table tool does in a mission build: compile
  # the table source for the target, then convert the object file with
  # elf2cfetbl, which runs on the build host.
  set(CFE_BUILD_TABLES TRUE)
  if(NOT DEFINED CFE_ELF2CFETBL_DIR)
    set(CFE_ELF2CFETBL_DIR ${WEST_TOPDIR}/modules/tools/elf2cfetbl)
  endif()
  set(ELF2CFETBL ${MISSION_BINARY_DIR}/elf2cfetbl/elf2cfetbl)

  # add_cfe_tables() passes INSTALL_SUBDIR "", which must not swallow the
  # source file that follows it.
  if(POLICY CMP0174)
    cmake_policy(SET CMP0174 NEW)
  endif()
  function(do_add_cfe_tables_impl TABLE_FQNAME)
    cmake_parse_arguments(PARSE_ARGV 1 TBL "" "APP_NAME;TARGET_NAME;INSTALL_SUBDIR" "")

    if(NOT TARGET elf2cfetbl_tool)
      if(NOT EXISTS ${CFE_ELF2CFETBL_DIR}/elf2cfetbl.c)
        message(FATAL_ERROR
          "cFE: ${TBL_APP_NAME} has tables, but there is no elf2cfetbl in "
          "CFE_ELF2CFETBL_DIR '${CFE_ELF2CFETBL_DIR}'")
      endif()
      ExternalProject_Add(elf2cfetbl_tool
        SOURCE_DIR ${CFE_ZEPHYR_DIR}/elf2cfetbl_tool
        BINARY_DIR ${MISSION_BINARY_DIR}/elf2cfetbl
        CMAKE_ARGS -DCFECONFIG_TOOL_SETTINGS=${MISSION_BINARY_DIR}/cfeconfig_tool_settings.cmake
                   -DELF2CFETBL_DIR=${CFE_ELF2CFETBL_DIR}
        INSTALL_COMMAND ""
        BUILD_ALWAYS TRUE
        BUILD_BYPRODUCTS ${ELF2CFETBL}
      )
    endif()

    foreach(SRC ${TBL_UNPARSED_ARGUMENTS})
      get_filename_component(SRC_NAME ${SRC} NAME)
      get_filename_component(TBL_NAME ${SRC} NAME_WE)

      # A mission may replace the table source in its mission definitions.
      cfe_locate_implementation_file(TBL_SRC "${SRC_NAME}"
        FALLBACK_FILE "${CMAKE_CURRENT_SOURCE_DIR}/${SRC}"
        PREFIX "${TBL_TARGET_NAME}"
        SUBDIR tables
      )

      set(TBL_OBJ tblobj_${TBL_APP_NAME}_${TBL_NAME})
      add_library(${TBL_OBJ} OBJECT ${TBL_SRC})
      target_compile_definitions(${TBL_OBJ} PRIVATE
        CFE_TABLE_BUILD
        CFE_CPU_NAME=${TBL_TARGET_NAME}
        CFE_TABLE_NAME=${TBL_NAME}
      )
      target_link_libraries(${TBL_OBJ} PRIVATE zephyr_interface core_api ${TBL_APP_NAME}.table)
      add_dependencies(${TBL_OBJ} zephyr_generated_headers)

      # elf2cfetbl names its output after the target file name in the
      # table's CFE_TBL_FILEDEF, which by convention is <source name>.tbl.
      add_custom_command(
        OUTPUT ${CFE_CF_DIR}/${TBL_NAME}.tbl
        COMMAND ${ELF2CFETBL} -p${CFE_CPU_ID} -s${SPACECRAFT_ID}
                $<TARGET_OBJECTS:${TBL_OBJ}> ${CFE_CF_DIR}/
        DEPENDS elf2cfetbl_tool $<TARGET_OBJECTS:${TBL_OBJ}>
        VERBATIM
      )
      add_custom_target(${TBL_OBJ}_tbl DEPENDS ${CFE_CF_DIR}/${TBL_NAME}.tbl)
      set_property(GLOBAL APPEND PROPERTY CFE_CF_FILES ${TBL_NAME}.tbl)
      set_property(GLOBAL APPEND PROPERTY CFE_CF_FILE_TARGETS ${TBL_OBJ}_tbl)
    endforeach()
  endfunction()

  # Applications, as process_arch() in arch_build.cmake
  foreach(APP ${CFE_APPS})
    add_subdirectory(${${APP}_MISSION_DIR} apps/${APP})
    # add_cfe_app() links core_api with the plain signature.
    target_link_libraries(${APP} zephyr_interface)
    add_dependencies(${APP} zephyr_generated_headers)
    zephyr_append_cmake_library(${APP})
  endforeach()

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

  set(GENERATED_ENTRIES_STATIC_APPS)
  foreach(APP ${CFE_APPS})
    list(APPEND GENERATED_ENTRIES_STATIC_APPS "{ \"${APP}\" },\n")
  endforeach()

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
      ${GENERATED_ENTRIES_STATIC_APPS}
      "{ NULL } /* End of list */\n"
      "};\n"
      "const Target_ObjectTable_t * const CFE_CORE_MODULE_OBJTAB[] = {\n"
      ${GENERATED_ENTRIES_CORE_OBJTAB}
      "NULL /* End of list */\n"
      "};\n"
  )
  configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/src/cfe_static_module_list.c)

  # The ES startup script. Its entry points and cFE names also make up
  # OS_STATIC_SYMBOL_TABLE, through which ES finds the entry points of the
  # applications linked into the image. A mission build generates the table
  # from the target's STATIC_SYMLIST instead.
  if(CFE_APPS AND NOT DEFINED CFE_ES_STARTUP_SCRIPT)
    set(CFE_ES_STARTUP_SCRIPT ${MISSION_DEFS}/${TGTNAME}_cfe_es_startup.scr)
  endif()

  set(CFE_TARGET_SOURCES)
  set(GENERATED_EXTERNS)
  set(GENERATED_KEYVALS)
  if(DEFINED CFE_ES_STARTUP_SCRIPT)
    configure_file(${CFE_ES_STARTUP_SCRIPT} ${CFE_CF_DIR}/cfe_es_startup.scr COPYONLY)
    set_property(GLOBAL APPEND PROPERTY CFE_CF_FILES cfe_es_startup.scr)

    # Lines are "type, file, entry point, cFE name, ...;" up to a line
    # starting with '!'. The ';' terminators would split CMake lists.
    file(READ ${CFE_ES_STARTUP_SCRIPT} SCRIPT)
    string(REPLACE ";" "" SCRIPT "${SCRIPT}")
    string(REPLACE "\n" ";" SCRIPT "${SCRIPT}")
    foreach(LINE ${SCRIPT})
      string(STRIP "${LINE}" LINE)
      if(LINE MATCHES "^!")
        break()
      endif()
      string(REPLACE "," ";" FIELDS "${LINE}")
      list(LENGTH FIELDS NUM_FIELDS)
      if(NUM_FIELDS LESS 4)
        continue()
      endif()
      list(GET FIELDS 2 SYM_NAME)
      list(GET FIELDS 3 SYM_MODULE)
      string(STRIP "${SYM_NAME}" SYM_NAME)
      string(STRIP "${SYM_MODULE}" SYM_MODULE)
      if(SYM_NAME STREQUAL "NULL")
        continue()
      endif()
      string(APPEND GENERATED_EXTERNS "extern void ${SYM_NAME}(void)\;\n")
      string(APPEND GENERATED_KEYVALS "{ \"${SYM_NAME}\", ${SYM_NAME}, \"${SYM_MODULE}\" },\n")
    endforeach()
  endif()

  # Symbols that are not entry points of the startup script, as the target's
  # STATIC_SYMLIST in a mission build: "symbol,module" entries from
  # CFE_STATIC_SYMLIST, or else <cpu>_STATIC_SYMLIST in targets.cmake. They
  # let OS_ModuleLoad() and OS_SymbolLookup() find modules that an
  # application loads itself, such as the protocol modules of SBN. As in the
  # mission build, every symbol is declared as a function, also data.
  foreach(CFSSYM ${CFE_STATIC_SYMLIST})
    string(REPLACE "," ";" CFSSYM "${CFSSYM}")
    list(GET CFSSYM 0 SYM_NAME)
    list(GET CFSSYM 1 SYM_MODULE)
    string(APPEND GENERATED_EXTERNS "extern void ${SYM_NAME}(void)\;\n")
    string(APPEND GENERATED_KEYVALS "{ \"${SYM_NAME}\", ${SYM_NAME}, \"${SYM_MODULE}\" },\n")
  endforeach()

  if(DEFINED CFE_ES_STARTUP_SCRIPT OR CFE_STATIC_SYMLIST)
    # Replaces the OSAL BSP default table, so its entries are repeated here.
    string(CONCAT GENERATED_FILE_HEADER
        "/* This file is auto-generated from CMake build system.  Do not manually edit! */\n"
        "#include \"osapi-module.h\"\n"
        "#include \"bsp-impl.h\"\n"
        "\n"
        ${GENERATED_EXTERNS}
    )
    string(CONCAT GENERATED_FILE_CONTENT
        "OS_static_symbol_record_t OS_STATIC_SYMBOL_TABLE[] = {\n"
        "{ \"OS_Application_Startup\", OS_Application_Startup, \"OSAL_BSP\" },\n"
        "{ \"OS_Application_Run\", OS_Application_Run, \"OSAL_BSP\" },\n"
        ${GENERATED_KEYVALS}
        "{ NULL, NULL, NULL } /* End of list */\n"
        "};\n"
    )
    configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/src/cfe_static_symbol_list.c)
    list(APPEND CFE_TARGET_SOURCES ${MISSION_BINARY_DIR}/src/cfe_static_symbol_list.c)
  endif()

  # The /cf files are embedded in the image, see cfe_cf_files.c.
  get_property(CF_FILES GLOBAL PROPERTY CFE_CF_FILES)
  if(CF_FILES)
    set(GENERATED_FILE_HEADER
        "/* This file is auto-generated from CMake build system.  Do not manually edit! */\n#include \"cfe_cf_files.h\"\n")
    set(CF_FILE_DATA)
    set(CF_FILE_ENTRIES)
    set(INDEX 0)
    foreach(NAME ${CF_FILES})
      string(APPEND CF_FILE_DATA
          "static const uint8_t cf_file_${INDEX}[] = {\n#include \"cf/${NAME}.inc\"\n}\;\n")
      string(APPEND CF_FILE_ENTRIES
          "{ \"${NAME}\", cf_file_${INDEX}, sizeof(cf_file_${INDEX}) },\n")
      math(EXPR INDEX "${INDEX} + 1")
    endforeach()
    string(CONCAT GENERATED_FILE_CONTENT
        ${CF_FILE_DATA}
        "const struct cfe_cf_file cfe_cf_files[] = {\n"
        ${CF_FILE_ENTRIES}
        "};\n"
        "const size_t cfe_cf_file_count = ${INDEX};\n"
    )
    set(GENERATED_FILE_TRAILER "/* End of file */")
    configure_file(${CFE_SOURCE_DIR}/cmake/cfe_generated_file.h.in ${MISSION_BINARY_DIR}/src/cfe_cf_file_list.c)
    list(APPEND CFE_TARGET_SOURCES
      ${MISSION_BINARY_DIR}/src/cfe_cf_file_list.c
      ${CFE_ZEPHYR_DIR}/src/cfe_cf_files.c
    )
  endif()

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

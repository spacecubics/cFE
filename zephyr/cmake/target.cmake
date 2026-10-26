# Module lists and static symbols adapted from cmake/target/CMakeLists.txt.
# Startup-script parsing and OSAL BSP entries are Zephyr integration code.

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


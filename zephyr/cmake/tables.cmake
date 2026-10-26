# Zephyr table-build implementation behind the upstream add_cfe_tables()
# helper. Reuses cFE table-source lookup and the host elf2cfetbl tool.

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


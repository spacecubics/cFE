# Configuration generation adapted from modules/config/mission_build.cmake
# and cmake/arch_build.cmake. Host-tool orchestration is specific to Zephyr.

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
  SOURCE_DIR ${CFE_ZEPHYR_DIR}/cfeconfig_tool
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


# Builds the cFE platform configuration tool for the build host, as
# modules/config/tool/CMakeLists.txt does in the mission build. The Zephyr
# module build passes its paths in CFECONFIG_TOOL_SETTINGS.

cmake_minimum_required(VERSION 3.20.0)
project(cfeconfig_platformdata_tool C)

include(${CFECONFIG_TOOL_SETTINGS})

add_executable(cfeconfig_platformdata_tool
  ${CFE_CONFIG_DIR}/tool/cfeconfig_platformdata_tool.c
  ${CFE_CONFIG_DIR}/tool/cfeconfig_platformdata_table.c
  ${GENERATED_SOURCES}
)

target_compile_definitions(cfeconfig_platformdata_tool PRIVATE
  MAP_ENTRY_LIST=${MAP_ENTRY_LIST}
)

target_include_directories(cfeconfig_platformdata_tool PRIVATE
  ${CFE_CONFIG_DIR}/tool
  ${CFE_CONFIG_DIR}/fsw/inc
  ${INCLUDE_DIRS}
)

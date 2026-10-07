# Builds the elf2cfetbl table tool for the build host. It reads the table
# file definitions with the cFE headers of this build, the same as the
# platform configuration tool, so it takes its include directories from the
# settings that the Zephyr module build passes in CFECONFIG_TOOL_SETTINGS.

cmake_minimum_required(VERSION 3.20.0)
project(elf2cfetbl C)

include(${CFECONFIG_TOOL_SETTINGS})

add_executable(elf2cfetbl ${ELF2CFETBL_DIR}/elf2cfetbl.c)

target_include_directories(elf2cfetbl PRIVATE
  ${ELF2CFETBL_DIR}
  ${INCLUDE_DIRS}
)

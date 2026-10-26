# Zephyr-specific embedding of the startup script and tables into the image
# for installation on the /cf volume at boot.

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


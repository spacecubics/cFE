# Build/version metadata adapted from generate_build_version_templates()
# in cmake/mission_build.cmake. Reuses the upstream templates and scripts.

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


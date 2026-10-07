/*
 * SPDX-License-Identifier: Apache-2.0
 */

#ifndef CFE_CF_FILES_H
#define CFE_CF_FILES_H

#include <stddef.h>
#include <stdint.h>

/* A file the build embedded in the image for the /cf volume */
struct cfe_cf_file
{
    const char    *name;
    const uint8_t *data;
    size_t         size;
};

/* Generated in cfe_cf_file_list.c */
extern const struct cfe_cf_file cfe_cf_files[];
extern const size_t             cfe_cf_file_count;

#endif /* CFE_CF_FILES_H */

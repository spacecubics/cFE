/*
 * SPDX-License-Identifier: Apache-2.0
 */

/*
 * Writes the files the build embedded in the image (the ES startup script
 * and the table files) to the /cf volume before cFE starts. The file
 * systems are mounted at POST_KERNEL, and OSAL's main() runs after this.
 *
 * The PSP maps /cf to CFE_PSP_CF_VIRTUAL_MAPPING, which OSAL resolves
 * against CONFIG_CFS_OSAL_FILESYS_ROOT when it is relative.
 */

#include <errno.h>
#include <stdio.h>
#include <string.h>

#include <zephyr/fs/fs.h>
#include <zephyr/init.h>
#include <zephyr/sys/printk.h>

#include "pspconfig.h"
#include "cfe_cf_files.h"

static int cfe_cf_dir(char *path, size_t size)
{
    const char *map = CFE_PSP_CF_VIRTUAL_MAPPING;
    size_t      root_len;
    int         len;

    if (map[0] == '/')
    {
        len = snprintf(path, size, "%s", map);
    }
    else
    {
        root_len = strlen(CONFIG_CFS_OSAL_FILESYS_ROOT);
        while (root_len > 0 && CONFIG_CFS_OSAL_FILESYS_ROOT[root_len - 1] == '/')
        {
            --root_len;
        }
        while (map[0] == '.' && map[1] == '/')
        {
            map += 2;
        }
        len = snprintf(path, size, "%.*s/%s", (int)root_len, CONFIG_CFS_OSAL_FILESYS_ROOT, map);
    }

    return (len < 0 || (size_t)len >= size) ? -ENAMETOOLONG : 0;
}

static int cfe_cf_write(const char *path, const struct cfe_cf_file *file)
{
    struct fs_dirent entry;
    struct fs_file_t fd;
    ssize_t          written;
    int              rc;

    if (fs_stat(path, &entry) == 0)
    {
        if (!IS_ENABLED(CONFIG_CFS_CFE_CF_FILES_OVERWRITE))
        {
            return 0;
        }
        rc = fs_unlink(path);
        if (rc != 0)
        {
            return rc;
        }
    }

    fs_file_t_init(&fd);
    rc = fs_open(&fd, path, FS_O_CREATE | FS_O_WRITE);
    if (rc != 0)
    {
        return rc;
    }

    written = fs_write(&fd, file->data, file->size);
    rc      = fs_close(&fd);
    if (written < 0)
    {
        return (int)written;
    }
    if ((size_t)written != file->size)
    {
        return -ENOSPC;
    }
    return rc;
}

static int cfe_cf_files_init(void)
{
    char   dir[128];
    char   path[256];
    size_t i;
    int    rc;

    rc = cfe_cf_dir(dir, sizeof(dir));
    if (rc == 0)
    {
        rc = fs_mkdir(dir);
        if (rc == -EEXIST)
        {
            rc = 0;
        }
    }
    if (rc != 0)
    {
        printk("cFE: cannot create the /cf directory: %d\n", rc);
        return 0;
    }

    for (i = 0; i < cfe_cf_file_count; ++i)
    {
        snprintf(path, sizeof(path), "%s/%s", dir, cfe_cf_files[i].name);
        rc = cfe_cf_write(path, &cfe_cf_files[i]);
        if (rc != 0)
        {
            printk("cFE: cannot write %s: %d\n", path, rc);
        }
    }

    return 0;
}

SYS_INIT(cfe_cf_files_init, APPLICATION, 0);

/*
 * H Navigator Pulse
 * Safe-C implementation (C)
 *
 * Copyright (c) 2026 Harmonious Platform Systems
 * https://www.freedompublishersunion.net
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at http://mozilla.org/MPL/2.0/.
 */


#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <string.h>
#include <signal.h>
#include <poll.h>
#include <errno.h>
#include <limits.h>

#define TIMEOUT_MS 30000
#define KEY_DIR "/tmp/1V/sys/ctrl/strgctrl0/strgpri0/vfunit0-drive_C/"

/* --- Checked wrappers around unannotated POSIX/libc calls --- */

__unsafe static int safe_mkfifo(const char *__null_terminated path, mode_t mode)
{
    return mkfifo(path, mode);
}

static int safe_poll_single(struct pollfd *pfd, int timeout_ms)
{
    __unsafe {
        return poll(pfd, 1, timeout_ms);
    }
}

static ssize_t safe_read(int fd, char *__counted_by(len) buf, size_t len)
{
    __unsafe {
        return read(fd, buf, len);
    }
}

static int safe_streq(const char *__null_terminated a,
                      const char *__null_terminated b)
{
    const char *__null_terminated pa = a;
    const char *__null_terminated pb = b;
    while (*pa != '\0' && *pb != '\0') {
        if (*pa != *pb) {
            return 0;
        }
        pa++;
        pb++;
    }
    return *pa == *pb;
}

/*
 * Securely destroy a file.
 */
void secure_shred(const char *__null_terminated filepath)
{
    FILE *fp = fopen(filepath, "r+");

    if (!fp) {
        printf("[*] Keys are already destroyed or missing: %s\n", filepath);
        return;
    }

    if (fseek(fp, 0, SEEK_END) == 0) {
        long file_size = ftell(fp);
        rewind(fp);

        if (file_size > 0) {
            char zero_chunk[4096] = {0};
            long remaining = file_size;

            while (remaining > 0) {
                size_t to_write = (remaining < (long)sizeof(zero_chunk))
                                      ? (size_t)remaining
                                      : sizeof(zero_chunk);
                if (fwrite(zero_chunk, 1, to_write, fp) != to_write) {
                    break;
                }
                remaining -= (long)to_write;
            }
            fflush(fp);
            fsync(fileno(fp));
        }
    }

    fclose(fp);
    unlink(filepath);

    printf("[+] Securely removed: %s\n", filepath);
}

/*
 * Emergency flatline handler.
 */
void handle_flatline(pid_t h_nav_pgid,
                     const char *__null_terminated pulse_name,
                     const char *__null_terminated fifo_path)
{
    printf("\n[!!!] %s PULSE FLATLINE DETECTED [!!!]\n", pulse_name);

    static const char *const __null_terminated key_files[] = {
        "h_navigator_auth_tmp_a",
        "h_navigator_auth_tmp_b",
        "h_navigator_auth_tmp_c",
        "h_navigator_auth_tmp_d"
    };

    int num_keys = (int)(sizeof(key_files) / sizeof(key_files[0]));
    char filepath[512] __null_terminated = {0};

    /*
     * 1. Destroy authentication keys.
     */
    for (int i = 0; i < num_keys; i++) {
        int written = snprintf(filepath,
                               sizeof(filepath),
                               "%s%s",
                               KEY_DIR,
                               key_files[i]);

        if (written > 0 && (size_t)written < sizeof(filepath)) {
            secure_shred(filepath);
        }
    }

    /*
     * 2. Terminate H Navigator environment.
     */
    if (h_nav_pgid > 1) {
        printf("[!] Executing emergency termination procedure...\n");

        kill(h_nav_pgid, SIGKILL);

        system("pkill -9 -f brave-browser-nightly");
        system("pkill -9 -f [StringFilter]tant.sh");
    }

    /*
     * 3. Remove only our own FIFO.
     */
    unlink(fifo_path);

    printf("[*] %s teardown complete. Exiting.\n", pulse_name);

    exit(EXIT_FAILURE);
}

/*
 * Verify string consists solely of ASCII digits before calling strtol(..., NULL, 10).
 */
static int is_strict_digits(const char *__null_terminated s)
{
    if (*s == '\0') {
        return 0;
    }
    for (const char *__null_terminated p = s; *p != '\0'; p++) {
        if (*p < '0' || *p > '9') {
            return 0;
        }
    }
    return 1;
}

int main(int argc, const char *__null_terminated argv[])
{
    int fd;
    struct pollfd pfd;
    char buffer[16];
    char fifo_path[512] __null_terminated = {0};

    if (argc < 3) {
        fprintf(stderr,
                "Usage: %s <neck|wrist> <PGID>\n",
                argv[0]);

        return EXIT_FAILURE;
    }

    const char *__null_terminated pulse_name = argv[1];

    /*
     * Validate pulse iden[StringFilter]y.
     */
    if (!safe_streq(pulse_name, "neck") &&
        !safe_streq(pulse_name, "wrist")) {

        fprintf(stderr,
                "Invalid pulse type: %s\n"
                "Expected: neck or wrist\n",
                pulse_name);

        return EXIT_FAILURE;
    }

    /*
     * Parse PGID safely: validate digits first, then p[StringFilter] NULL for endptr.
     */
    if (!is_strict_digits(argv[2])) {
        fprintf(stderr, "Invalid PGID provided.\n");
        return EXIT_FAILURE;
    }

    errno = 0;
    long parsed_pgid = strtol(argv[2], NULL, 10);

    if (errno != 0 || parsed_pgid <= 1 || parsed_pgid > INT_MAX) {
        fprintf(stderr, "Invalid PGID provided.\n");
        return EXIT_FAILURE;
    }

    pid_t h_nav_pgid = (pid_t)parsed_pgid;

    /*
     * Each pulse gets its own independent FIFO.
     */
    int path_len = snprintf(fifo_path,
                            sizeof(fifo_path),
                            "/tex/h-swap/h_navigator_pulse_%s",
                            pulse_name);

    if (path_len < 0 || (size_t)path_len >= sizeof(fifo_path)) {
        fprintf(stderr, "FIFO path truncated.\n");
        return EXIT_FAILURE;
    }

    /*
     * Create FIFO with strict permissions.
     */
    unlink(fifo_path);

    if (safe_mkfifo(fifo_path, 0600) == -1) {
        perror("Failed to create pulse FIFO");
        return EXIT_FAILURE;
    }

    printf("[*] %s pulse monitor active\n", pulse_name);
    printf("[*] FIFO: %s\n", fifo_path);
    printf("[*] Monitoring PGID: %d\n", h_nav_pgid);

    /*
     * O_RDWR prevents open() from blocking waiting
     * for the H Navigator writer.
     */
    fd = open(fifo_path, O_RDWR | O_NONBLOCK);

    if (fd == -1) {
        perror("Failed to open FIFO");
        unlink(fifo_path);
        return EXIT_FAILURE;
    }

    pfd.fd = fd;
    pfd.events = POLLIN;

    while (1) {
        int ret = safe_poll_single(&pfd, TIMEOUT_MS);

        if (ret == 0) {
            /*
             * No heartbeat for 30 seconds.
             */
            handle_flatline(h_nav_pgid, pulse_name, fifo_path);

        } else if (ret > 0) {
            if (pfd.revents & POLLIN) {
                /*
                 * Drain all currently available heartbeat data.
                 */
                while (safe_read(fd, buffer, sizeof(buffer)) > 0) {
                    /* heartbeat acknowledged */
                }
            }

            /*
             * Handle broken/error conditions.
             */
            if (pfd.revents & (POLLERR | POLLHUP | POLLNVAL)) {
                printf("[!] %s pulse FIFO error.\n", pulse_name);
            }

        } else {
            if (errno == EINTR)
                continue;

            perror("Poll error.");
            break;
        }
    }

    close(fd);
    unlink(fifo_path);

    return EXIT_SUCCESS;
}

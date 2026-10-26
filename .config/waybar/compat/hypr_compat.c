#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>
#include <unistd.h>
#include <sys/socket.h>
#include <ctype.h>

static ssize_t (*real_write)(int fd, const void *buf, size_t count) = NULL;
static ssize_t (*real_send)(int sockfd, const void *buf, size_t len, int flags) = NULL;

__attribute__((constructor))
static void init_real(void) {
    if (!real_write) real_write = (ssize_t (*)(int, const void *, size_t))dlsym(RTLD_NEXT, "write");
    if (!real_send) real_send = (ssize_t (*)(int, const void *, size_t, int))dlsym(RTLD_NEXT, "send");
}

static int translate_dispatch(const char *in, size_t in_len, char *out, size_t out_max) {
    if (in_len < 9 || memcmp(in, "dispatch ", 9) != 0) {
        return 0;
    }

    char cmd[512];
    size_t copy_len = (in_len >= sizeof(cmd)) ? (sizeof(cmd) - 1) : in_len;
    memcpy(cmd, in, copy_len);
    cmd[copy_len] = '\0';

    while (copy_len > 0 && (cmd[copy_len - 1] == '\n' || cmd[copy_len - 1] == '\r' || cmd[copy_len - 1] == ' ')) {
        cmd[--copy_len] = '\0';
    }

    const char *args = cmd + 9;

    // 1. workspace <id> or workspace name:<name> or workspace e+1 / e-1
    if (strncmp(args, "workspace ", 10) == 0) {
        const char *val = args + 10;
        while (*val == ' ') val++;

        if (strncmp(val, "name:", 5) == 0) {
            snprintf(out, out_max, "dispatch hl.dsp.focus({ workspace = \"%s\" })", val + 5);
            return 1;
        } else if (val[0] == 'e' && (val[1] == '+' || val[1] == '-')) {
            snprintf(out, out_max, "dispatch hl.dsp.focus({ workspace = \"%s\" })", val);
            return 1;
        } else {
            int numeric = 1;
            for (const char *p = val; *p; p++) {
                if (!isdigit((unsigned char)*p) && *p != '-') { numeric = 0; break; }
            }
            if (numeric && *val) {
                snprintf(out, out_max, "dispatch hl.dsp.focus({ workspace = %s })", val);
            } else {
                snprintf(out, out_max, "dispatch hl.dsp.focus({ workspace = \"%s\" })", val);
            }
            return 1;
        }
    }

    // 2. focusworkspaceoncurrentmonitor <id> or name:<name>
    if (strncmp(args, "focusworkspaceoncurrentmonitor ", 31) == 0) {
        const char *val = args + 31;
        while (*val == ' ') val++;

        if (strncmp(val, "name:", 5) == 0) {
            snprintf(out, out_max, "dispatch hl.dsp.focus({ workspace = \"%s\" })", val + 5);
            return 1;
        } else {
            int numeric = 1;
            for (const char *p = val; *p; p++) {
                if (!isdigit((unsigned char)*p) && *p != '-') { numeric = 0; break; }
            }
            if (numeric && *val) {
                snprintf(out, out_max, "dispatch hl.dsp.focus({ workspace = %s })", val);
            } else {
                snprintf(out, out_max, "dispatch hl.dsp.focus({ workspace = \"%s\" })", val);
            }
            return 1;
        }
    }

    // 3. togglespecialworkspace [name]
    if (strncmp(args, "togglespecialworkspace", 22) == 0) {
        const char *val = args + 22;
        while (*val == ' ') val++;
        if (*val) {
            snprintf(out, out_max, "dispatch hl.dsp.workspace.toggle_special(\"%s\")", val);
        } else {
            snprintf(out, out_max, "dispatch hl.dsp.workspace.toggle_special()");
        }
        return 1;
    }

    return 0;
}

ssize_t write(int fd, const void *buf, size_t count) {
    if (!real_write) init_real();
    if (buf && count > 9 && memcmp(buf, "dispatch ", 9) == 0) {
        char translated[512];
        if (translate_dispatch((const char *)buf, count, translated, sizeof(translated))) {
            ssize_t ret = real_write(fd, translated, strlen(translated));
            return (ret > 0) ? (ssize_t)count : ret;
        }
    }
    return real_write(fd, buf, count);
}

ssize_t send(int sockfd, const void *buf, size_t len, int flags) {
    if (!real_send) init_real();
    if (buf && len > 9 && memcmp(buf, "dispatch ", 9) == 0) {
        char translated[512];
        if (translate_dispatch((const char *)buf, len, translated, sizeof(translated))) {
            ssize_t ret = real_send(sockfd, translated, strlen(translated), flags);
            return (ret > 0) ? (ssize_t)len : ret;
        }
    }
    return real_send(sockfd, buf, len, flags);
}

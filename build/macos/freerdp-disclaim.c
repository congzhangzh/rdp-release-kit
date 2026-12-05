/*
 * FreeRDP.app/Contents/MacOS/freerdp-disclaim: runs the client so that macOS holds FreeRDP.app
 * itself responsible for it, whoever started it:
 *
 *   freerdp-disclaim <program> [args...]      (bin/sdl-freerdp, build/macos/client-shim.sh)
 *
 * Why: TCC (the camera and microphone permissions) asks the "responsible process", not the one
 * that opens the camera. A program started with fork/exec or posix_spawn inherits its parent's;
 * only LaunchServices (Finder, open) makes an app its own. Started from Terminal, from
 * rdp-kit-client (uvx: Python under the terminal) or from a CI agent, the client was judged by
 * that starter's Info.plist, entitlements and grants, never by FreeRDP.app's (kit round
 * 47450366555, mac-client-shim: "responsible path = /opt/hca/hosted-compute-agent").
 *
 * How: posix_spawn with POSIX_SPAWN_SETEXEC (Apple's extension: the spawn replaces this process,
 * as execve does) and responsibility_spawnattrs_setdisclaim (SPI in libSystem since macOS 10.14,
 * the call Qt Creator's disclaim tool and LLDB use; looked up with dlsym). The program keeps this
 * pid, its stdin, stdout and stderr, its process group and session, and its exit code is the
 * caller's: rdp-kit-client writes the password to its stdin, reads its output and signals its
 * process group, all unchanged.
 *
 * No SPI (never seen on macOS 12+), or FREERDP_NO_DISCLAIM=1 in the environment: a plain execv,
 * the shim's old behaviour (the starter stays responsible). A failure to start says why on
 * stderr and exits 127 (not found) or 126 (any other error), as a shell does.
 */
#include <dlfcn.h>
#include <errno.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

extern char **environ;

typedef int (*disclaim_fn)(posix_spawnattr_t *attrs, int disclaim);

static int fail(const char *program, int err)
{
    fprintf(stderr, "freerdp-disclaim: cannot start %s: %s\n", program, strerror(err));
    return (err == ENOENT) ? 127 : 126;
}

int main(int argc, char *argv[])
{
    if (argc < 2) {
        fprintf(stderr, "usage: freerdp-disclaim <program> [args...]\n");
        return 2;
    }
    const char *program = argv[1];
    const char *off = getenv("FREERDP_NO_DISCLAIM");
    disclaim_fn disclaim = NULL;
    if (!off || (strcmp(off, "1") != 0))
        disclaim = (disclaim_fn)dlsym(RTLD_DEFAULT, "responsibility_spawnattrs_setdisclaim");
    if (!disclaim) {
        execv(program, &argv[1]);
        return fail(program, errno);
    }

    posix_spawnattr_t attr;
    int rc = posix_spawnattr_init(&attr);
    if (rc != 0)
        return fail(program, rc);
    rc = posix_spawnattr_setflags(&attr, POSIX_SPAWN_SETEXEC);
    if (rc == 0)
        rc = disclaim(&attr, 1);
    if (rc == 0) {
        pid_t pid = 0;
        rc = posix_spawn(&pid, program, NULL, &attr, &argv[1], environ);
        /* only a failure comes back: on success this process is the program now */
    }
    posix_spawnattr_destroy(&attr);
    return fail(program, rc);
}

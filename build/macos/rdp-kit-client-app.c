/*
 * The main executable of "RDP Kit Client.app" (build/launcher.sh add_launcher_app): starts the
 * archive's own Python with rdp-kit-client, exactly as the rdp-kit-client start script does:
 *
 *   PATH=<archive>/bin:$PATH PYTHONPATH=<archive>/lib/rdp-kit-client \
 *       <archive>/python/bin/python3 -s -m rdp_kit_client [args]
 *
 * <archive> is the folder that holds the app. A compiled program, not a script, so that the app's
 * main executable is Mach-O code with the hardened runtime and a notarized signature, and so that
 * this process, inside the bundle, is what macOS holds responsible for what it starts. The FreeRDP
 * client is the exception: bin/sdl-freerdp runs it through FreeRDP.app's freerdp-disclaim, so its
 * camera and microphone prompts are FreeRDP's own (build/macos/freerdp-disclaim.c).
 *
 *  - Python is started with posix_spawn and waited for, never exec'd: after an exec this
 *    process would be python3, outside the bundle, and the responsibility with it.
 *  - Quitting the window ends this process with Python's exit status (128 + n for a signal n).
 *  - SIGTERM, SIGINT or SIGHUP to this process: every process under Python is listed first
 *    (rdp-kit-client starts each client in a session of its own, which a process group signal
 *    misses, and orphans could no longer be found once Python is gone), then each of them and
 *    its process group gets SIGTERM, and what is left after 3 s SIGKILL. No zombie: Python is
 *    always reaped.
 *  - App Translocation: a quarantined app opened where it was unpacked runs from a random copy
 *    of the bundle alone. The original place comes from Security.framework's
 *    SecTranslocateCreateOriginalPathForURL (SPI since macOS 10.12, looked up with dlsym).
 *  - The archive folder it uses is logged, one line on stderr and in the unified log (process
 *    rdp-kit-client), so a report shows where it ran from. A folder with no Python (the app
 *    dragged out of it alone) gets one alert and exit 1; RDP_KIT_CLIENT_APP_NO_ALERT=1 leaves
 *    the alert out (tests). Its words are the product owner's, in the user's language, from the
 *    bundle's Resources/<lang>.lproj/Localizable.strings (AlertTitle, AlertText; made by
 *    build/macos/make-strings.py).
 */
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <errno.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <os/log.h>
#include <signal.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/event.h>
#include <sys/sysctl.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

#define NAME "rdp-kit-client"
#define GRACE_SECONDS 3

static os_log_t logger;

static void say(const char *fmt, const char *a, const char *b)
{
    char line[2 * PATH_MAX + 256];
    snprintf(line, sizeof line, fmt, a, b);
    fprintf(stderr, NAME ".app: %s\n", line);
    os_log(logger, "%{public}s", line);
}

static void alert(void)
{
    if (getenv("RDP_KIT_CLIENT_APP_NO_ALERT"))
        return;
    /* the main bundle is this app, translocated or not */
    CFBundleRef bundle = CFBundleGetMainBundle();
    CFStringRef title = CFBundleCopyLocalizedString(bundle, CFSTR("AlertTitle"), NULL, NULL);
    CFStringRef text = CFBundleCopyLocalizedString(bundle, CFSTR("AlertText"), NULL, NULL);
    CFOptionFlags response = 0;
    CFUserNotificationDisplayAlert(0, kCFUserNotificationStopAlertLevel, NULL, NULL, NULL, title,
                                   text, NULL, NULL, NULL, &response);
    if (title)
        CFRelease(title);
    if (text)
        CFRelease(text);
}

/* dirname, in place: "/a/b/c" becomes "/a/b" */
static void up(char *path)
{
    char *slash = strrchr(path, '/');
    if (slash && slash != path)
        *slash = '\0';
}

/* The bundle's original path when macOS translocated it; false when it was not (or the SPI is
 * missing): then the bundle's own path stands */
static bool original_path(const char *bundle, char *out, size_t size)
{
    typedef Boolean (*is_fn)(CFURLRef, bool *, CFErrorRef *);
    typedef CFURLRef (*orig_fn)(CFURLRef, CFErrorRef *);
    void *sec = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY);
    if (!sec)
        return false;
    is_fn is_translocated = (is_fn)dlsym(sec, "SecTranslocateIsTranslocatedURL");
    orig_fn original = (orig_fn)dlsym(sec, "SecTranslocateCreateOriginalPathForURL");
    bool found = false;
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)bundle,
                                                           (CFIndex)strlen(bundle), true);
    bool translocated = false;
    if (url && is_translocated && original && is_translocated(url, &translocated, NULL) &&
        translocated)
    {
        CFURLRef orig = original(url, NULL);
        if (orig)
        {
            found = CFURLGetFileSystemRepresentation(orig, true, (UInt8 *)out, (CFIndex)size);
            CFRelease(orig);
        }
        if (!found)
            say("translocated to %s, and its original place is unknown%s", bundle, "");
    }
    if (url)
        CFRelease(url);
    return found;
}

/* Every process under root, root first (a snapshot of the whole process table) */
static size_t tree(pid_t root, pid_t *out, size_t max)
{
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    size_t len = 0;
    struct kinfo_proc *procs = NULL;
    for (int tries = 0; tries < 5; tries++)
    {
        if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0)
            return 0;
        len += len / 4; /* room for the ones started meanwhile */
        free(procs);
        procs = malloc(len);
        if (!procs)
            return 0;
        if (sysctl(mib, 3, procs, &len, NULL, 0) == 0)
            break;
        if (errno != ENOMEM)
        {
            free(procs);
            return 0;
        }
    }
    size_t count = len / sizeof(struct kinfo_proc), n = 0;
    out[n++] = root;
    for (size_t i = 0; i < n && n < max; i++) /* breadth first */
        for (size_t p = 0; p < count && n < max; p++)
            if (procs[p].kp_eproc.e_ppid == out[i] && procs[p].kp_proc.p_pid != out[i])
                out[n++] = procs[p].kp_proc.p_pid;
    free(procs);
    return n;
}

/* sig to each process and to each one's process group (a client leads its own session) */
static void signal_all(const pid_t *pids, size_t n, int sig)
{
    for (size_t i = 0; i < n; i++)
    {
        pid_t group = getpgid(pids[i]);
        if (group > 1 && group != getpgrp())
            kill(-group, sig);
        kill(pids[i], sig);
    }
}

static bool any_alive(const pid_t *pids, size_t n)
{
    for (size_t i = 0; i < n; i++)
        if (kill(pids[i], 0) == 0 || errno == EPERM)
            return true;
    return false;
}

static int status_code(int status)
{
    if (WIFEXITED(status))
        return WEXITSTATUS(status);
    if (WIFSIGNALED(status))
        return 128 + WTERMSIG(status);
    return 1;
}

int main(int argc, char **argv)
{
    logger = os_log_create("io.github.congzhangzh.rdp-kit-client", "launcher");

    char exe[PATH_MAX], self[PATH_MAX], bundle[PATH_MAX], root[PATH_MAX];
    uint32_t size = sizeof exe;
    if (_NSGetExecutablePath(exe, &size) != 0 || !realpath(exe, self))
    {
        say("cannot find its own path%s%s", "", "");
        return 1;
    }
    /* <archive>/RDP Kit Client.app/Contents/MacOS/rdp-kit-client */
    strlcpy(bundle, self, sizeof bundle);
    up(bundle);
    up(bundle);
    up(bundle);
    char original[PATH_MAX];
    if (original_path(bundle, original, sizeof original))
    {
        say("translocated: %s, its original place: %s", bundle, original);
        strlcpy(bundle, original, sizeof bundle);
    }
    strlcpy(root, bundle, sizeof root);
    up(root);
    say("archive folder %s%s", root, "");

    char python[PATH_MAX], pythonpath[PATH_MAX], path[PATH_MAX * 2];
    snprintf(python, sizeof python, "%s/python/bin/python3", root);
    snprintf(pythonpath, sizeof pythonpath, "%s/lib/rdp-kit-client", root);
    if (access(python, X_OK) != 0 || access(pythonpath, R_OK) != 0)
    {
        say("no %s here: the app is not in its archive folder%s", python, "");
        alert();
        return 1;
    }
    const char *old_path = getenv("PATH");
    snprintf(path, sizeof path, "%s/bin:%s", root, old_path ? old_path : "/usr/bin:/bin");
    setenv("PATH", path, 1);
    setenv("PYTHONPATH", pythonpath, 1);

    /* python3 -s -m rdp_kit_client, then this program's own arguments (no -psn_ of old macOS) */
    char **args = calloc((size_t)argc + 4, sizeof(char *));
    if (!args)
        return 1;
    int a = 0;
    args[a++] = python;
    args[a++] = "-s";
    args[a++] = "-m";
    args[a++] = "rdp_kit_client";
    for (int i = 1; i < argc; i++)
        if (strncmp(argv[i], "-psn_", 5) != 0)
            args[a++] = argv[i];
    args[a] = NULL;

    /* the signals come through kqueue (it records them although this process ignores them),
     * registered before Python starts so that none is lost; Python gets the defaults */
    const int sigs[] = { SIGTERM, SIGINT, SIGHUP };
    int kq = kqueue();
    sigset_t defaults;
    sigemptyset(&defaults);
    for (size_t i = 0; i < sizeof sigs / sizeof sigs[0]; i++)
    {
        struct kevent sev;
        EV_SET(&sev, (uintptr_t)sigs[i], EVFILT_SIGNAL, EV_ADD, 0, 0, NULL);
        if (kq >= 0 && kevent(kq, &sev, 1, NULL, 0, NULL) < 0)
        {
            close(kq);
            kq = -1;
        }
        signal(sigs[i], SIG_IGN);
        sigaddset(&defaults, sigs[i]);
    }
    posix_spawnattr_t attr;
    posix_spawnattr_init(&attr);
    posix_spawnattr_setsigdefault(&attr, &defaults);
    posix_spawnattr_setflags(&attr, POSIX_SPAWN_SETSIGDEF);
    pid_t child = 0;
    int rc = posix_spawn(&child, python, NULL, &attr, args, environ);
    posix_spawnattr_destroy(&attr);
    if (rc != 0)
    {
        say("cannot start %s: %s", python, strerror(rc));
        return 1;
    }

    /* Python's exit; if it cannot be watched (no kqueue, or Python already gone), just wait:
     * a signal then ends this process as any other, without the walk through the tree */
    struct kevent pev;
    EV_SET(&pev, (uintptr_t)child, EVFILT_PROC, EV_ADD | EV_ONESHOT, NOTE_EXIT, 0, NULL);
    if (kq < 0 || kevent(kq, &pev, 1, NULL, 0, NULL) < 0)
    {
        say("waits for Python without kqueue (%s)%s", strerror(errno), "");
        for (size_t i = 0; i < sizeof sigs / sizeof sigs[0]; i++)
            signal(sigs[i], SIG_DFL);
        int status = 0;
        while (waitpid(child, &status, 0) < 0 && errno == EINTR)
            ;
        return status_code(status);
    }

    int status = 0;
    for (;;)
    {
        struct kevent got;
        int n = kevent(kq, NULL, 0, &got, 1, NULL);
        if (n < 0 && errno == EINTR)
            continue;
        if (n <= 0 || got.filter == EVFILT_PROC)
            break; /* Python ended (the window quit, or it died) */
        /* a signal: everything under Python first, then the grace, then SIGKILL */
        pid_t pids[1024];
        size_t count = tree(child, pids, sizeof pids / sizeof pids[0]);
        if (count == 0)
        {
            pids[0] = child;
            count = 1;
        }
        signal_all(pids, count, SIGTERM);
        for (int t = 0; t < GRACE_SECONDS * 10 && any_alive(pids, count); t++)
        {
            waitpid(child, &status, WNOHANG); /* reap Python, or it looks alive */
            usleep(100000);
        }
        if (any_alive(pids, count))
            signal_all(pids, count, SIGKILL);
        break;
    }
    while (waitpid(child, &status, 0) < 0 && errno == EINTR)
        ;
    return status_code(status);
}

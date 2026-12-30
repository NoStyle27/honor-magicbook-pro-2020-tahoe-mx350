#include <IOKit/pwr_mgt/IOPMLib.h>
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOMessage.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <stdarg.h>
#include <time.h>
#include <signal.h>

static io_connect_t gRootPort = MACH_PORT_NULL;
static IONotificationPortRef gNotifyPort = NULL;
static io_object_t gNotifier = 0;
static volatile sig_atomic_t gNeedsReset = 0;
static volatile sig_atomic_t gChildRunning = 0;

static void childDone(int sig) {
    (void)sig;
    gChildRunning = 0;
}

static void msg(const char *fmt, ...) {
    FILE *f = fopen("/var/log/mx350-dgpu-wake-reset.log", "a");
    if (!f) return;
    time_t t = time(NULL); struct tm tm; localtime_r(&t, &tm);
    fprintf(f, "%04d-%02d-%02d %02d:%02d:%02d ", tm.tm_year+1900, tm.tm_mon+1, tm.tm_mday, tm.tm_hour, tm.tm_min, tm.tm_sec);
    va_list ap; va_start(ap, fmt); vfprintf(f, fmt, ap); va_end(ap);
    fputc('\n', f); fclose(f);
}

static void spawn_reset(void) {
    if (gChildRunning) { msg("wake: reset child already running"); return; }
    pid_t p = fork();
    if (p == 0) {
        setsid();
        execl("/usr/local/sbin/mx350-dgpu-wake-reset.sh", "mx350-dgpu-wake-reset.sh", (char *)NULL);
        _exit(127);
    } else if (p > 0) {
        gChildRunning = 1;
    } else {
        msg("wake: fork failed");
    }
}

static void powerCallback(void *refCon, io_service_t service, natural_t messageType, void *messageArgument) {
    (void)refCon; (void)service;
    switch (messageType) {
    case kIOMessageCanSystemSleep:
        IOAllowPowerChange(gRootPort, (long)messageArgument);
        break;
    case kIOMessageSystemWillSleep:
        gNeedsReset = 1;
        msg("will-sleep: armed");
        IOAllowPowerChange(gRootPort, (long)messageArgument);
        break;
    case kIOMessageSystemWillPowerOn:
        msg("will-power-on");
        break;
    case kIOMessageSystemHasPoweredOn:
        if (gNeedsReset) {
            gNeedsReset = 0;
            msg("has-powered-on: scheduling MX350 reset");
            spawn_reset();
        } else {
            msg("has-powered-on: no pending sleep; skipped");
        }
        break;
    default:
        break;
    }
}

int main(void) {
    signal(SIGCHLD, childDone);
    gRootPort = IORegisterForSystemPower(NULL, &gNotifyPort, powerCallback, &gNotifier);
    if (gRootPort == MACH_PORT_NULL || !gNotifyPort) return 1;
    CFRunLoopSourceRef src = IONotificationPortGetRunLoopSource(gNotifyPort);
    CFRunLoopAddSource(CFRunLoopGetCurrent(), src, kCFRunLoopDefaultMode);
    msg("daemon started");
    CFRunLoopRun();
    return 0;
}

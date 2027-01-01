#include <stdio.h>
#include <IOKit/IOKitLib.h>
#include <mach/mach.h>

int main(void) {
    io_service_t svc = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("PascalGPU"));
    if (!svc) { fprintf(stderr, "PascalGPU service not found\n"); return 2; }
    io_connect_t conn = IO_OBJECT_NULL;
    kern_return_t kr = IOServiceOpen(svc, mach_task_self(), 0, &conn);
    IOObjectRelease(svc);
    if (kr) { fprintf(stderr, "IOServiceOpen 0x%x\n", kr); return 2; }
    uint64_t out[1] = {0}; uint32_t outCnt = 1;
    kr = IOConnectCallScalarMethod(conn, 8, NULL, 0, out, &outCnt);
    printf("cp-close: kr=0x%x session=%llu\n", (unsigned)kr, (unsigned long long)out[0]);
    IOServiceClose(conn);
    return kr == KERN_SUCCESS ? 0 : 1;
}

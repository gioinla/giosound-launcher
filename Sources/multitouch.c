// Watches the trackpad for a 4- or 5-finger pinch (fingers squeezing together).
#include <dlfcn.h>
#include <math.h>
#include <CoreFoundation/CoreFoundation.h>

typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint pos, vel; } MTVector;
typedef struct {
    int frame; double timestamp; int identifier, state, fingerId, handId;
    MTVector normalized; float size; int zero1;
    float angle, majorAxis, minorAxis;
    MTVector mm; int zero2[2]; float unk2;
} MTTouch;
typedef void *MTDeviceRef;
typedef int (*MTContactCallback)(MTDeviceRef, MTTouch *, int, double, int);

static void (*gHandler)(void);
static float startSpread = -1;
static int maxFingers = 0;
static int fired = 0;

static float spread(MTTouch *t, int n) {
    float cx = 0, cy = 0;
    for (int i = 0; i < n; i++) { cx += t[i].normalized.pos.x; cy += t[i].normalized.pos.y; }
    cx /= n; cy /= n;
    float s = 0;
    for (int i = 0; i < n; i++) {
        float dx = t[i].normalized.pos.x - cx, dy = t[i].normalized.pos.y - cy;
        s += sqrtf(dx * dx + dy * dy);
    }
    return s / n;
}

static int callback(MTDeviceRef d, MTTouch *t, int n, double ts, int f) {
    if (n >= 4) {
        float s = spread(t, n);
        if (startSpread < 0 || n > maxFingers) { startSpread = s; maxFingers = n; fired = 0; }
        else if (!fired && startSpread > 0.05f && s < startSpread * 0.6f) {
            fired = 1;
            if (gHandler) gHandler();
        }
    } else if (n <= 1) {
        startSpread = -1; maxFingers = 0; fired = 0;
    }
    return 0;
}

int gl_start_multitouch(void (*handler)(void)) {
    gHandler = handler;
    void *lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
    if (!lib) return -1;
    CFArrayRef (*createList)(void) = dlsym(lib, "MTDeviceCreateList");
    void (*reg)(MTDeviceRef, MTContactCallback) = dlsym(lib, "MTRegisterContactFrameCallback");
    void (*start)(MTDeviceRef, int) = dlsym(lib, "MTDeviceStart");
    if (!createList || !reg || !start) return -2;
    CFArrayRef list = createList();
    if (!list) return -3;
    CFIndex count = CFArrayGetCount(list);
    for (CFIndex i = 0; i < count; i++) {
        MTDeviceRef dev = (MTDeviceRef)CFArrayGetValueAtIndex(list, i);
        reg(dev, callback);
        start(dev, 0);
    }
    return (int)count;
}

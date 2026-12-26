// Layout of the contact records that macOS's private MultitouchSupport framework delivers.
// The functions themselves are looked up at runtime (see Multitouch.swift in the app), so
// nothing here links against the framework.

#ifndef CMULTITOUCH_H
#define CMULTITOUCH_H

#include <stdint.h>

typedef struct {
    float x, y;
} MTPoint;

typedef struct {
    MTPoint position;
    MTPoint velocity;
} MTVector;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state;        // 3 = just landed, 4 = touching, everything else = not on the surface
    int32_t fingerID;
    int32_t handID;
    MTVector normalized;  // 0…1, origin at the bottom left
    float size;
    int32_t reserved1;
    float angle;
    float majorAxis;      // millimetres
    float minorAxis;
    MTVector absolute;
    int32_t reserved2[2];
    float density;
} MTContact;

_Static_assert(sizeof(MTContact) == 96, "MTContact must match the framework's record size");

typedef int32_t (*MTFrameCallback)(void *device, const MTContact *contacts, int32_t count,
                                   double timestamp, int32_t frame);

#endif

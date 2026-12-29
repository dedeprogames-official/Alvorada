#ifndef ALV_RIPPLES
#define ALV_RIPPLES

/*
    Living water.

    A sheet of water around the camera (128 x 128 blocks, 8 cells to the block) is simulated as a
    height field that obeys the wave equation. Whatever moves through the surface - the player, a
    boat, mobs, dropped items, a fishing bobber - sets it in motion: rings around a swimmer, a
    V-shaped wake behind a boat (which outruns its own waves), a splash where something drops in.
    Nothing is painted on: it is the surface itself that moves, and every reflection and refraction
    with it.

    Nobody tells a shader where the entities are, so the geometry reports itself while it is drawn
    (from the light, for the shadow map, and from the eye):
      - every water surface writes its height into a top-down map              (waterLevelImg)
      - every fragment of an entity looks that height up and stamps its cell with the frame number
        (waterMarkImg): one stamp if it is IN the water there - just under the surface, not merely
        above it - and another if it is in the air just over it, about to fall in
    Four small steps per frame (deferred4 .. deferred7) then advance the simulation: see there for how a
    stamp becomes a push. Because the player's own body is drawn into the shadow map even in first person, it counts too.

    The maps are addressed by world cell modulo their size, so nothing ever has to be shifted when
    the camera moves; the sheet simply forgets whatever drifts more than 64 blocks away.

    Needs common.glsl. A program that draws geometry defines RIPPLE_WRITER before including this.
*/

#if defined WATER_RIPPLES && defined IRIS_FEATURE_CUSTOM_IMAGES && !defined WORLD_NETHER
    #define RIPPLES_ON
#endif

const int   RIPPLE_N     = 1024;
const int   RIPPLE_MASK  = RIPPLE_N - 1;
const float RIPPLE_CELLS = 8.0;                                          // cells per block
const float RIPPLE_REACH = float(RIPPLE_N / 2) / RIPPLE_CELLS - 3.0;     // blocks from the camera
const float RIPPLE_SPEED   = 2.4;                                        // how fast the waves travel, blocks per second
const float RIPPLE_GRAVITY = 5.0;                                        // restoring pull on a displaced patch (1 / s^2)
const float RIPPLE_DAMPING = 0.22;                                       // how quickly the water forgets (1 / s)
const float RIPPLE_VISCOSITY = 0.014;                                    // blocks^2 / s: fine chop dies at once, swell lives on
const float RIPPLE_KICK    = 1.0;                                        // vertical speed a fast body imparts (blocks / s)
const int   RIPPLE_SUBSTEPS = 4;                                         // passes per frame (deferred4 .. deferred7)

// world cell of a camera-relative position (exact, whatever the coordinates)
ivec2 rippleCell(vec2 playerXZ) {
    return cameraPositionInt.xz * int(RIPPLE_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * RIPPLE_CELLS));
}

#ifdef RIPPLES_ON

#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;

// a fragment of a water surface that faces up or down: remember how high the water stands here
void rippleReportWater(vec3 p) {
    if (max(abs(p.x), abs(p.z)) > RIPPLE_REACH) return;
    imageStore(waterLevelImg, rippleCell(p.xz) & RIPPLE_MASK, vec4(p.y + cameraPosition.y, float(frameCounter), 0.0, 0.0));
}

// A fragment of something that may be in the water. It counts as "in" only if it really is: at most
// a finger's breadth above the surface of the water in its own cell, and not far below it either
// (what swims deep down does not stir the surface). A fragment in the air within arm's reach of the
// surface is noted separately: that is how a body dropping in is told from one that was already there.
// (a boat leaves the number of the frame plus a quarter, so that the surf knows where to keep still: shadowcomp_shore)
void rippleReportBody(vec3 p, bool boat) {
    if (max(abs(p.x), abs(p.z)) > RIPPLE_REACH) return;
    ivec2 c = rippleCell(p.xz) & RIPPLE_MASK;
    vec2 lv = imageLoad(waterLevelImg, c).rg;
    float now = float(frameCounter);
    if (abs(now - lv.g) > 600.0) return;                    // no water here (that we know of)
    float depth = lv.r - (p.y + cameraPosition.y);          // > 0: below the surface
    if (depth < -1.2 || depth > 0.40) return;
    vec2 m = imageLoad(waterMarkImg, c).rg;
    if (depth > -0.02) m.r = now + (boat ? 0.25 : 0.0); else m.g = now;
    imageStore(waterMarkImg, c, vec4(m, 0.0, 0.0));
}
#endif

#ifdef RIPPLE_READER
uniform sampler2D colortex14;

// slope of the simulated surface. Bilinear, wrapped by hand.
vec2 rippleSlope(vec2 playerXZ) {
    vec2 c = (cameraPositionFract.xz + playerXZ) * RIPPLE_CELLS - 0.5;
    vec2 f = fract(c);
    ivec2 base = cameraPositionInt.xz * int(RIPPLE_CELLS) + ivec2(floor(c));
    vec2 s00 = texelFetch(colortex14, base & RIPPLE_MASK, 0).rg;
    vec2 s10 = texelFetch(colortex14, (base + ivec2(1, 0)) & RIPPLE_MASK, 0).rg;
    vec2 s01 = texelFetch(colortex14, (base + ivec2(0, 1)) & RIPPLE_MASK, 0).rg;
    vec2 s11 = texelFetch(colortex14, (base + ivec2(1, 1)) & RIPPLE_MASK, 0).rg;
    float reach = max(abs(playerXZ.x), abs(playerXZ.y));
    return mix(mix(s00, s10, f.x), mix(s01, s11, f.x), f.y) * (1.0 - smoothstep(RIPPLE_REACH - 10.0, RIPPLE_REACH - 1.0, reach));
}
#endif

#endif // RIPPLES_ON

#endif // ALV_RIPPLES

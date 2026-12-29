#ifndef ALV_LAVA
#define ALV_LAVA

/*
    The swell of lava. A sea of melt is never flat: long, slow hills run through it, with smaller ones on their backs.
    gbuffers_terrain really lifts the surface (one point per block is plenty for waves this long), and the colour follows
    the same hills, so that the relief is still there where the geometry is too far away to show it.

    Needs basics and noise.
*/

// Height, about -1 .. 1.  p: world position on the plane, t: seconds
float lavaSwell(vec2 p, float t) {
    p += (noise2v(p * 0.023 + t * 0.0030) - 0.5) * 15.0;                  // (no crest runs straight)
    return sin(dot(p, vec2( 0.172,  0.071)) + t * 0.50) * 0.42            // 34 blocks long, every 12 seconds
         + sin(dot(p, vec2(-0.118,  0.262)) + t * 0.69 + 1.7) * 0.30      // 22
         + sin(dot(p, vec2( 0.430, -0.310)) + t * 0.95 + 4.1) * 0.18      // 12
         + sin(dot(p, vec2( 0.360,  0.720)) - t * 1.22 + 0.6) * 0.10;     // 8
}
const float LAVA_SWELL_MAX = 0.55;      // blocks, on the open sea
const float LAVA_SWELL_MIN = 0.045;     // along the shore, and in pools

// ------------------------------------------------------------------------------------------------
// Fountains. Now and then the sea of the Nether bulges somewhere, bursts, and rings run outwards from the spot. Where and
// when is a pure function of place and time, so that the surface (here) and the drops (hellfire.glsl) agree.
// ------------------------------------------------------------------------------------------------
const float BURST_CELL = 44.0, BURST_PERIOD = 8.0;

// xy: the spot (world), z: seconds since it began to stir (< 0: nothing in this cell), w: random
vec4 lavaBurst(vec2 cell, float t) {
    vec3 h = hash33(vec3(cell, 5.0));
    float clock = t + h.x * BURST_PERIOD * 5.0, k = floor(clock / BURST_PERIOD);
    vec3 r = hash33(vec3(cell + k * 7.0, 23.0));
    if (r.x > 0.34) return vec4(0.0, 0.0, -1.0, 0.0);
    return vec4((cell + 0.5 + (r.yz - 0.5) * 0.7) * BURST_CELL, clock - k * BURST_PERIOD, fract(r.x * 97.0 + h.y));
}
// x: height (blocks), y: heat
vec2 burstSwell(vec2 p, float t) {
    vec4 b = lavaBurst(floor(p / BURST_CELL), t);
    if (b.z < 0.0 || b.z > 7.0) return vec2(0.0);
    float r = length(p - b.xy), a = b.z;
    float dome = exp(-r * r / 6.5) * smoothstep(0.0, 0.9, a) * (1.0 - smoothstep(2.4, 4.4, a));
    float c = max(a - 0.9, 0.0) * 2.4;
    float ring = exp(-sqr((r - c) / 1.4)) * exp(-max(a - 0.9, 0.0) * 0.5) * smoothstep(0.0, 1.6, c) * (1.0 - smoothstep(4.4, 6.4, r));
    return vec2(dome * (0.60 + 0.10 * sin(t * 9.0)) + ring * 0.24, dome * 0.40 + ring * 0.10);
}

// Height of the surface above its resting level.  amp: how high the swell may go here, sea: the great sea of the Nether
float lavaHeight(vec2 p, float t, float amp, bool sea) {
    float h = lavaSwell(p, t) * amp;
#if defined WORLD_NETHER && defined NETHER_PARTICLES
    if (sea) h += burstSwell(p, t).x * saturate(amp * 2.2 - 0.2);
#endif
    return h;
}

#endif // ALV_LAVA

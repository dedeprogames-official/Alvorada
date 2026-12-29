#ifndef ALV_BASICS
#define ALV_BASICS

/*
    Constants and helpers that need nothing from outside: no uniforms, no textures. Everything else includes
    this through common.glsl; the Voxy programs, whose uniforms are declared by the mod, include it directly.
*/

// ================================================================================================
//  Constants & tiny helpers
// ================================================================================================
const float PI      = 3.14159265358979;
const float TAU     = 6.28318530717959;
const float HALF_PI = 1.57079632679490;
const float INV_PI  = 0.31830988618379;
const float GOLDEN  = 1.61803398874989;
const float EPS     = 1e-6;

#define saturate(x) clamp(x, 0.0, 1.0)

float sqr(float x)  { return x * x; }
vec2  sqr(vec2 x)   { return x * x; }
vec3  sqr(vec3 x)   { return x * x; }
float cube(float x) { return x * x * x; }
float pow4(float x) { x *= x; return x * x; }
float pow5(float x) { float x2 = x * x; return x2 * x2 * x; }
float pow8(float x) { x *= x; x *= x; return x * x; }
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }

float linearStep(float a, float b, float x) { return saturate((x - a) / (b - a)); }
float remap(float v, float l0, float h0, float l1, float h1) { return l1 + (v - l0) * (h1 - l1) / (h0 - l0); }
float remap01(float v, float l0, float h0) { return saturate((v - l0) / (h0 - l0)); }
float smootherStep(float x) { return x * x * x * (x * (x * 6.0 - 15.0) + 10.0); }

float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec3 srgbToLinear(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// Blackbody-ish colour temperature tint (cheap fit, normalised to ~1 luminance), kelvin 1500..12000
vec3 blackbody(float k) {
    float t = k / 100.0;
    vec3 c;
    c.r = t <= 66.0 ? 1.0 : saturate(1.29293618606 * pow(t - 60.0, -0.1332047592));
    c.g = t <= 66.0 ? saturate(0.39008157876 * log(t) - 0.63184144378)
                    : saturate(1.12989086089 * pow(t - 60.0, -0.0755148492));
    c.b = t >= 66.0 ? 1.0 : (t <= 19.0 ? 0.0 : saturate(0.54320678911 * log(t - 10.0) - 1.19625408914));
    return srgbToLinear(c);
}

// ------------------------------------------------------------------------------------------------
// Hashes: "Hash without Sine", Copyright (c) 2014 David Hoskins, MIT License (https://www.shadertoy.com/view/4djSRW, the licence is in CREDITS.md)
// ------------------------------------------------------------------------------------------------
float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
float hash13(vec3 p3) {
    p3 = fract(p3 * 0.1031);
    p3 += dot(p3, p3.zyx + 31.32);
    return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}
vec3 hash33(vec3 p3) {
    p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yxz + 33.33);
    return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// ------------------------------------------------------------------------------------------------
// Unit vector <-> octahedral, and 2x8 bit packing into one 16 bit unorm channel
// ------------------------------------------------------------------------------------------------
vec2 octSign(vec2 v) { return vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0); }

vec2 encodeNormal(vec3 n) {
    vec2 p = n.xy / (abs(n.x) + abs(n.y) + abs(n.z));
    p = n.z <= 0.0 ? (1.0 - abs(p.yx)) * octSign(p) : p;
    return p * 0.5 + 0.5;
}
vec3 decodeNormal(vec2 e) {
    e = e * 2.0 - 1.0;
    vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    if (v.z < 0.0) v.xy = (1.0 - abs(v.yx)) * octSign(v.xy);
    return normalize(v);
}

float pack2x8(vec2 v) {
    vec2 q = floor(saturate(v) * 255.0 + 0.5);
    return (q.x * 256.0 + q.y) / 65535.0;
}
vec2 unpack2x8(float p) {
    float v = floor(p * 65535.0 + 0.5);
    float hi = floor(v / 256.0);
    return vec2(hi, v - hi * 256.0) / 255.0;
}

// ------------------------------------------------------------------------------------------------
// Temporal jitter (Halton 2,3 over 16 frames), in pixels, range [-0.5, 0.5]
// ------------------------------------------------------------------------------------------------
// (Written out as a table. It was worked out by two loops, and a compiler writes them out again wherever a place on the screen is asked for: fifty times over in one program)
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
// in pixels, range [-0.5, 0.5]
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }

// distance to a water surface, as it is kept in colortex8.b: log2 of 5 cm .. 52 km
float encodeWaterDist(float d) { return max(saturate(log2(max(d, 0.05) / 0.05) / 20.0), 4.0 / 65535.0); }
float decodeWaterDist(float c) { return 0.05 * exp2(c * 20.0); }
// The far terrain draws its lakes and its glass without knowing what the game has put in front of them since: creatures, players, boats, one's own back. Whatever solid
// thing of the game stands nearer than the water hides it. code: colortex8.b, solid: depthtex1 at the same pixel
#define farWaterHidden(code, solid, uv) ((code) > 0.0 && (solid) < 1.0 && decodeWaterDist(code) > ((solid) < 0.56 ? 0.0 : length(screenToView(uv, solid)) * 1.01 + 0.5))

#endif // ALV_BASICS

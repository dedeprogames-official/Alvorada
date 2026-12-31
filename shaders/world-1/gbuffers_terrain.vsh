#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define PROGRAM_GBUFFERS_TERRAIN
#define WORLD_NETHER
#define GB_TERRAIN
#define STAGE_VERTEX
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform ivec3 previousCameraPositionInt;
uniform vec3 cameraPositionFract;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform float viewWidth;
uniform float viewHeight;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform int frameCounter;
uniform int worldTime;
uniform int worldDay;
uniform int moonPhase;
uniform vec4 lightningBoltPosition;
uniform float soak;
uniform float snowStorm;
uniform float dryStorm;
uniform float cloudClock;
uniform float winterSnow;
uniform float inSwamp;
uniform float inDesert;
uniform float inOcean;
uniform float inJungle;
uniform float inWarped;
uniform float inBasalt;
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float hash11(float p) {
p = fract(p * 0.1031);
p *= p + 33.33;
p *= p + p;
return fract(p);
}
vec3 hash33(vec3 p3) {
p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
p3 += dot(p3, p3.yxz + 33.33);
return fract((p3.xxy + p3.yxx) * p3.zyx);
}
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
vec2 taaJitterPixels() {
#ifdef TAA
return jitterPixels(frameCounter);
#else
return vec2(0.0);
#endif
}
vec2 taaJitterNdc() { return taaJitterPixels() * 2.0 / vec2(viewWidth, viewHeight); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
vec3 gSunDir;
vec3 gMoonDir;
vec3 gLightDir;
vec3 gUpView;
float gSunVis;
float gMoonVis;
float gDayFactor;
float gMoonPhaseLit;
float gTime;
float gCloudTime;
vec3 gShadeTint;
float gGolden;
vec3 gLate;
vec3 gStrikePos;
float gStrike;
float gStrikeLand;
vec2 gStrikeSeed;
float strikeFlicker(float t, float seed) {
float s = 0.0;
float at = 0.0;
for (int i = 0; i < 4; i++) {
float h = hash11(seed * 1.37 + float(i) * 7.31);
if (i == 0 || h > 0.36) {
float dt = t - at;
if (dt > 0.0) s += (i == 0 ? 1.0 : 0.30 + 0.70 * h) * exp(-dt * 13.0);
}
at += 0.07 + 0.17 * hash11(seed * 2.11 + float(i) * 3.17);
}
return min(s, 1.5);
}
void initStrike() {
gStrike = 0.0;
gStrikeLand = 0.0;
gStrikePos = vec3(0.0, 400.0, 0.0);
gStrikeSeed = vec2(0.0);
#ifdef LIGHTNING_FLASHES
{
const float PERIOD = 3.3;
float k = floor(gTime / PERIOD);
float r = hash11(k * 0.731 + 17.0);
if (r < 0.40 + 0.35 * inBasalt - 0.25 * inWarped) {
float az = TAU * hash11(k * 2.371 + 3.1), dist = mix(45.0, 210.0, hash11(k * 4.133 + 0.7));
gStrike = strikeFlicker(gTime - k * PERIOD - hash11(k * 1.917 + 2.0) * 1.6, k) * mix(0.45, 1.15, hash11(k * 5.71 + 1.0)) * 0.30 * LIGHTNING_BRIGHTNESS;
gStrikePos = vec3(cos(az) * dist, 84.0 + 18.0 * hash11(k * 6.13) - cameraPosition.y, sin(az) * dist);
gStrikeSeed = vec2(fract(r * 37.0), step(0.40, hash11(k * 8.93 + 4.0)));
}
}
#endif
gStrikeLand = gStrike;
return;
#ifdef LIGHTNING_FLASHES
float storm = thunderStrength * rainStrength;
if (storm > 0.05) {
const float PERIOD = 1.9;
float k = floor(gTime / PERIOD);
float r = hash11(k * 0.731 + 17.0);
if (r < 0.60 * storm) {
float t = gTime - k * PERIOD - hash11(k * 1.917 + 2.0) * 0.9;
float az = TAU * hash11(k * 2.371 + 3.1);
float dist = mix(220.0, 2400.0, pow(hash11(k * 4.133 + 0.7), 1.4));
gStrike = strikeFlicker(t, k) * mix(0.45, 1.15, hash11(k * 5.71 + 1.0)) * storm;
gStrikePos = vec3(cos(az) * dist, CLOUD_ALTITUDE + 45.0 + 70.0 * hash11(k * 6.13) - cameraPosition.y, sin(az) * dist);
gStrikeSeed = vec2(fract(r * 37.0), step(0.45, hash11(k * 8.93 + 4.0)));
}
}
if (lightningBoltPosition.w > 0.5) {
gStrike = max(gStrike, 0.75 + 0.45 * hash11(floor(gTime * 24.0)));
gStrikePos = vec3(lightningBoltPosition.x, CLOUD_ALTITUDE + 25.0 - cameraPosition.y, lightningBoltPosition.z);
gStrikeSeed = vec2(0.0);
}
#endif
gStrike *= LIGHTNING_BRIGHTNESS * mix(0.085, 1.0, gDayFactor);
gStrikeLand = gStrike * (lightningBoltPosition.w > 0.5 ? 1.0 : mix(1.0, 0.30, gDayFactor));
}
vec3 gAirVis = vec3(46.0, 1.3, 0.92);
vec2 gHazeLayer = vec2(40.0, 70.0);
float dayHash(float d) { return fract(sin(d * 12.9898 + 4.1414) * 43758.5453); }
vec3 airVisibilityNow() {
float t = float(worldTime);
float v = mix(14.0, 32.0, smoothstep(500.0, 4500.0, t));
v = mix(v, 46.0, smoothstep(5500.0, 8500.0, t));
v = mix(v, 17.0, smoothstep(9000.0, 12000.0, t));
v = mix(v, 34.0, smoothstep(13000.0, 16000.0, t));
v = mix(v, 14.0, smoothstep(21000.0, 23800.0, t));
float k = mix(dayHash(float(worldDay) - 1.0), dayHash(float(worldDay)), smoothstep(0.0, 3000.0, t));
#if AIR_DAY >= 0
k = float(AIR_DAY) * 0.1;
#endif
v *= exp2(mix(-0.55, 1.0, sqrt(k)));
float alpha = 1.3, albedo = 0.92;
v *= 1.0 + 1.4 * soak * (1.0 - rainStrength);
v *= mix(1.0, 0.55, inDesert); alpha = mix(alpha, 0.30, inDesert);
v *= mix(1.0, 0.62, max(inJungle, inSwamp)); alpha = mix(alpha, 0.55, max(inJungle, inSwamp)); albedo = mix(albedo, 0.97, max(inJungle, inSwamp));
v *= mix(1.0, 0.80, inOcean); alpha = mix(alpha, 0.70, inOcean); albedo = mix(albedo, 0.97, inOcean);
v *= mix(1.0, 1.60, winterSnow); alpha = mix(alpha, 1.45, winterSnow);
v = mix(v, max(v * mix(0.70, 0.50, thunderStrength), mix(14.0, 9.0, thunderStrength)), rainStrength * (1.0 - max(dryStorm, snowStorm)));
alpha = mix(alpha, 0.35, rainStrength);
albedo = mix(albedo, 0.97, rainStrength);
return vec3(max(v, 1.5), alpha, albedo);
}
void initGlobals() {
gSunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
gMoonDir = normalize(mat3(gbufferModelViewInverse) * moonPosition);
gLightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
gUpView = normalize(upPosition);
gSunDir = vec3(0.0, -0.8, -0.6); gMoonDir = -gSunDir;
gSunVis = smoothstep(-0.015, 0.048, gSunDir.y);
gMoonVis = smoothstep(-0.015, 0.075, gMoonDir.y);
gDayFactor = smoothstep(-0.14, 0.10, gSunDir.y);
float ph = abs(float(moonPhase) - 4.0) / 4.0;
gMoonPhaseLit = mix(0.12, 1.0, ph * ph);
gTime = frameTimeCounter;
gCloudTime = cloudClock;
float golden = smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - smoothstep(0.12, 0.40, gSunDir.y)) * (1.0 - 0.7 * rainStrength);
gGolden = golden;
#ifndef LATE_GOLD
#define LATE_GOLD 1.0
#endif
gLate = mix(vec3(1.0), vec3(1.17, 0.970, 0.60), LATE_GOLD * smoothstep(0.01, 0.10, gSunDir.y) * (1.0 - smoothstep(0.20, 0.60, gSunDir.y)) * (1.0 - rainStrength));
gShadeTint = mix(mix(vec3(1.0), vec3(0.89, 0.985, 1.13), 0.85 * gDayFactor * (1.0 - rainStrength)), vec3(0.60, 0.91, 1.21), 0.94 * golden);
gAirVis = airVisibilityNow();
{
float t = float(worldTime);
float stirred = smoothstep(500.0, 7000.0, t) * (1.0 - smoothstep(9000.0, 11800.0, t)) * step(t, 12000.0);
stirred = max(stirred, rainStrength);
gHazeLayer = vec2(mix(8.0, 60.0, stirred), mix(38.0, 80.0, stirred));
}
initStrike();
}
#ifndef VOXY_PATCH
uniform sampler2D noisetex;
#endif
float noise2(vec2 x) {
vec2 i = floor(x);
vec2 f = fract(x);
f = f * f * (3.0 - 2.0 * f);
#ifdef VOXY_PATCH
ivec2 p = ivec2(i);
return mix(mix(texelFetch(noisetex, p & 255, 0).r, texelFetch(noisetex, (p + ivec2(1, 0)) & 255, 0).r, f.x),
mix(texelFetch(noisetex, (p + ivec2(0, 1)) & 255, 0).r, texelFetch(noisetex, (p + ivec2(1, 1)) & 255, 0).r, f.x), f.y);
#else
vec4 g = textureGather(noisetex, (i + 1.0) / 256.0, 0);
return mix(mix(g.w, g.z, f.x), mix(g.x, g.y, f.x), f.y);
#endif
}
vec2 noise2v(vec2 x) {
vec2 i = floor(x);
vec2 f = fract(x);
f = f * f * (3.0 - 2.0 * f);
#ifdef VOXY_PATCH
ivec2 p = ivec2(i);
return mix(mix(texelFetch(noisetex, p & 255, 0).gb, texelFetch(noisetex, (p + ivec2(1, 0)) & 255, 0).gb, f.x),
mix(texelFetch(noisetex, (p + ivec2(0, 1)) & 255, 0).gb, texelFetch(noisetex, (p + ivec2(1, 1)) & 255, 0).gb, f.x), f.y);
#else
vec4 g = textureGather(noisetex, (i + 1.0) / 256.0, 1), b = textureGather(noisetex, (i + 1.0) / 256.0, 2);
return mix(mix(vec2(g.w, b.w), vec2(g.z, b.z), f.x), mix(vec2(g.x, b.x), vec2(g.y, b.y), f.x), f.y);
#endif
}
#define MAT_DEFAULT 0
#define MAT_WATER 1
#define MAT_LAVA 2
#define MAT_LEAVES 3
#define MAT_PLANT 4
#define MAT_PLANT_LOWER 5
#define MAT_PLANT_UPPER 6
#define MAT_VINE 7
#define MAT_WATER_PLANT 8
#define MAT_LILY 9
#define MAT_STEM 10
#define MAT_TURF 11
#define MAT_FIRE 20
#define MAT_TORCH 21
#define MAT_SOUL 24
#define MAT_MAGMA 26
#define MAT_PAVED 33
#define MAT_METAL 40
#define MAT_GEM 41
#define MAT_POLISHED 42
#define MAT_SNOW 43
#define MAT_SAND 44
#define MAT_WOOD 45
#define MAT_MASONRY 46
#define MAT_CLOTH 47
#define MAT_ORE 49
#define MAT_UNLIT 60
int natureOf(float id) {
int i = int(id + 0.5) - 10000;
#ifdef SOFT_LAND
if (i == 120 || i == MAT_TURF || i == MAT_SAND) return 1;
#endif
#ifdef ROUND_CROWNS
if (i == 121) return 2;
#endif
return 0;
}
int materialFromBlockId(float id) {
int i = int(id + 0.5);
if (i == 10012 || i == 10015 || i == 10018 || i == 10019) return MAT_PLANT;
if (i == 10016 || i == 10017) return MAT_LEAVES;
if (i == 10120 || i == 10121) return MAT_DEFAULT;
if (i == 10130) return MAT_WATER;
if (i == 10131) return MAT_FIRE;
if (i == 10246 || i == 10247) return MAT_MASONRY;
if (i == 10248) return MAT_TORCH;
if (i == 10249) return MAT_SOUL;
if (i >= 10100 && i <= 10115) return i == 10114 ? MAT_PLANT_LOWER : (i == 10115 ? MAT_PLANT_UPPER : MAT_PLANT);
if (i == 10013) return MAT_PLANT_LOWER;
if (i == 10014) return MAT_PLANT_UPPER;
return (i >= 10000 && i < 10256 && i != 10000 + MAT_TURF) ? i - 10000 : MAT_DEFAULT;
}
bool matIsFoliage(int m) { return m >= MAT_LEAVES && m <= MAT_STEM; }
#ifdef RIPPLES_ON
#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#endif
#ifndef LAKE_CALM_BIG
#define LAKE_CALM_BIG 0.55
#endif
#ifndef LAKE_CALM_SMALL
#define LAKE_CALM_SMALL 0.18
#endif
#ifndef NIGHT_CALM
#define NIGHT_CALM 0.30
#endif
#ifndef LAKE_CALM_MICRO
#define LAKE_CALM_MICRO 0.3
#endif
#define SURFACE_RIPPLES
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
bool insideVoxels(vec3 c) { return all(greaterThanEqual(c, vec3(1.0))) && all(lessThan(c, vec3(VOX_SIZE - 1))); }
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
const ivec3 SHAPE_SIZE = ivec3(384, 192, 384);
const uint SHAPE_AIR = 0u, SHAPE_LEAF = 1u, SHAPE_LAND = 2u, SHAPE_BARK = 3u, SHAPE_HARD = 4u;
const int SHAPE_DAYS = 5040;
ivec3 shapeCell(ivec3 world) { return ((world % SHAPE_SIZE) + SHAPE_SIZE) % SHAPE_SIZE; }
#if defined SHAPES && defined SHAPE_WRITER
layout(r16ui) uniform writeonly uimage3D shapeImg;
#endif
#if defined SHAPES && (defined STAGE_VERTEX || defined STAGE_TESS_CONTROL)
uniform usampler3D shapeTex;
uint shapeAt(ivec3 world) {
uint q = texelFetch(shapeTex, shapeCell(world), 0).r;
return (uint(frameCounter % SHAPE_DAYS + SHAPE_DAYS) - (q >> 3)) % uint(SHAPE_DAYS) <= 2u ? q & 7u : SHAPE_AIR;
}
#endif
#if defined SHAPES && defined STAGE_VERTEX
float shapeShare(ivec3 c) {
ivec3 d = SHAPE_SIZE / 2 - max(abs(c), abs(c + cameraPositionInt - previousCameraPositionInt));
return smoothstep(4.0, 34.0, float(min(d.x, min(d.y, d.z))));
}
vec3 softCorner(vec3 p, uint what, inout vec3 outward, out float soft) {
soft = 0.0;
ivec3 c = ivec3(floor(p + cameraPositionFract + 0.5)), w = c + cameraPositionInt;
vec3 whim = hash33(vec3(w & 1023)) - 0.5;
float share = shapeShare(c);
vec3 m = vec3(0.0), off = vec3(0.0);
float n = 0.0;
bool built = false;
#ifndef ROUND_CROWNS
bool all_ = what != SHAPE_LEAF || dot(p, p) < 48.0 * 48.0;
#else
const bool all_ = true;
#endif
if (share > 0.0 && all_) {
uint near_[8];
bool ground = false;
for (int k = 0; k < 8; k++) {
near_[k] = shapeAt(w - ivec3(k & 1, k >> 2, (k >> 1) & 1));
if (k > 3 && near_[k] >= SHAPE_LAND) ground = true;
}
for (int k = 0; k < 8; k++) {
uint q = near_[k];
if (k > 3 && q == SHAPE_AIR && ground && near_[k - 4] >= SHAPE_LAND) q = near_[k - 4];
if (q >= SHAPE_LAND || (what == SHAPE_LEAF && q == SHAPE_LEAF)) { m += 0.5 - vec3(ivec3(k & 1, k >> 2, (k >> 1) & 1)); n += 1.0; }
built = built || q == SHAPE_HARD;
}
}
if (what == SHAPE_LEAF) {
off = whim * vec3(0.46, 0.38, 0.46);
if (share <= 0.0) return off;
off += m / max(n, 1.0) * (mix(0.30, 0.55, smoothstep(1.0, 4.0, n)) * share);
vec3 wide = m * 0.5;
for (int k = 0; k < 6; k++) {
ivec3 d = ivec3(0), e = -ivec3(w.y & 1, w.z & 1, w.x & 1);
d[k >> 1] = (k & 1) == 0 ? 2 : -3;
e[k >> 1] = 0;
if (shapeAt(w + d + e) == SHAPE_LEAF) wide += sign(vec3(d));
}
float l = length(wide);
if (l > 0.2) outward = normalize(mix(outward, -wide / l, 0.86 * share));
soft = share;
return off;
}
if (share <= 0.0 || built || n < 0.5 || n > 7.5) return vec3(0.0);
vec3 g = m * 0.5;
float g2 = dot(g, g);
if (g2 > 1e-4) off = g * ((0.5 - n / 8.0) / g2);
if (what == SHAPE_BARK) {
ivec3 in_ = ivec3(sign(m)), here = w + min(in_, ivec3(0));
bool thick = in_.x != 0 && in_.z != 0 && shapeAt(here + ivec3(in_.x, 0, 0)) >= SHAPE_LAND;
off = clamp(off, vec3(-0.34), vec3(0.34)) * (thick || n > 3.5 ? 1.05 : 0.36) + whim * 0.09;
} else {
off = clamp(off, vec3(-0.36), vec3(0.36)) + whim * vec3(0.10, 0.09, 0.10);
}
float l = length(g);
if (l > 1e-3) {
vec3 up = -g / l;
if (what == SHAPE_LAND) {
vec2 slope = vec2(0.0);
for (int k = 0; k < 4; k++) {
ivec3 d = ivec3(k < 2 ? 2 - 5 * k : -(w.x & 1), 0, k < 2 ? -(w.z & 1) : 2 - 5 * (k - 2));
float h = float(shapeAt(w + d - ivec3(0, 1, 0)) >= SHAPE_LAND) + float(shapeAt(w + d) >= SHAPE_LAND) - 1.0;
slope += vec2(k < 2 ? sign(float(d.x)) : 0.0, k < 2 ? 0.0 : sign(float(d.z))) * h;
}
up = normalize(up + vec3(-slope.x, 0.0, -slope.y) * 0.24 * step(0.35, up.y));
}
outward = normalize(mix(outward, up, 0.92 * share));
}
soft = share;
return off * share;
}
#endif
float lavaSwell(vec2 p, float t) {
p += (noise2v(p * 0.023 + t * 0.0030) - 0.5) * 15.0;
return sin(dot(p, vec2( 0.172, 0.071)) + t * 0.50) * 0.42
+ sin(dot(p, vec2(-0.118, 0.262)) + t * 0.69 + 1.7) * 0.30
+ sin(dot(p, vec2( 0.430, -0.310)) + t * 0.95 + 4.1) * 0.18
+ sin(dot(p, vec2( 0.360, 0.720)) - t * 1.22 + 0.6) * 0.10;
}
const float LAVA_SWELL_MAX = 0.55;
const float LAVA_SWELL_MIN = 0.045;
const float BURST_CELL = 44.0, BURST_PERIOD = 8.0;
vec4 lavaBurst(vec2 cell, float t) {
vec3 h = hash33(vec3(cell, 5.0));
float clock = t + h.x * BURST_PERIOD * 5.0, k = floor(clock / BURST_PERIOD);
vec3 r = hash33(vec3(cell + k * 7.0, 23.0));
if (r.x > 0.34) return vec4(0.0, 0.0, -1.0, 0.0);
return vec4((cell + 0.5 + (r.yz - 0.5) * 0.7) * BURST_CELL, clock - k * BURST_PERIOD, fract(r.x * 97.0 + h.y));
}
vec2 burstSwell(vec2 p, float t) {
vec4 b = lavaBurst(floor(p / BURST_CELL), t);
if (b.z < 0.0 || b.z > 7.0) return vec2(0.0);
float r = length(p - b.xy), a = b.z;
float dome = exp(-r * r / 6.5) * smoothstep(0.0, 0.9, a) * (1.0 - smoothstep(2.4, 4.4, a));
float c = max(a - 0.9, 0.0) * 2.4;
float ring = exp(-sqr((r - c) / 1.4)) * exp(-max(a - 0.9, 0.0) * 0.5) * smoothstep(0.0, 1.6, c) * (1.0 - smoothstep(4.4, 6.4, r));
return vec2(dome * (0.60 + 0.10 * sin(t * 9.0)) + ring * 0.24, dome * 0.40 + ring * 0.10);
}
float lavaHeight(vec2 p, float t, float amp, bool sea) {
float h = lavaSwell(p, t) * amp;
#if defined WORLD_NETHER && defined NETHER_PARTICLES
if (sea) h += burstSwell(p, t).x * saturate(amp * 2.2 - 0.2);
#endif
return h;
}
#ifdef SURFACE_SHORE
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
#endif
const int GRASS_N = 512;
const int GRASS_MASK = GRASS_N - 1;
const float GRASS_CELLS = 10.0;
const float GRASS_REACH = float(GRASS_N / 2) / GRASS_CELLS - 2.0;
#ifdef GRASS_LIVING
#ifdef GRASS_WRITER
layout(r32ui) uniform uimage2D bodyImg;
#endif
uniform sampler2D grassTex;
vec3 grassTouch(vec3 root, float tall, out vec2 speed) {
speed = vec2(0.0);
float edge = max(abs(root.x), abs(root.z));
if (edge > GRASS_REACH - 1.0) return vec3(0.0);
vec2 q = (cameraPositionFract.xz + root.xz) * GRASS_CELLS - 0.5, f = fract(q);
ivec2 i = cameraPositionInt.xz * int(GRASS_CELLS) + ivec2(floor(q));
vec3 r = vec3(0.0);
float y = 0.0, w = 1e-4;
for (int k = 0; k < 4; k++) {
ivec2 o = ivec2(k & 1, k >> 1), c = (i + o) & GRASS_MASK;
vec2 m = mix(1.0 - f, f, vec2(o));
float e = m.x * m.y;
vec2 b = texelFetch(grassTex, c + ivec2(0, GRASS_N), 0).rg;
vec4 a = texelFetch(grassTex, c, 0);
r += e * vec3(a.rg, b.r);
speed += e * a.ba;
y += e * b.r * b.g; w += e * b.r;
}
float over = y / w - (root.y + cameraPositionFract.y);
float k = smoothstep(tall + 0.14, tall * 0.5, over) * smoothstep(-0.9, -0.45, over);
k *= 1.0 - smoothstep(GRASS_REACH - 6.0, GRASS_REACH - 1.0, edge);
speed *= k;
return r * k;
}
vec3 grassBend(vec3 p, vec3 toMid, int mat) {
if (mat != MAT_PLANT && mat != MAT_PLANT_LOWER && mat != MAT_PLANT_UPPER) return p;
vec3 mid = p + toMid;
float soil = mid.y - (mat == MAT_PLANT_UPPER ? 1.5 : 0.5), tall = mat == MAT_PLANT ? 0.85 : 1.80;
vec2 speed;
vec3 touch = grassTouch(vec3(mid.x, soil, mid.z), tall, speed);
float high = max(p.y - soil, 0.0), s = min(high / tall, 1.1);
p.xz += touch.xy * (tall * (mat == MAT_PLANT ? 0.52 : 0.36) * s * s);
p.y -= high * min(0.50 * touch.z + 0.30 * dot(touch.xy, touch.xy), 0.80);
return p;
}
#endif
uniform sampler2D gtexture;
uniform sampler2D normals;
#if defined LABPBR && defined PARALLAX && defined IRIS_FEATURE_CUSTOM_IMAGES
#define WEAR
#endif
#ifdef WEAR
const float WEAR_REACH = 60.0;
int wearSide(vec3 n) {
vec3 a = abs(n);
return a.x > max(a.y, a.z) ? (n.x > 0.0 ? 0 : 1) : (a.y > a.z ? (n.y > 0.0 ? 2 : 3) : (n.z > 0.0 ? 4 : 5));
}
ivec3 wearCell(ivec3 block, int side) { return ivec3(block.x & 127, block.y & 63, (block.z & 127) + 128 * side); }
void wearAxes(int side, out vec3 a, out vec3 b) {
a = side < 2 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
b = side == 2 || side == 3 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
}
uint wearPose(int side, vec3 T, vec3 B) {
vec3 a, b;
wearAxes(side, a, b);
bool turned = abs(dot(T, b)) > abs(dot(T, a));
return (turned ? 1u : 0u) | (dot(T, turned ? b : a) < 0.0 ? 2u : 0u) | (dot(B, turned ? a : b) < 0.0 ? 4u : 0u);
}
uint wearPlace(ivec2 corner) { return uint(corner.x >> 4) | uint(corner.y >> 4) << 11; }
uint wearEntry(ivec2 corner, int size, uint pose, int material) {
return wearPlace(corner) | uint(findMSB(size) - 4) << 22 | pose << 25 | (1u + uint((material >> 1) & 0x3FFF) % 7u + ((material & 1) != 0 ? 7u : 0u)) << 28;
}
uint wearPoseOf(uint e) { return (e >> 25) & 7u; }
void wearSteps(uint e, int side, out ivec3 across, out ivec3 down) {
vec3 a, b;
wearAxes(side, a, b);
uint pose = wearPoseOf(e);
bool turned = (pose & 1u) != 0u;
across = ivec3(turned ? b : a) * ((pose & 2u) != 0u ? -1 : 1);
down = ivec3(turned ? a : b) * ((pose & 4u) != 0u ? -1 : 1);
}
bool wearSame(uint e, uint f) { return (e >> 22) == (f >> 22); }
uniform usampler3D wearTex;
uint wearAt(ivec3 block, int side) { return texelFetch(wearTex, wearCell(block, side), 0).r; }
layout(r32ui) uniform writeonly uimage3D wearImg;
uint wearWrite(vec3 p, vec3 mid, vec3 n, vec3 t, vec2 uv, vec4 sprite, vec2 atlas, int material, out ivec3 block, out int side) {
block = ivec3(0);
side = 0;
if (dot(p, p) > sqr(WEAR_REACH + 4.0) || maxOf(abs(n)) < 0.999 || maxOf(abs(t)) < 0.99 || abs(maxOf(abs(mid)) - 0.5) > 0.02 || minOf(abs(mid)) < 0.48) return 0u;
vec2 ext = (sprite.zw - sprite.xy) * atlas;
int size = int(ext.x + 0.5);
if (abs(ext.x - ext.y) > 0.6 || size < 16 || size > 2048 || (size & (size - 1)) != 0) return 0u;
vec3 b = cross(n, t);
b *= dot(b, -mid) * (uv.y - 0.5 * (sprite.y + sprite.w)) < 0.0 ? -1.0 : 1.0;
block = cameraPositionInt + ivec3(floor(p + cameraPositionFract + mid));
side = wearSide(n);
uint e = wearEntry(ivec2(sprite.xy * atlas + 0.5), size, wearPose(side, t, b), material);
if (wearAt(block, side) != e) imageStore(wearImg, wearCell(block, side), uvec4(e));
return e;
}
#endif
#if defined RELIEF && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define CARVED
#endif
#ifdef CARVED
const int CARVE_DIR = 1024;
const int CARVE_SLOTS = 2048;
ivec2 carveSlotAt(int slot) { return ivec2(slot & 63, slot >> 6); }
int carveShift(ivec2 atlas) { int m = max(atlas.x, atlas.y); return m > 16384 ? 5 : (m > 8192 ? 4 : (m > 4096 ? 3 : 2)); }
int carveSize(uvec4 s) { return int(s.y & 4095u); }
int carveHand(uvec4 s) { return int((s.y >> 12) & 15u); }
uint carveKnown(uvec4 s) { return (s.y >> 16) & 15u; }
uint carvePlace(ivec3 block, int side) { return uint(block.x & 127) | uint(block.y & 63) << 7 | uint(block.z & 127) << 13 | uint(side) << 20; }
const int CARVE_NONE = 0, CARVE_CUT = 1, CARVE_RUBBLE = 2, CARVE_BRICK = 3, CARVE_WOOD = 4, CARVE_BARK = 5, CARVE_SMOOTH = 6, CARVE_ROUGH = 7, CARVE_LOOSE = 8, CARVE_ORE = 9;
int carveKind(float id, int m) {
int i = int(id + 0.5);
if (i == 10246) return CARVE_RUBBLE;
if (i == 10247) return CARVE_BRICK;
if (i == 10121) return CARVE_BARK;
if (m == MAT_MASONRY) return CARVE_CUT;
if (m == MAT_WOOD) return CARVE_WOOD;
if (m == MAT_POLISHED || m == MAT_METAL || m == MAT_GEM) return CARVE_SMOOTH;
if (m == MAT_SAND || m == MAT_SNOW || m == MAT_CLOTH || m == MAT_PAVED) return CARVE_LOOSE;
if (m == MAT_ORE) return CARVE_ORE;
if (m == MAT_DEFAULT) return CARVE_ROUGH;
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
if (m == MAT_MAGMA) return CARVE_SMOOTH;
#endif
return CARVE_NONE;
}
int carveRank(int k) { return k == CARVE_RUBBLE || k == CARVE_BRICK || k == CARVE_BARK || k == CARVE_ORE ? 2 : (k == CARVE_ROUGH ? 0 : 1); }
uniform usampler2D carveDirTex;
uniform usampler2D carveSlotTex;
layout(r32ui) coherent uniform uimage2D carveDirImg;
layout(rgba32ui) coherent uniform uimage2D carveSlotImg;
uint carveCount(uint entry, ivec3 block, int side) {
uint n = 0u;
#ifdef WEAR
ivec3 across, down;
wearSteps(entry, side, across, down);
for (int k = 0; k < 9; k++) if (k != 4 && wearSame(wearAt(block + across * (k % 3 - 1) + down * (k / 3 - 1), side), entry)) n++;
#endif
return n;
}
bool carveServes(uvec4 s, ivec2 corner, int n, int kind) {
int m = carveSize(s);
ivec2 c = ivec2(int(s.x & 65535u), int(s.x >> 16));
return m > n ? all(greaterThanEqual(corner, c)) && all(lessThanEqual(corner + n, c + m)) : m == n && corner == c && carveRank(kind) <= carveRank(carveHand(s));
}
void carveAsk(ivec2 atlas, vec4 sprite, int kind, uint entry, ivec3 block, int side) {
if (kind == CARVE_NONE) return;
vec2 size = vec2(atlas), ext = (sprite.zw - sprite.xy) * size;
if (abs(ext.x - ext.y) > 0.6 || ext.x < 15.4 || ext.x > 1024.6) return;
ivec2 cell = ivec2(0.5 * (sprite.xy + sprite.zw) * size) >> carveShift(atlas), corner = ivec2(floor(sprite.xy * size + 0.5));
if (any(greaterThanEqual(cell, ivec2(CARVE_DIR)))) return;
int n = int(ext.x + 0.5);
if (n < 1 << carveShift(atlas)) return;
uint e = texelFetch(carveDirTex, cell, 0).r;
if (e != 0u && e <= uint(CARVE_SLOTS)) {
uvec4 s = texelFetch(carveSlotTex, carveSlotAt(int(e) - 1), 0);
if (carveServes(s, corner, n, kind)) {
uint known = entry != 0u && carveKnown(s) < 8u && carveSize(s) == n ? carveCount(entry, block, side) : 0u, place = carvePlace(block, side);
if (known > carveKnown(s)) imageStore(carveSlotImg, carveSlotAt(int(e) - 1), uvec4(s.x, (s.y & ~(15u << 16)) | known << 16, (s.z & 255u) | place << 8, s.w));
return;
}
}
e = imageLoad(carveDirImg, cell).r;
if (e == 0xFFFFFFFFu) return;
if (e != 0u && e <= uint(CARVE_SLOTS)) {
uvec4 s = imageLoad(carveSlotImg, carveSlotAt(int(e) - 1));
if (carveSize(s) < 16 || carveServes(s, corner, n, kind)) return;
}
uint known = entry != 0u ? carveCount(entry, block, side) : 0u, place = entry != 0u ? carvePlace(block, side) : 0u;
if (imageAtomicCompSwap(carveDirImg, cell, e, 0xFFFFFFFFu) != e) return;
uint k = imageAtomicAdd(carveDirImg, ivec2(0, CARVE_DIR), 1u);
if (k < uint(CARVE_SLOTS)) {
imageStore(carveSlotImg, carveSlotAt(int(k)), uvec4(uint(corner.x) | (uint(corner.y) << 16), uint(n) | (uint(kind) << 12) | known << 16, place << 8, 0u));
memoryBarrier();
imageStore(carveDirImg, cell, uvec4(k + 1u));
} else imageStore(carveDirImg, cell, uvec4(0u));
}
#endif
#ifdef CARVED
#define CARVED_FACES
#endif
#include "/lib/settings.glsl"
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
#define DEPTHER_ON
#endif
#if defined DEPTHER_ON && defined CARVED_FACES
#define GB_PIECES
#endif
const vec2 WIND_DIR = vec2(0.946, 0.324);
float gWindBack = 0.0;
float windGust(vec2 xz) {
vec2 gp = xz * 0.021 - WIND_DIR * (frameTimeCounter - gWindBack) * 0.085;
float g = noise2(gp) * 0.65 + noise2(gp * 2.7 + 9.3) * 0.35;
return 0.25 + 1.5 * g * g;
}
float windStorm() { return 1.0 + 1.3 * rainStrength + 1.2 * thunderStrength * rainStrength; }
vec2 windWaveAt(vec2 q, float gust, float t) {
float late = (noise2(vec2(q.x * 0.050 - t * 0.21, q.y * 0.085) + 31.0) - 0.5) * 7.5 + (noise2(vec2(q.x * 0.16 - t * 0.67, q.y * 0.21) + 7.0) - 0.5) * 2.0;
float a = q.x * 0.80 - t * 3.40 + late, b = q.x * 1.28 + q.y * 0.46 - t * 4.90 + late * 1.5;
float front = 0.5 + 0.5 * sin(a - 0.55 * sin(a));
float press = 0.28 + 1.05 * front * sqrt(front) + 0.22 * (0.5 + 0.5 * sin(b));
return vec2(gust * press, sin(a * 0.5 + late) * 0.6 + sin(b + 1.0) * 0.4);
}
vec2 windWave(vec2 xz) { return windWaveAt(vec2(dot(xz, WIND_DIR), dot(xz, vec2(-WIND_DIR.y, WIND_DIR.x))), windGust(xz), frameTimeCounter - gWindBack); }
vec3 wavingOffset(vec3 worldPos, int mat, bool top, float skyLight) {
if (!matIsFoliage(mat)) return vec3(0.0);
float t = (gTime - gWindBack) * (mat == MAT_WATER_PLANT ? 0.6 : 1.0);
float exposure = saturate(skyLight * 1.4 - 0.2);
float storm = windStorm(), gust = windGust(worldPos.xz);
vec2 wave = windWave(worldPos.xz);
float ph = dot(worldPos, vec3(0.71, 0.37, 0.53));
float f1 = sin(t * 2.30 + ph * 1.9);
float f2 = sin(t * 3.70 + ph * 3.1 + 1.7);
float f3 = sin(t * 1.15 + ph * 0.7 + 0.4);
float amp = 0.0;
vec3 off = vec3(0.0);
if (mat == MAT_LEAVES) {
#ifdef WAVING_LEAVES
amp = 0.030;
off = vec3(f1 * WIND_DIR.x + f2 * 0.35, f3 * 0.45, f1 * WIND_DIR.y - f2 * 0.35) * amp * (0.6 + 0.6 * gust);
off.xz += WIND_DIR * (wave.x - 0.5) * 0.045;
#endif
} else {
#ifdef WAVING_PLANTS
if (mat == MAT_PLANT) amp = top ? 0.105 : 0.0;
else if (mat == MAT_PLANT_LOWER) amp = top ? 0.060 : 0.0;
else if (mat == MAT_PLANT_UPPER) amp = top ? 0.130 : 0.060;
else if (mat == MAT_VINE) amp = 0.022;
else if (mat == MAT_WATER_PLANT) { amp = 0.050; gust = 1.0; storm = 1.0; exposure = 1.0; wave = vec2(0.50 * sin(t * 1.15 + worldPos.y * 0.95 + worldPos.x * 0.31), 0.90 * sin(t * 0.83 + worldPos.y * 1.20 + worldPos.z * 0.27)); }
else if (mat == MAT_LILY) { amp = 0.0; }
else if (mat == MAT_STEM) amp = top ? 0.022 : 0.012;
float tremble = 0.35 + 0.65 * min(gust, 1.2);
vec2 h = WIND_DIR * (wave.x * 1.55 + f1 * 0.16 * tremble) + vec2(-WIND_DIR.y, WIND_DIR.x) * (wave.y * 0.22 + f2 * 0.14 * tremble);
off.xz = h * amp;
off.y = -dot(off.xz, off.xz) * 1.8;
#endif
}
return off * exposure * storm * WAVING_STRENGTH;
}
#ifdef ROUND_CROWNS
vec3 crownWhim(vec3 p) {
return (hash33(vec3((ivec3(floor(p + cameraPositionFract + 0.5)) + cameraPositionInt) & 1023)) - 0.5) * vec3(0.46, 0.38, 0.46);
}
#endif
#ifdef VOXEL_LIGHT
uniform usampler3D voxelTex;
#endif
float lavaRoom(vec3 c) {
#ifdef VOXEL_LIGHT
vec3 v = voxelCoord(c - vec3(0.0, 0.5, 0.0));
if (!insideVoxels(v - vec3(7.0, 0.0, 7.0)) || !insideVoxels(v + vec3(7.0, 0.0, 7.0))) return 1.0;
const float reach[4] = float[4](0.6, 1.6, 3.4, 6.2);
for (int r = 0; r < 4; r++) {
for (int k = 0; k < 8; k++) {
vec2 d = k < 4 ? vec2(float((k & 1) * 2 - 1), float((k >> 1) * 2 - 1)) * 0.75 : (k < 6 ? vec2(float((k & 1) * 2 - 1), 0.01) : vec2(0.01, float((k & 1) * 2 - 1)));
uint q = texelFetch(voxelTex, ivec3(v + vec3(d.x, 0.0, d.y) * reach[r]), 0).r;
if (voxelKind(q) == VOX_SOLID) return mix(1.0, float(r) / 4.0, smoothstep(7.0, 22.0, min(minOf(v.xz), minOf(vec2(VOX_SIZE.xz) - v.xz))));
}
}
return 1.0;
#else
return 0.12;
#endif
}
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_tangent;
in vec4 at_midBlock;
out vec2 vUv;
out vec2 vLight;
out vec4 vColor;
out vec3 vNormal;
out vec4 vTangent;
out vec3 vWorldPos;
flat out int vMaterial;
flat out float vLightLevel;
flat out vec4 vSprite;
#ifdef GB_PIECES
vec4 wholeSprite(vec2 atlas) {
vec2 ext = (vSprite.zw - vSprite.xy) * atlas;
vec3 l = 0.5 - at_midBlock.xyz / 64.0, N = gl_Normal;
if (abs(ext.x - ext.y) < 0.6) {
vec2 e = abs(N.y) > 0.5 ? l.xz : (abs(N.z) > 0.5 ? l.xy : l.zy);
return all(lessThan(abs(e - round(e)), vec2(0.02))) ? vSprite : vec4(0.0);
}
float n = max(ext.x, ext.y);
vec2 st;
if (N.y > 0.5) st = l.xz;
else if (N.y < -0.5) st = vec2(l.x, 1.0 - l.z);
else if (N.z > 0.5) st = vec2(l.x, 1.0 - l.y);
else if (N.z < -0.5) st = vec2(1.0 - l.x, 1.0 - l.y);
else if (N.x > 0.5) st = vec2(1.0 - l.z, 1.0 - l.y);
else if (N.x < -0.5) st = vec2(l.z, 1.0 - l.y);
else return vSprite;
vec2 corner = vUv * atlas - st * n;
if (ext.x > ext.y) corner.x = vSprite.x * atlas.x; else corner.y = vSprite.y * atlas.y;
corner = floor(corner + 0.5);
int k = int(n + 0.5);
if (k < 16 || (k & (k - 1)) != 0 || any(lessThan(vSprite.xy * atlas, corner - 0.6)) || any(greaterThan(vSprite.zw * atlas, corner + n + 0.6))
|| any(greaterThan(mod(corner + 0.5, n), vec2(1.0)))) return vSprite;
return vec4(corner, corner + n) / atlas.xyxy;
}
#endif
void main() {
initGlobals();
vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
vLight = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
vLight = saturate((vLight - 1.0 / 32.0) * (32.0 / 30.0));
vColor = gl_Color;
vec2 halfSprite = abs(vUv - mc_midTexCoord);
vSprite = vec4(mc_midTexCoord - halfSprite, mc_midTexCoord + halfSprite);
vMaterial = MAT_DEFAULT;
vLightLevel = -1.0;
vMaterial = materialFromBlockId(mc_Entity.x);
#ifdef IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE
vLightLevel = at_midBlock.w / 15.0;
#endif
#ifdef GB_UNLIT
vMaterial = MAT_UNLIT;
#endif
vec3 viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
#if defined CARVED_FACES || (defined GB_TERRAIN && defined WEAR)
if ((gl_VertexID & 3) == 0 && dot(viewPos, viewPos) < 110.0 * 110.0) {
uint entry = 0u;
ivec3 block = ivec3(0);
int side = 0;
#ifdef WEAR
if (textureSize(normals, 0).x > 1 && textureLod(gtexture, mc_midTexCoord, 4.0).a > 0.9)
entry = wearWrite((gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz, at_midBlock.xyz / 64.0, gl_Normal, at_tangent.xyz, vUv, vSprite, vec2(textureSize(gtexture, 0)),
(vMaterial + int(mc_Entity.x + 0.5) * 5) * 2 + (minOf(gl_Color.rgb) < 0.98 ? 1 : 0), block, side);
#endif
#ifdef CARVED_FACES
#ifdef GB_PIECES
carveAsk(textureSize(gtexture, 0), wholeSprite(vec2(textureSize(gtexture, 0))), carveKind(mc_Entity.x, vMaterial), entry, block, side);
#else
carveAsk(textureSize(gtexture, 0), vSprite, carveKind(mc_Entity.x, vMaterial), entry, block, side);
#endif
#endif
}
#endif
vNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
vec3 outward = vNormal;
#if defined WAVING_PLANTS || defined WAVING_LEAVES || defined ROUND_CROWNS || defined SHAPES
if (matIsFoliage(vMaterial)) {
vec3 playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz, still = playerPos;
bool top = gl_MultiTexCoord0.t < mc_midTexCoord.t;
vec3 sway = dot(still, still) < 96.0 * 96.0 ? wavingOffset(still + cameraPosition, vMaterial, top, vLight.y) : vec3(0.0);
playerPos += sway;
#if defined ROUND_CROWNS || defined SHAPES
if (vMaterial == MAT_LEAVES) {
#ifdef SHAPES
float soft;
vec3 off = softCorner(still, SHAPE_LEAF, outward, soft);
#else
vec3 off = crownWhim(still);
#endif
#ifdef ROUND_CROWNS
if (minOf(abs(at_midBlock.xyz)) > 30.5) playerPos += off;
vNormal = outward;
#endif
}
#endif
viewPos = (gbufferModelView * vec4(playerPos, 1.0)).xyz;
}
#endif
#ifdef SHAPES
int nature = natureOf(mc_Entity.x);
if (nature != 0 && minOf(abs(at_midBlock.xyz)) > 30.5) {
vec3 playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
float soft;
playerPos += softCorner(playerPos, nature == 1 ? SHAPE_LAND : SHAPE_BARK, outward, soft);
viewPos = (gbufferModelView * vec4(playerPos, 1.0)).xyz;
vColor.a = mix(vColor.a, 1.0, 0.72 * soft);
vNormal = outward;
}
#endif
if ((vMaterial == MAT_PLANT || vMaterial == MAT_PLANT_LOWER || vMaterial == MAT_PLANT_UPPER) && abs(gl_Normal.y) < 0.5) {
float up = saturate(0.5 - at_midBlock.y / 64.0);
if (vMaterial == MAT_PLANT_LOWER) up *= 0.62; else if (vMaterial == MAT_PLANT_UPPER) up = 0.62 + 0.38 * up;
vColor.a *= mix(0.06, 1.0, smoothstep(-0.10, 0.92, up));
}
#if defined GRASS_LIVING
if (vMaterial >= MAT_PLANT && vMaterial <= MAT_PLANT_UPPER) {
vec3 playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
viewPos = (gbufferModelView * vec4(grassBend(playerPos, at_midBlock.xyz / 64.0, vMaterial), 1.0)).xyz;
}
#endif
#ifdef LAVA_WAVES
if (vMaterial == MAT_LAVA) {
float y = 0.5 - at_midBlock.y / 64.0;
vec3 playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
float amp = mix(LAVA_SWELL_MIN, LAVA_SWELL_MAX * LAVA_WAVE_HEIGHT, lavaRoom(playerPos));
if (y > 0.05 && y < 0.95) {
playerPos.y += lavaHeight(playerPos.xz + cameraPosition.xz, gTime, amp, abs(playerPos.y + cameraPosition.y - 31.8) < 0.5) * saturate(y * 1.2);
viewPos = (gbufferModelView * vec4(playerPos, 1.0)).xyz;
}
vColor = vec4(amp, 1.0, 1.0, 1.0);
}
#endif
gl_Position = gl_ProjectionMatrix * vec4(viewPos, 1.0);
gl_Position.xy += taaJitterNdc() * gl_Position.w;
vWorldPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
vWorldPos += cameraPosition;
vTangent = vec4(normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * at_tangent.xyz)), -at_tangent.w);
}

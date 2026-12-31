#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define PROGRAM_SHADOW
#define WORLD_NETHER
#define STAGE_VERTEX
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform ivec3 previousCameraPositionInt;
uniform vec3 cameraPositionFract;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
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
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
vec3 srgbToLinear(vec3 c) {
return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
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
#define MAT_GLASS 30
#define MAT_ICE 31
#define MAT_SLIME 32
#define MAT_SAND 44
#define MAT_MASONRY 46
#define GROWS_NOT 0
#define GROWS_TURF 1
#define GROWS_SHORT 2
#define GROWS_TALL 3
#define GROWS_TALL_TOP 4
#define GROWS_SOFT 5
#define GROWS_DOUBLE 6
#define GROWS_DOUBLE_TOP 7
#define GROWS_WOODY 8
#define GROWS_GRAIN 9
#define GROWS_GREEN 10
#define GROWS_CROWN 11
#define GROWS_NEEDLES 12
#define GROWS_BLOSSOM 13
#define GROWS_FERN 14
#define GROWS_FLOWER 20
int growsAs(float id) {
int i = int(id + 0.5) - 10000;
if (i == MAT_TURF) return GROWS_TURF;
if (i == 12) return GROWS_SHORT;
if (i == 13) return GROWS_TALL;
if (i == 14) return GROWS_TALL_TOP;
if (i == 15) return GROWS_WOODY;
if (i >= 100 && i <= 108) return GROWS_FLOWER + i - 100;
if (i >= 113 && i <= 115) return GROWS_FERN + i - 113;
if (i == 18) return GROWS_GRAIN;
if (i == 19) return GROWS_GREEN;
if (i == MAT_PLANT) return GROWS_SOFT;
if (i == MAT_PLANT_LOWER) return GROWS_DOUBLE;
if (i == MAT_PLANT_UPPER) return GROWS_DOUBLE_TOP;
#ifdef LEAVES_3D
if (i == MAT_LEAVES) return GROWS_CROWN;
if (i == 16) return GROWS_NEEDLES;
if (i == 17) return GROWS_BLOSSOM;
#endif
return GROWS_NOT;
}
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
const int shadowMapResolution = 3072; // [1024 1536 2048 3072 4096 6144 8192]
const float shadowDistance = 192.0; // [96.0 128.0 160.0 192.0 224.0 256.0 320.0 384.0 512.0]
const float shadowDistanceRenderMul = 1.0;
const float shadowIntervalSize = 2.0;
const bool shadowHardwareFiltering = true;
const float sunPathRotation = SUN_PATH_ROTATION;
const float ambientOcclusionLevel = 1.0;
const float eyeBrightnessHalflife = 4.0;
const float wetnessHalflife = 160.0;
const float drynessHalflife = 400.0;
const float centerDepthHalflife = 1.2;
const float SHADOW_DISTORT = 0.88;
const float SHADOW_Z_SCALE = 0.25;
float shadowDistortFactor(vec2 clipXY) {
return length(clipXY) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT);
}
vec3 shadowDistort(vec3 clip) {
clip.xy /= shadowDistortFactor(clip.xy);
clip.z *= SHADOW_Z_SCALE;
return clip;
}
#ifdef RIPPLES_ON
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
bool insideVoxels(vec3 c) { return all(greaterThanEqual(c, vec3(1.0))) && all(lessThan(c, vec3(VOX_SIZE - 1))); }
const uint VOX_STANDS = 1u;
const uint VOX_TINT = 2u;
const uint VOX_SOLID = 4u;
const uint VOX_LIGHT = 8u;
uint voxelPack(uint kind, float level, float bright, vec3 c) {
uvec3 q = uvec3(saturate(c) * 63.0 + 0.5);
return (kind << 28) | (uint(saturate(level) * 15.0 + 0.5) << 24) | (uint(saturate(bright) * 63.0 + 0.5) << 18)
| (q.r << 12) | (q.g << 6) | q.b;
}
#define SHAPE_WRITER
const ivec3 SHAPE_SIZE = ivec3(384, 192, 384);
const uint SHAPE_AIR = 0u, SHAPE_LEAF = 1u, SHAPE_LAND = 2u, SHAPE_BARK = 3u, SHAPE_HARD = 4u;
const int SHAPE_DAYS = 5040;
ivec3 shapeCell(ivec3 world) { return ((world % SHAPE_SIZE) + SHAPE_SIZE) % SHAPE_SIZE; }
#if defined SHAPES && defined SHAPE_WRITER
layout(r16ui) uniform writeonly uimage3D shapeImg;
void shapeReport(vec3 p, uint what) {
ivec3 c = ivec3(floor(p + cameraPositionFract));
if (any(greaterThan(abs(c), SHAPE_SIZE / 2 - 2))) return;
imageStore(shapeImg, shapeCell(c + cameraPositionInt), uvec4(what | (uint(frameCounter % SHAPE_DAYS) << 3)));
}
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
#define SMOKE_WRITER
#if defined REAL_SMOKE && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && !defined WORLD_END
#define SMOKE_ON
#endif
const int SMOKE_ROW = 1025, SMOKE_LIST = 1029, SMOKE_MAX = 10;
ivec2 smokeCell(int k, int turn) { return ivec2(k & 1023, SMOKE_ROW + (turn & 1) * 2 + ((k >> 10) & 1)); }
uint smokePack(ivec3 cell, float sky, uint kind) { return uint(cell.x & 511) | (uint(cell.z & 511) << 9) | (uint(clamp(cell.y + 64, 0, 511)) << 18) | (uint(saturate(sky) * 15.0 + 0.5) << 27) | (kind << 31); }
#if defined SMOKE_ON && defined SMOKE_WRITER
layout(r32ui) uniform uimage2D carveDirImg;
void smokeReport(vec3 middle, float sky, uint kind) {
if (max(abs(middle.x), abs(middle.z)) > 250.0) return;
ivec3 c = ivec3(floor(middle + cameraPositionFract)) + cameraPositionInt;
if (c.y < -64 || c.y > 447) return;
uint h = uint(c.x) * 0x9E3779B1u ^ uint(c.y) * 0x85EBCA77u ^ uint(c.z) * 0xC2B2AE3Du;
h ^= h >> 15;
imageStore(carveDirImg, smokeCell(int((h * 0x2C1B3C6Du) >> 21), frameCounter), uvec4(smokePack(c, sky, kind)));
imageStore(carveDirImg, ivec2(1021 + (frameCounter & 1), SMOKE_LIST), uvec4(1u));
}
#endif
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
#if (defined VOXEL_LIGHT || defined GRASS_LIVING || defined ROUND_CROWNS || defined SHAPES || defined SMOKE_ON) && !defined SHADOW_BODIES
in vec4 at_midBlock;
#endif
#if defined VOXEL_LIGHT && !defined SHADOW_BODIES
uniform sampler2D gtexture;
layout(r32ui) uniform uimage3D voxelImg;
vec4 spriteColor(vec2 uv, float favourBright, out float bright) {
vec2 halfSize = abs(uv - mc_midTexCoord);
vec3 sum = vec3(0.0);
float wsum = 0.0, asum = 0.0;
bright = 0.0;
for (int j = 0; j < 4; j++) {
for (int i = 0; i < 4; i++) {
vec2 q = (vec2(float(i), float(j)) + 0.5) * 0.5 - 1.0;
vec4 t = textureLod(gtexture, mc_midTexCoord + halfSize * q, 0.0);
asum += t.a;
if (t.a < 0.1) continue;
vec3 c = t.rgb * gl_Color.rgb;
float m = maxOf(c);
bright = max(bright, m);
float w = pow(max(m, 1e-3), favourBright);
sum += srgbToLinear(c) * w;
wsum += w;
}
}
return vec4(sum / max(wsum, 1e-6), asum / 16.0);
}
void reportBlock(vec3 playerPos, vec2 uv, int mat) {
vec3 c = voxelCoord(playerPos + at_midBlock.xyz / 64.0);
if (!insideVoxels(c)) return;
uint v = 0u;
float bright;
if (at_midBlock.w > 0.5) {
vec3 col = spriteColor(uv, 7.0, bright).rgb;
col /= max(maxOf(col), 1e-4);
col = pow(col, vec3(1.45));
float flame = smoothstep(0.25, 0.45, col.g) * step(0.9, col.r) * (1.0 - smoothstep(0.80, 0.97, col.b / max(col.g, 1e-3)));
col = mix(col, vec3(1.0, 0.44, 0.13), 0.82 * flame);
v = voxelPack(VOX_LIGHT, at_midBlock.w / 15.0, bright, col);
} else if (mat == MAT_WATER) {
v = voxelPack(VOX_TINT, 0.0, saturate(((gl_TextureMatrix[1] * gl_MultiTexCoord1).y - 1.0 / 32.0) * (32.0 / 30.0)), vec3(0.72, 0.93, 0.98));
} else if (mat == MAT_LEAVES) {
vec3 leaf = srgbToLinear(textureLod(gtexture, mc_midTexCoord, 3.0).rgb * gl_Color.rgb);
float m = max(maxOf(leaf), 1e-3);
v = voxelPack(VOX_TINT, 1.0, sqrt(m), sqrt(leaf / m));
} else if (mat == MAT_GLASS || mat == MAT_ICE || mat == MAT_SLIME) {
vec4 g = spriteColor(uv, 0.0, bright);
vec3 pig = g.rgb / max(maxOf(g.rgb), 1e-3);
v = voxelPack(VOX_TINT, 0.0, 0.0, mix(vec3(1.0), pig * pig, smoothstep(0.15, 0.55, g.a)));
} else if (!matIsFoliage(mat)) {
if (all(greaterThan(abs(at_midBlock.xyz), vec3(31.4)))) {
vec3 a = srgbToLinear(textureLod(gtexture, mc_midTexCoord, 4.0).rgb * gl_Color.rgb);
float m = max(maxOf(a), 1e-3);
v = voxelPack(VOX_SOLID, 0.0, sqrt(m), sqrt(a / m));
} else {
bool lies = at_midBlock.y > 18.0 && minOf(abs(at_midBlock.xz)) > 27.0;
v = voxelPack(VOX_STANDS, lies ? 1.0 : 0.8, 0.0, vec3(0.0));
}
} else {
int grows = growsAs(mc_Entity.x);
if (grows == GROWS_SOFT || grows == GROWS_DOUBLE || grows == GROWS_WOODY || grows >= GROWS_FERN || mat == MAT_STEM) {
bool carpet = mat == MAT_STEM && gl_Normal.y > 0.9 && at_midBlock.y > 18.0 && minOf(abs(at_midBlock.xz)) > 27.0;
v = voxelPack(VOX_STANDS, carpet ? 1.0 : 0.0, 0.0, vec3(0.0));
}
}
if (v != 0u) imageAtomicMax(voxelImg, ivec3(c), v);
}
#endif
out vec2 vUv;
out vec3 vColor;
out vec3 vPlayerPos;
flat out int vMaterial;
void main() {
initGlobals();
vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
vColor = gl_Color.rgb;
vMaterial = materialFromBlockId(mc_Entity.x);
vec3 sv = (gl_ModelViewMatrix * gl_Vertex).xyz, playerPos0 = (shadowModelViewInverse * vec4(sv, 1.0)).xyz;
#if defined VOXEL_LIGHT && !defined SHADOW_BODIES
reportBlock((shadowModelViewInverse * vec4(sv, 1.0)).xyz, vUv, vMaterial);
#endif
#if defined SMOKE_ON && !defined SHADOW_BODIES
if ((gl_VertexID & 3) == 0) {
int id = int(mc_Entity.x + 0.5);
if (id == 10248 || id == 10249 || id == 10020) smokeReport(playerPos0 + at_midBlock.xyz / 64.0, saturate(((gl_TextureMatrix[1] * gl_MultiTexCoord1).y - 1.0 / 32.0) * (32.0 / 30.0)), id == 10020 ? 1u : 0u);
}
#endif
#if defined WAVING_PLANTS || defined WAVING_LEAVES || defined ROUND_CROWNS
if (matIsFoliage(vMaterial)) {
vec2 lm = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
lm = saturate((lm - 1.0 / 32.0) * (32.0 / 30.0));
vec3 playerPos = (shadowModelViewInverse * vec4(sv, 1.0)).xyz, still = playerPos;
bool top = gl_MultiTexCoord0.t < mc_midTexCoord.t;
playerPos += wavingOffset(still + cameraPosition, vMaterial, top, lm.y);
#if defined ROUND_CROWNS && !defined SHADOW_BODIES
if (vMaterial == MAT_LEAVES && minOf(abs(at_midBlock.xyz)) > 30.5) {
#ifdef SHAPES
vec3 out_ = vec3(0.0);
float soft;
playerPos += softCorner(still, SHAPE_LEAF, out_, soft);
#else
playerPos += crownWhim(still);
#endif
}
#endif
sv = (shadowModelView * vec4(playerPos, 1.0)).xyz;
}
#endif
#if defined SHAPES && !defined SHADOW_BODIES
int nature = natureOf(mc_Entity.x);
if ((gl_VertexID & 3) == 0 && (!matIsFoliage(vMaterial) || vMaterial == MAT_LEAVES))
shapeReport(playerPos0 + at_midBlock.xyz / 64.0, vMaterial == MAT_LEAVES ? SHAPE_LEAF : (nature == 1 ? SHAPE_LAND : (nature == 2 ? SHAPE_BARK : SHAPE_HARD)));
if (nature != 0 && minOf(abs(at_midBlock.xyz)) > 30.5) {
vec3 playerPos = (shadowModelViewInverse * vec4(sv, 1.0)).xyz, out_ = vec3(0.0);
float soft;
sv = (shadowModelView * vec4(playerPos + softCorner(playerPos, nature == 1 ? SHAPE_LAND : SHAPE_BARK, out_, soft), 1.0)).xyz;
}
#endif
#if defined GRASS_LIVING && !defined SHADOW_BODIES
if (vMaterial >= MAT_PLANT && vMaterial <= MAT_PLANT_UPPER) {
vec3 playerPos = (shadowModelViewInverse * vec4(sv, 1.0)).xyz;
sv = (shadowModelView * vec4(grassBend(playerPos, at_midBlock.xyz / 64.0, vMaterial), 1.0)).xyz;
}
#endif
#if defined LAVA_WAVES && !defined SHADOW_BODIES
if (vMaterial == MAT_LAVA && gl_Normal.y > 0.5) sv += mat3(shadowModelView) * vec3(0.0, -0.07 - 0.55 * LAVA_WAVE_HEIGHT, 0.0);
#endif
vPlayerPos = (shadowModelViewInverse * vec4(sv, 1.0)).xyz;
vec4 clip = gl_ProjectionMatrix * vec4(sv, 1.0);
clip.xyz = shadowDistort(clip.xyz);
gl_Position = clip;
}

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define GB_WATER
#define PROGRAM_GBUFFERS_WATER
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
vec3 eyePlace() { return vec3(((cameraPositionInt + 8192) & 16383) - 8192) + cameraPositionFract; }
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
uniform int isEyeInWater;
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
float hash11(float p) {
p = fract(p * 0.1031);
p *= p + 33.33;
p *= p + p;
return fract(p);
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
#endif
if (lightningBoltPosition.w > 0.5) {
gStrike = max(gStrike, 0.75 + 0.45 * hash11(floor(gTime * 24.0)));
gStrikePos = vec3(lightningBoltPosition.x, CLOUD_ALTITUDE + 25.0 - cameraPosition.y, lightningBoltPosition.z);
gStrikeSeed = vec2(0.0);
}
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
uniform sampler2D colortex4;
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0
#endif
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
#if defined CLOUD_LOW_LAYER || defined CLOUD_OLD_CUMULUS
#define CLOUD_FAIR_DECK
#endif
#ifndef CLOUD_MS_FADE
#define CLOUD_MS_FADE 0.50
#endif
#ifndef CLOUD_MS_KEEP
#define CLOUD_MS_KEEP 0.62
#endif
#ifndef CU_FULL
#define CU_FULL 0.0
#endif
#ifndef CU_SLOPE
#define CU_SLOPE 0.150
#endif
#ifndef CU_LUMP
#define CU_LUMP 0.62
#endif
#ifndef CU_KNOB
#define CU_KNOB 0.40
#endif
#ifndef CU_BITE
#define CU_BITE 1.25
#endif
#ifndef CU_FIRM
#define CU_FIRM 2.6
#endif
#ifndef CU_SUN
#define CU_SUN 5.6
#endif
#ifndef CU_KEEP
#define CU_KEEP 0.50
#endif
#ifndef CU_REACH
#define CU_REACH 0.62
#endif
#ifndef CU_SKYFILL
#define CU_SKYFILL 1.0
#endif
#ifndef CU_AGAINST
#define CU_AGAINST 0.62
#endif
#ifndef CU_BAGS
#define CU_BAGS 1.9
#endif
#ifndef CU_FOLD
#define CU_FOLD 0.46
#endif
#ifndef CU_GROUND
#define CU_GROUND 0.30
#endif
#ifndef CLOUD_LEAK
#define CLOUD_LEAK 0.10
#endif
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
#ifndef VOXY_PATCH
uniform float nearSea;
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
#define MAT_DEFAULT 0
#define MAT_WATER 1
#define MAT_LEAVES 3
#define MAT_PLANT 4
#define MAT_PLANT_LOWER 5
#define MAT_PLANT_UPPER 6
#define MAT_TURF 11
#define MAT_FIRE 20
#define MAT_TORCH 21
#define MAT_SOUL 24
#define MAT_MASONRY 46
#define MAT_WATER_PANE 61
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
bool waterStands(float id) { return int(id + 0.5) == 10130; }
#ifdef RIPPLES_ON
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
const int SHORE_N = 192;
const int SHORE_PAGES = 3;
const vec2 SWELL_K[3] = vec2[3](vec2(118.0, 31.0), vec2(-94.0, 99.0), vec2(-34.0, -126.0));
const vec2 SWELL_DIR[3] = vec2[3](vec2(0.967180, 0.254090), vec2(-0.688559, 0.725184), vec2(-0.260522, -0.965466));
const float SWELL_P[3] = float[3](6.1042, 5.4552, 5.7064);
const float SURF_C0 = 5.5;
const float SURF_CS = 2.6;
const float SURF_K = 0.55;
const float SURF_DEEP = (SURF_C0 * SURF_C0 - SURF_CS * SURF_CS) / (2.0 * SURF_K);
#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D shoreTexA;
uniform bool isRiding;
uniform vec3 relativeEyePosition;
uniform sampler2D foamTex;
vec3 swellShare() { return texelFetch(colortex4, ivec2(297, 512), 0).rgb; }
vec4 shorePage(vec2 xz, int page) {
vec2 p = clamp((xz + cameraPositionFract.xz) / float(SHORE_N) + 0.5, 0.5 / float(SHORE_N), 1.0 - 0.5 / float(SHORE_N));
return textureLod(shoreTexA, vec2(p.x, (p.y + float(page)) / float(SHORE_PAGES)), 0.0);
}
float shoreDistance(vec2 xz) {
vec2 p = clamp(xz + cameraPositionFract.xz + float(SHORE_N / 2) - 0.5, vec2(2.0), vec2(float(SHORE_N) - 4.0));
vec2 i = floor(p), f = p - i, f2 = f * f, f3 = f2 * f;
vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0, w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0, w3 = f3 / 6.0, w2 = 1.0 - w0 - w1 - w3;
vec2 g0 = w0 + w1, g1 = w2 + w3;
const vec2 S = 1.0 / vec2(float(SHORE_N), float(SHORE_N * SHORE_PAGES));
vec2 c0 = (i - 0.5 + w1 / g0) * S, c1 = (i + 1.5 + w3 / g1) * S;
return g0.y * (g0.x * textureLod(shoreTexA, vec2(c0.x, c0.y), 0.0).r + g1.x * textureLod(shoreTexA, vec2(c1.x, c0.y), 0.0).r)
+ g1.y * (g0.x * textureLod(shoreTexA, vec2(c0.x, c1.y), 0.0).r + g1.x * textureLod(shoreTexA, vec2(c1.x, c1.y), 0.0).r);
}
float shoreFade(vec2 xz) { return 1.0 - smoothstep(float(SHORE_N / 2) - 26.0, float(SHORE_N / 2) - 6.0, maxOf(abs(xz))); }
vec2 shoreWorld(vec2 xz) { return eyePlace().xz + xz; }
float surfSize(float open) {
open = max(open, 44.0 * nearSea * smoothstep(13.0, 24.0, open));
return smoothstep(9.0, 40.0, open);
}
float surfTall(float size) {
return mix(0.16, 1.25, size * size) * (1.0 + 0.30 * rainStrength + 0.35 * thunderStrength * rainStrength) * SHORE_WAVE_HEIGHT;
}
struct Shore {
float d;
vec2 n;
float size;
float beach;
float depth;
vec3 swell;
vec2 w;
};
Shore shoreAt(vec2 xz) {
Shore s;
s.d = shoreDistance(xz) - 0.5;
vec2 g = 0.5 * vec2(shoreDistance(xz + vec2(1.0, 0.0)) - shoreDistance(xz - vec2(1.0, 0.0)), shoreDistance(xz + vec2(0.0, 1.0)) - shoreDistance(xz - vec2(0.0, 1.0)));
s.n = -g / max(length(g), 0.5);
vec4 c = shorePage(xz + s.n * min(s.d, 0.0), 0);
s.size = surfSize(c.g);
s.beach = smoothstep(0.35, 0.80, c.a);
vec4 q = shorePage(xz - s.n * max(2.2 - s.d, 0.0), 1);
s.swell = q.rgb;
s.depth = q.a;
s.w = shoreWorld(xz);
return s;
}
float surfSpeed(float d) { return min(sqrt(SURF_CS * SURF_CS + 2.0 * SURF_K * max(d, 0.0)), SURF_C0); }
float swellDelay(float d, float a) {
if (d >= SURF_DEEP) return 0.0;
d = max(d, 0.0);
float s = sqrt(max(1.0 - a * a, 1e-3)), c = surfSpeed(d), q = s * c / SURF_C0;
float out_ = 0.5 * SURF_C0 * (sqrt(max(1.0 - s * s, 0.0)) + asin(min(s, 0.99999)) / s);
float here = 0.5 * (c * sqrt(1.0 - q * q) + asin(q) * SURF_C0 / s);
return (out_ - here) / SURF_K - a * (SURF_DEEP - d) / SURF_C0;
}
vec2 swellCourse(float d, vec2 n, float a, vec2 dir) {
if (d >= SURF_DEEP) return dir;
vec2 v = dir - n * a + n * sqrt(max(sqr(SURF_C0 / surfSpeed(d)) - 1.0 + a * a, 0.0));
return v / max(length(v), 1e-4);
}
vec2 swellCrest(int k, float i, vec2 w) {
vec2 o = vec2(hash11(i * 0.317 + float(k) * 7.1 + 5.0), hash11(i * 0.731 + float(k) * 3.3 + 9.0)) * 251.0;
float set = 0.80 + 0.20 * sin(i * 0.86 + float(k) * 2.0);
float part = noise2(w * 0.026 + o) * 0.82 + noise2(w * 0.071 + o.yx) * 0.18;
return vec2(set * mix(0.34, 1.22, smoothstep(0.22, 0.64, part)),
(noise2(w * 0.034 + o.yx + 31.0) - 0.5) * 0.19 + (noise2(w * 0.12 + o) - 0.5) * 0.03);
}
vec3 surfRun(float R) {
float v = clamp(sqrt(2.3 * R), 1.3, 3.3), up = 2.0 * R / v;
return vec3(v, up, 1.05 * up + 0.4);
}
float surfCrest(float tau, float R, vec3 run) {
if (tau <= 0.0) return (SURF_CS - 0.5 * SURF_K * tau) * -tau;
if (tau < run.y) return -run.x * tau * (1.0 - tau / (2.0 * run.y));
return -R * (1.0 - pow(min((tau - run.y) / run.z, 1.0), 1.7));
}
float surfReach(Shore s, float strength, float i) {
vec2 q = s.w + fract(i * 0.137) * 97.0;
float tongue = (noise2(q * 0.55 + 3.0) - 0.5) * 0.80 + (noise2(q * 1.7 + 8.0) - 0.5) * 0.30;
return mix(0.40, 4.4, s.size) * smoothstep(0.35, 0.85, length(s.n)) * strength * (1.0 + tongue) * min(SHORE_WAVE_HEIGHT, 1.5) * s.beach;
}
struct Breaker {
float A0, A;
float lip;
float b;
float Lb, Lf;
float face;
};
Breaker surfBreaker(float h, float dc, float z, float beach, float tau, vec3 run) {
Breaker w;
w.A0 = h * (1.0 + 0.24 * (1.0 - smoothstep(7.0, 18.0, dc))) * (1.0 - smoothstep(16.0, 46.0, dc));
float q = w.A0 / max(z, 0.05);
w.face = smoothstep(0.24, 0.48, q);
w.lip = saturate((q - 0.44) / 0.28);
w.b = smoothstep(0.68, 0.98, q);
w.A = mix(w.A0, min(w.A0, max(0.95 * z + 0.30, 0.10 + 0.30 * h)), w.b);
w.Lb = mix(3.4, 1.9, (1.0 - smoothstep(4.0, 14.0, dc))) + 0.9 * w.b;
w.Lf = mix(w.Lb, mix(0.12 + 0.68 * h, 0.20 + 0.30 * h, w.b), w.face);
if (tau > 0.0) {
float x = min(tau / max(run.y, 0.3), 1.0);
w.A *= mix(exp(-tau * 2.2), (1.0 - 0.80 * x * (2.0 - x)) * exp(-tau / 3.0), beach);
w.Lf = mix(w.Lf, 0.16, x);
}
return w;
}
vec2 bend(vec2 a, vec2 b, vec2 c, float t) { return mix(mix(a, b, t), mix(b, c, t), t); }
vec2 surfCurl(float v, float lip) {
vec2 tip = vec2(0.10 + 1.05 * lip, 0.985 - 0.93 * pow(lip, 1.9)), top = vec2(0.62 * tip.x, 1.015);
vec2 hollow = vec2(0.02 + 0.06 * lip, 0.52 - 0.06 * lip), foot = vec2(1.05 + 0.30 * lip, -0.10);
if (v < 0.50) return bend(vec2(0.0, 1.0), top, tip, v / 0.50);
if (v < 0.95) {
float t = (v - 0.50) / 0.45;
vec2 a = tip + (top - tip) * vec2(0.75, 0.70) - vec2(0.01, 0.045), b = vec2(hollow.x - 0.02, 0.93 - 0.02 * lip);
return mix(bend(tip, a, b, t), bend(a, b, hollow, t), t);
}
if (v < 1.75) return bend(hollow, vec2(hollow.x + 0.015, foot.y - 0.01), foot, (v - 0.95) / 0.80);
float k = exp(-sqr((v - 1.75) / 0.9));
return vec2(v + (foot.x - 1.75) * k, foot.y * k);
}
vec2 surfShape(Breaker w, float u) {
if (u < 0.0) return vec2(0.0, w.A * mix(exp(-sqr(u / w.Lb)), exp(-sqr(u / (2.6 * w.Lb))) / (1.0 + sqr(u / (0.62 * w.Lb))), w.b));
float tr = w.A0 * w.face * (1.0 - w.b) * exp(-sqr((u - 1.9 * w.Lf - 0.25) / (0.95 + 0.2 * w.A0)));
vec2 r = vec2(-0.20 * tr, w.A * exp(-sqr(u / w.Lf)) - 0.12 * tr);
float curl = smoothstep(0.0, 0.28, w.lip) * (1.0 - w.b);
if (curl > 0.0) {
float A = max(w.A0, 0.05);
r = mix(r, surfCurl(u / A, w.lip) * A - vec2(u, 0.0), curl);
}
return r;
}
vec2 surfWhite(Breaker w, float h, float dc, float u, float tau) {
float born = smoothstep(0.0, 0.08, w.b);
if (born <= 0.0) return vec2(0.0);
float toe = mix(2.1 * w.A0, 1.5 * w.Lf, w.b);
float tail = mix(mix(1.60, 0.40, smoothstep(0.0, 0.28, w.b)) * w.A0, -(0.15 + 0.75 * h) + 0.80 * min(dc, 0.0), smoothstep(0.24, 0.95, w.b));
float k = born * (1.0 - smoothstep(toe - 0.08, toe + 0.06, u)) * smoothstep(tail - 0.45, tail + 0.10, u) * smoothstep(0.10, 0.45, h);
float back = saturate((toe - u) / max(toe - tail, 0.2)), t = max(tau, 0.0);
return vec2(k * mix(0.96, 0.46, back * back) * exp(-t / 4.2), k * mix(1.0, 0.50, back) * exp(-t / 1.6));
}
struct WallHit {
float rise;
float jet;
float fall;
float back;
float out_;
float steep;
float top;
};
WallHit wallHit(float h, float z, float tau) {
WallHit r;
r.steep = smoothstep(0.30, 0.85, h / max(z, 0.4));
float lift = smoothstep(-0.50, 0.0, tau) * exp(-max(tau, 0.0) / mix(0.75, 0.50, r.steep));
r.rise = h * mix(0.85, 1.25, r.steep) * lift;
float Hj = h * (1.55 + 2.4 * r.steep * r.steep), g = 9.8, v0 = sqrt(2.0 * g * Hj), T = 2.0 * v0 / g;
r.top = Hj;
r.jet = tau > 0.0 && tau < T ? max(v0 * tau - 0.5 * g * tau * tau, 0.0) : 0.0;
r.fall = saturate((tau - 0.5 * T) / (0.5 * T + 1.4));
float age = max(tau - 0.35, 0.0);
r.out_ = age * 3.4;
r.back = h * mix(0.78, 0.55, r.steep) * smoothstep(0.0, 0.6, age) * exp(-age / 5.0);
return r;
}
float swellHere(Shore s, int k, vec3 share, float a) { return s.swell[k] * share[k] * smoothstep(-0.45, 0.70, a); }
float swellAtShore(Shore s, int k, float a, float t) {
return (t - swellDelay(0.0, a)) / SWELL_P[k] - dot(s.w + s.n * s.d, SWELL_K[k]) / 4096.0;
}
float surfDepth(float dc, float floor_, float beach) {
float even = 0.12 + 0.30 * max(dc, 0.0);
return mix(max(floor_, 0.5), clamp(floor_, 0.62 * even, even), beach);
}
float surfLeave(vec3 p, float sky) {
float k = shoreFade(p.xz) * smoothstep(0.35, 0.85, sky) * (1.0 - smoothstep(0.04, 0.60, shorePage(p.xz, 2).b));
if (isRiding) k *= smoothstep(5.0, 15.0, length(p.xz + relativeEyePosition.xz));
return k;
}
vec3 surfClear(vec3 p, vec3 shift) {
float eye = -p.y;
if (isEyeInWater == 1 || eye < 0.1) return shift;
float r = length(p.xz + shift.xz);
return shift * mix(min(1.0, max(eye - 0.28, 0.0) / max(shift.y, 1e-3)), 1.0, smoothstep(0.9, 3.2, r));
}
const float SAND = 0.111;
vec3 surfMove(vec3 p, float sky, float t, out vec3 normal, out vec4 foam, out vec3 flow, out float wave) {
normal = vec3(0.0, 1.0, 0.0);
foam = vec4(0.0);
flow = vec3(1.0, 0.0, 9.0);
wave = 0.0;
Shore s = shoreAt(p.xz);
if (s.size <= 0.0 || s.d > 36.0) return vec3(0.0);
float leave = surfLeave(p, sky) * (1.0 - smoothstep(27.0, 36.0, s.d));
if (leave <= 0.002) return vec3(0.0);
vec3 share = swellShare();
float H = surfTall(s.size) * leave, c = surfSpeed(s.d), far_ = smoothstep(3.0, 7.0, s.d);
vec2 land = s.n / max(length(s.n), 1e-3);
flow.xy = land;
float X = 0.0;
if (s.d < 1.9 && s.beach > 0.0) {
for (int k = 0; k < 3; k++) {
float a = dot(s.n, SWELL_DIR[k]), amp = swellHere(s, k, share, a);
if (amp < 0.03) continue;
float at = swellAtShore(s, k, a, t), i1 = floor(at) + 1.0;
for (int j = 0; j < 3; j++) {
float i = i1 - float(j);
vec2 m = swellCrest(k, i, s.w);
float tau = (at - i - m.y) * SWELL_P[k], h = H * amp * m.x, R = surfReach(s, amp * m.x * leave, i);
if (tau < -1.0) continue;
vec3 run = surfRun(R);
if (tau > run.y + run.z) continue;
float toe = 1.5 * mix(0.20 + 0.30 * h, 0.16, saturate(tau / max(run.y, 0.3))) * (1.0 - saturate((tau - run.y) / run.z));
X = max(X, toe * s.beach - surfCrest(tau, R, run));
}
}
}
vec2 slide = land * ((X + 0.95 * smoothstep(0.0, 0.2, X)) * (1.0 - smoothstep(0.45, 1.9, s.d)));
float d = s.d;
if (X > 0.01 && s.d < 1.9) d = shoreDistance(p.xz + slide) - 0.5;
vec2 ahead = vec2(0.0), dU = vec2(0.0);
vec3 dA = vec3(0.0);
float up = 0.0, most = 0.0, surge = 0.0, jet = 0.0;
for (int k = 0; k < 3; k++) {
vec2 dir = SWELL_DIR[k];
float a = dot(s.n, dir), amp = swellHere(s, k, share, a), P = SWELL_P[k];
if (amp < 0.03) continue;
vec2 course = swellCourse(s.d, s.n, a, dir);
float straight = dot(course, s.n), at = swellAtShore(s, k, a, t);
float ph = (t - swellDelay(s.d, a)) / P - dot(s.w, SWELL_K[k]) / 4096.0, i0 = floor(ph);
for (int j = s.d < 6.0 ? -1 : 0; j < 2; j++) {
float i = i0 + float(j);
vec2 m = swellCrest(k, i, s.w);
float h = H * amp * m.x, age = (ph - i - m.y) * P, tau = (at - i - m.y) * P;
float R = s.d < 6.0 ? surfReach(s, amp * m.x * leave, i) : 1.0;
vec3 run = surfRun(R);
float dc = s.d - age * c * straight, u = -age * c;
if (far_ < 1.0) {
float n = surfCrest(tau, R, run);
dc = mix(n, dc, far_);
u = mix(n - d, u, far_);
}
if (tau > run.y + run.z && s.d < 3.0) continue;
float z = s.depth;
if (u > 1.0 && u < 10.0) z = shorePage(p.xz - course * u - s.n * max(2.2 - dc, 0.0), 1).a;
Breaker w = surfBreaker(h, dc, surfDepth(dc, z, s.beach), s.beach, tau, run);
if (abs(u) < 10.0) {
const float e = 0.05;
vec2 r = surfShape(w, u), q = (surfShape(w, u + e) - r) / e;
ahead += course * r.x;
up += r.y;
dU += course * q.y;
dA += vec3(course.x * course.x, course.x * course.y, course.y * course.y) * q.x;
vec2 f = surfWhite(w, h, dc, u, tau);
float solid = exp(-max(tau - 1.8, 0.0) / 1.7);
if (f.x * solid > most) { most = f.x * solid; foam.xyz = vec3(f, solid); wave = i + float(k) * 300.0; }
}
if (age > 0.0 && d > -0.3) {
float b = surfBreaker(h, max(d, 0.0), surfDepth(d, s.depth, s.beach), 1.0, 0.0, run).b;
float solid = exp(-age / 1.9), left = b * 0.62 * exp(-age / 1.7) * smoothstep(0.10, 0.45, h) * smoothstep(0.0, 0.3, age);
if (left * solid > most) { most = left * solid; foam.xyz = vec3(left, 0.12 * exp(-age), solid); wave = i + float(k) * 300.0; }
}
if (wave == i + float(k) * 300.0) foam.w = 0.42 * max(dc, d - 0.6) + (tau > run.y ? 0.5 * (R + dc) * s.beach : 0.0);
if (s.beach < 0.98 && h > 0.02 && tau > -0.6 && tau < 12.0) {
float wall = 1.0 - s.beach;
WallHit hit = wallHit(h, max(s.depth, 0.5), tau);
surge = max(surge, wall * hit.rise);
jet = max(jet, wall * hit.jet);
float L = 1.7 + 0.28 * hit.out_, x = (s.d - hit.out_) / L, g = exp(-x * x);
up += wall * hit.back * g;
dU += land * (wall * hit.back * g * 2.0 * x / L);
float churn = wall * smoothstep(0.08, 0.45, h) * (0.35 + 0.65 * hit.steep);
float foot = churn * smoothstep(0.0, 0.35, hit.fall) * exp(-max(tau - 1.6, 0.0) / 2.4) * exp(-max(s.d - 0.5 - 1.4 * max(tau - 0.3, 0.0), 0.0) / 0.9);
float ride = churn * 0.75 * smoothstep(0.2, 1.0, hit.out_) * exp(-hit.out_ / 9.0) * exp(-x * x * 1.6);
float f = max(foot, ride);
if (f > most) { most = f; foam.xyz = vec3(f, mix(0.35, 0.95, foot / max(f, 1e-4)) * f, 1.0); wave = i + float(k) * 300.0 + 150.0; foam.w = 0.6 * max(tau, 0.0); }
}
}
}
up += surge * exp(-max(s.d, 0.0) / 1.3) + jet * exp(-max(s.d, 0.0) / 0.42) * smoothstep(-0.6, 0.1, s.d);
vec3 px = vec3(1.0 + dA.x, dU.x, dA.y), pz = vec3(dA.y, dU.y, 1.0 + dA.z);
vec3 nn = cross(pz, px);
normal = nn / max(length(nn), 1e-5);
if (foam.y > 0.02) up += foam.y * foam.x * (textureLod(foamTex, (s.w - land * t * 0.9) * 0.17, 0.0).g - 0.45) * 0.30 * max(up, 0.0);
ahead += slide;
float into = dot(ahead, land), room = max(s.d, 0.0) + mix(-0.04, 9.0, s.beach);
ahead -= land * max(into - room, 0.0);
ahead += land * max(-0.02 - dot(ahead, land), 0.0) * (1.0 - smoothstep(0.35, 1.1, s.d));
float bed = (1.0 - smoothstep(0.55, 1.15, d)) * s.beach * smoothstep(0.0, 0.10, X);
if (bed > 0.0) {
float film = (0.006 + 0.0005 * length(p.xz) + 0.010 * smoothstep(0.0, 0.5, X + d)) + max(up, 0.0) * smoothstep(-0.02, 0.22, X + d);
up = mix(up, SAND + film, bed);
flow.z = mix(9.0, X + d, step(d, 0.6));
}
up = max(up, -max(s.depth - 0.12, 0.0));
return vec3(ahead.x, up, ahead.y);
}
#endif
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_tangent;
in vec4 at_midBlock;
out vec2 vUv;
out vec2 vLight;
out vec4 vColor;
out vec3 vNormal;
out vec3 vPlayerPos;
#ifdef WATER_TESS
out float vTop;
#else
out vec3 vShift;
out vec3 vSurfN;
out vec4 vFoam;
out vec3 vFlow;
flat out float vWave;
#endif
flat out int vMaterial;
void main() {
initGlobals();
vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
vLight = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
vLight = saturate((vLight - 1.0 / 32.0) * (32.0 / 30.0));
vColor = gl_Color;
vMaterial = MAT_DEFAULT;
vMaterial = materialFromBlockId(mc_Entity.x);
if (abs(gl_Normal.y) < 0.5 && waterStands(mc_Entity.x)) vMaterial = MAT_WATER_PANE;
vec3 viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
vPlayerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
{
float y = 0.5 - at_midBlock.y / 64.0;
bool top = vMaterial == MAT_WATER && abs(gl_Normal.y) > 0.5 && y > 0.6 && y < 0.95;
#ifdef WATER_TESS
vTop = top ? 1.0 : 0.0;
#else
vShift = vec3(0.0);
vSurfN = vec3(0.0, 1.0, 0.0);
vFoam = vec4(0.0);
vFlow = vec3(1.0, 0.0, 9.0);
vWave = 0.0;
#ifdef SHORE_ON
if (top && maxOf(abs(vPlayerPos.xz)) < float(SHORE_N / 2) - 6.0) {
vShift.y = surfClear(vPlayerPos, surfMove(vPlayerPos, vLight.y, gTime, vSurfN, vFoam, vFlow, vWave)).y;
vPlayerPos += vShift;
viewPos = (gbufferModelView * vec4(vPlayerPos, 1.0)).xyz;
}
#endif
#endif
}
gl_Position = gl_ProjectionMatrix * vec4(viewPos, 1.0);
gl_Position.xy += taaJitterNdc() * gl_Position.w;
vNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
}

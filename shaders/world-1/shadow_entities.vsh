#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define SHADOW_BODIES
#define PROGRAM_SHADOW_ENTITIES
#define WORLD_NETHER
#define STAGE_VERTEX
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;
uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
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
float hash11(float p) {
p = fract(p * 0.1031);
p *= p + 33.33;
p *= p + p;
return fract(p);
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
#define MAT_LEAVES 3
#define MAT_PLANT 4
#define MAT_PLANT_LOWER 5
#define MAT_PLANT_UPPER 6
#define MAT_VINE 7
#define MAT_WATER_PLANT 8
#define MAT_LILY 9
#define MAT_STEM 10
#define MAT_ENTITY 50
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
#if defined SHAPES && defined SHAPE_WRITER
layout(r16ui) uniform writeonly uimage3D shapeImg;
#endif
#ifdef GRASS_LIVING
#ifdef GRASS_WRITER
layout(r32ui) uniform uimage2D bodyImg;
#endif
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
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
out vec2 vUv;
out vec3 vColor;
out vec3 vPlayerPos;
flat out int vMaterial;
void main() {
initGlobals();
vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
vColor = gl_Color.rgb;
vMaterial = MAT_ENTITY;
vec3 sv = (gl_ModelViewMatrix * gl_Vertex).xyz, playerPos0 = (shadowModelViewInverse * vec4(sv, 1.0)).xyz;
#if defined WAVING_PLANTS || defined WAVING_LEAVES || defined ROUND_CROWNS
if (matIsFoliage(vMaterial)) {
vec2 lm = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
lm = saturate((lm - 1.0 / 32.0) * (32.0 / 30.0));
vec3 playerPos = (shadowModelViewInverse * vec4(sv, 1.0)).xyz, still = playerPos;
bool top = gl_MultiTexCoord0.t < mc_midTexCoord.t;
playerPos += wavingOffset(still + cameraPosition, vMaterial, top, lm.y);
sv = (shadowModelView * vec4(playerPos, 1.0)).xyz;
}
#endif
vPlayerPos = (shadowModelViewInverse * vec4(sv, 1.0)).xyz;
vec4 clip = gl_ProjectionMatrix * vec4(sv, 1.0);
clip.xyz = shadowDistort(clip.xyz);
gl_Position = clip;
}

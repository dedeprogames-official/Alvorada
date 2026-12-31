#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_GBUFFERS_WATER
#define WORLD_NETHER
#define GB_WATER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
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
uniform float near;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform float nightVision;
uniform int frameCounter;
uniform int worldTime;
uniform int worldDay;
uniform int moonPhase;
uniform int isEyeInWater;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform int heldItemId;
uniform int heldItemId2;
uniform ivec2 eyeBrightnessSmooth;
float eyeIndoors() { return 1.0 - smoothstep(0.42, 0.97, float(eyeBrightnessSmooth.y) / 240.0); }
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
#ifdef NO_SKY_WORLD
const float inCave = 0.0;
#else
uniform float inCave;
#endif
#define rainSeen (rainStrength * (1.0 - inCave))
const float PI = 3.14159265358979;
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }
float pow4(float x) { x *= x; return x * x; }
float pow5(float x) { float x2 = x * x; return x2 * x2 * x; }
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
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
vec2 octSign(vec2 v) { return vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0); }
vec2 encodeNormal(vec3 n) {
vec2 p = n.xy / (abs(n.x) + abs(n.y) + abs(n.z));
p = n.z <= 0.0 ? (1.0 - abs(p.yx)) * octSign(p) : p;
return p * 0.5 + 0.5;
}
float pack2x8(vec2 v) {
vec2 q = floor(saturate(v) * 255.0 + 0.5);
return (q.x * 256.0 + q.y) / 65535.0;
}
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
float encodeWaterDist(float d) { return max(saturate(log2(max(d, 0.05) / 0.05) / 20.0), 4.0 / 65535.0); }
vec2 taaJitterPixels() {
#ifdef TAA
return jitterPixels(frameCounter);
#else
return vec2(0.0);
#endif
}
vec2 viewSize() { return vec2(viewWidth, viewHeight); }
vec2 taaJitterNdc() { return taaJitterPixels() * 2.0 / vec2(viewWidth, viewHeight); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
const float SKY_DEPTH = 1.9;
#if defined VOXY
uniform sampler2D vxDepthTexOpaque;
uniform mat4 vxProj;
#define farDepth1(p) texelFetch(vxDepthTexOpaque, p, 0).r
#define farProject vxProj
#else
uniform sampler2D dhDepthTex0;
uniform sampler2D dhDepthTex1;
uniform mat4 dhProjection;
float farDepth1(ivec2 p) { float b = texelFetch(dhDepthTex1, p, 0).r; return b > 0.0 ? b : texelFetch(dhDepthTex0, p, 0).r; }
#define farProject dhProjection
#endif
float mergeDepth(float near_, float beyond) {
if (near_ < 1.0) return near_;
if (beyond <= 0.0 || beyond >= 1.0) return 2.0;
float ndc = farProject[2][2] > -0.5 ? beyond : beyond * 2.0 - 1.0;
float z = farProject[3][2] / (ndc + farProject[2][2]);
return z > 0.0 ? 1.0 + min(z / FAR_CODE, 0.85) : 2.0;
}
ivec2 depthPixel(vec2 uv) { return clamp(ivec2(uv * viewSize()), ivec2(0), ivec2(viewSize()) - 1); }
#define sceneDepth1(p) mergeDepth(texelFetch(depthtex1, p, 0).r, farDepth1(p))
#define sceneDepth1uv(u) sceneDepth1(depthPixel(u))
#else
const float SKY_DEPTH = 1.0;
#define sceneDepth1(p) texelFetch(depthtex1, p, 0).r
#define sceneDepth1uv(u) textureLod(depthtex1, u, 0.0).r
#endif
vec3 projectAndDivide(mat4 m, vec3 p) {
vec4 h = m * vec4(p, 1.0);
return h.xyz / h.w;
}
vec3 viewToScreen(vec3 viewPos) {
vec3 ndc = projectAndDivide(gbufferProjection, viewPos);
ndc.xy += taaJitterNdc();
return ndc * 0.5 + 0.5;
}
vec3 viewToPlayer(vec3 viewPos) { return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz; }
#define ROUNDS(n) ((n) + min(frameCounter, 0))
#if !defined VOXY_PATCH && !defined PROGRAM_SHADOWCOMP7 && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && defined COLORED_LIGHT
uniform sampler2D lavaTex;
float lavaSight(vec3 p, float soft) {
vec2 c = p.xz + cameraPositionFract.xz + 96.0;
float rim = minOf(min(c, 192.0 - c));
if (rim < 2.0) return 1.0;
vec2 r = textureLod(lavaTex, c / 192.0, 0.0).rg;
if (r.x < 1.0) return 1.0;
return 1.0 - smoothstep(r.x - soft, r.x + soft, p.y + cameraPosition.y) * smoothstep(2.0, 16.0, rim);
}
#else
float lavaSight(vec3 p, float soft) { return 1.0; }
#endif
#ifndef VOXY_PATCH
vec3 toShadowFrame(vec3 p) {
return p;
}
#endif
vec3 worldDirToView(vec3 d) { return mat3(gbufferModelView) * d; }
float linearDepth(float depth) {
#ifdef FAR_TERRAIN
if (depth >= 1.0) return (depth - 1.0) * FAR_CODE;
#endif
float z = depth * 2.0 - 1.0;
return gbufferProjection[3][2] / (z + gbufferProjection[2][2]);
}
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
const vec3 HELL_STRIKE = vec3(1.0, 0.36, 0.085);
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
float moonlitNight() { return (1.0 - smoothstep(-0.30, -0.14, gSunDir.y)) * (1.0 - rainStrength) * smoothstep(0.12, 0.65, gMoonPhaseLit); }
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
const float ATLAS_SIZE = 1024.0;
const vec4 REGION_ENV = vec4( 0.0, 0.0, 512.0, 512.0);
const vec4 REGION_CSHAD = vec4(512.0, 0.0, 512.0, 512.0);
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
vec4 atlasSample(vec4 region, vec2 p) {
vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
vec3 stateFetch(int i);
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0
#endif
vec2 envParam(vec3 dir) { return encodeNormal(dir.xzy); }
vec3 envSample(vec3 dir) { return atlasSample(REGION_ENV, envParam(dir)).rgb; }
struct SH1 { vec3 c0; vec3 c1; vec3 c2; vec3 c3; };
vec3 shIrradiance(SH1 sh, vec3 n) {
vec3 e = sh.c0 * 0.282095 + (sh.c1 * n.y + sh.c2 * n.z + sh.c3 * n.x) * (0.488603 * 2.0 / 3.0);
return max(e, vec3(0.0));
}
vec3 shRadiance(SH1 sh, vec3 d) {
return max(sh.c0 * 0.282095 + (sh.c1 * d.y + sh.c2 * d.z + sh.c3 * d.x) * 0.488603, vec3(0.0));
}
const int STATE_ENV_SH = 0;
const int STATE_LIGHT = 4;
const int STATE_ZENITH = 6;
const int STATE_SKY_SH = 12;
const int STATE_VOID = 11;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
float amidLamps() { return saturate(texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(STATE_EXPOSURE, 0), 0).a * 2.0 - 2.0); }
SH1 stateSkySH() {
#ifdef NO_SKY_WORLD
return SH1(stateFetch(STATE_ENV_SH), stateFetch(STATE_ENV_SH + 1), stateFetch(STATE_ENV_SH + 2), stateFetch(STATE_ENV_SH + 3));
#else
return SH1(stateFetch(STATE_SKY_SH), stateFetch(STATE_SKY_SH + 1), stateFetch(STATE_SKY_SH + 2), stateFetch(STATE_SKY_SH + 3));
#endif
}
SH1 stateEnvSH() {
return SH1(stateFetch(STATE_ENV_SH), stateFetch(STATE_ENV_SH + 1), stateFetch(STATE_ENV_SH + 2), stateFetch(STATE_ENV_SH + 3));
}
#ifndef VOXY_PATCH
uniform sampler2D noisetex;
uniform sampler2D bluenoisetex;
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
vec4 blueNoise(vec2 fragCoord) {
vec4 n = texelFetch(bluenoisetex, ivec2(fragCoord) & 127, 0);
#ifdef TAA
n = fract(n + float(frameCounter % 64) * vec4(0.61803399, 0.75487767, 0.56984029, 0.41421356));
#endif
return n;
}
const float CLOUD_SEA = 63.0;
struct Weather {
float cumulus;
float tall;
float cirrus;
float upper;
float wet;
float storm;
};
float cloudGlow(Weather w) { return saturate(0.60 * saturate((w.cumulus - 0.40) / 0.16) + 0.55 * saturate((w.upper - 0.36) / 0.13)) * (1.0 - w.wet); }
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
const float CSHAD_RANGE = 4096.0;
const float CSHAD_TEXEL = 2.0 * CSHAD_RANGE / 512.0;
vec2 cloudShadowCenter() {
return floor(cameraPosition.xz / CSHAD_TEXEL) * CSHAD_TEXEL;
}
vec3 cloudShadowDir(vec3 L) {
L.y = max(L.y, 0.07);
return normalize(L);
}
#ifndef CLOUD_LEAK
#define CLOUD_LEAK 0.10
#endif
float cloudShadowFloor(vec3 L) {
float floorNow = mix(CLOUD_LEAK + 0.06, CLOUD_LEAK, smoothstep(0.06, 0.36, L.y));
float f = mix(mix(0.40, floorNow, gDayFactor), 0.05, rainStrength);
return saturate(1.0 - (1.0 - f) * CLOUD_SHADOW_STRENGTH);
}
float cloudBeam(float s) {
float f = cloudShadowFloor(cloudShadowDir(gLightDir));
return saturate((s - f) / (1.0 - f));
}
float cloudShadow(vec3 p, vec3 L) {
#if defined CLOUDS && defined CLOUD_SHADOWS
L = cloudShadowDir(L);
float y = p.y + cameraPosition.y;
float above = saturate((y - CLOUD_ALTITUDE) / CLOUD_THICKNESS);
if (above >= 1.0) return 1.0;
y = min(y, CLOUD_ALTITUDE);
vec2 q = p.xz + cameraPosition.xz - L.xz * ((y - CLOUD_SEA) / L.y);
vec2 uv = (q - cloudShadowCenter()) / (2.0 * CSHAD_RANGE) + 0.5;
float edge = minOf(min(uv, 1.0 - uv));
if (edge <= 0.0) return 1.0;
float s = atlasSample(REGION_CSHAD, uv).r;
return mix(mix(1.0, s, smoothstep(0.0, 0.06, edge)), 1.0, above * above);
#else
return 1.0;
#endif
}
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
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2DShadow shadowtex0HW;
uniform sampler2DShadow shadowtex1HW;
uniform sampler2D shadowcolor0;
uniform sampler2D shadowcolor1;
struct ShadowInfo {
vec3 light;
float blockerDepth;
float waterDepth;
float fade;
float beyond;
float leafy;
};
vec2 vogelDisk(int i, int n, float rot) {
float r = sqrt((float(i) + 0.5) / float(n));
float a = float(i) * 2.39996323 + rot;
return vec2(cos(a), sin(a)) * r;
}
float shadowTexelSize(float distortFactor) {
return 2.0 * shadowDistance / float(shadowMapResolution) * distortFactor * distortFactor / (1.0 - SHADOW_DISTORT);
}
ShadowInfo sampleShadow(vec3 p, vec3 n, vec3 L, vec2 noise, int blockerSamples, int filterSamples) {
ShadowInfo info;
info.light = vec3(1.0);
info.blockerDepth = -1.0;
info.waterDepth = 0.0;
info.fade = 0.0;
info.beyond = 1.0;
info.leafy = 1.0;
vec3 sv0 = (shadowModelView * vec4(toShadowFrame(p), 1.0)).xyz;
vec3 clip0 = (shadowProjection * vec4(sv0, 1.0)).xyz;
float f0 = shadowDistortFactor(clip0.xy);
float texel = shadowTexelSize(f0);
float NoL = dot(n, L);
float slope = sqrt(saturate(1.0 - NoL * NoL));
float off = texel * (0.75 + 1.75 * slope), offN = min(off, 0.25);
float sink = (off - offN) * max(abs(NoL), 0.25);
vec3 pb = p + n * offN + L * texel * 0.25;
vec3 sv = (shadowModelView * vec4(toShadowFrame(pb), 1.0)).xyz;
vec3 clip = (shadowProjection * vec4(sv, 1.0)).xyz;
float edge = max(maxOf(abs(clip.xy)), abs(clip.z) * SHADOW_Z_SCALE);
info.fade = 1.0 - smoothstep(0.86, 0.98, edge);
if (info.fade <= 0.0) return info;
float f = shadowDistortFactor(clip.xy);
vec3 sp = shadowDistort(clip) * 0.5 + 0.5;
float zPerMetre = 0.5 * SHADOW_Z_SCALE * abs(shadowProjection[2][2]);
float uvPerMetre = 0.5 * abs(shadowProjection[0][0]) / f;
float tanTheta = min(slope / max(abs(NoL), 0.05), 4.0);
float rot = noise.x * TAU;
float searchWorld = clamp(0.30 * SHADOW_SOFTNESS * mix(1.0, 3.0, rainStrength) + texel * 1.5, texel * 2.0, mix(1.2, 2.1, rainStrength));
float blk = 0.0;
float blkN = 0.0;
vec2 leaf = vec2(0.0);
for (int i = 0; i < blockerSamples; i++) {
vec2 o = vogelDisk(i, blockerSamples, rot) * searchWorld;
float z = textureLod(shadowtex1, sp.xy + o * uvPerMetre, 0.0).r;
float bias = (length(o) * tanTheta * 0.6 + texel * 0.5 + sink) * zPerMetre;
if (z < sp.z - bias) { blk += z; blkN += 1.0; if ((i & 1) == 0 || leaf.y < 0.5) { leaf += vec2(textureLod(shadowcolor1, sp.xy + o * uvPerMetre, 0.0).g, 1.0); } }
}
float penumbra = 0.0;
if (blkN > 0.0) {
blk /= blkN;
info.leafy = leaf.y > 0.0 ? leaf.x / leaf.y : 0.0;
info.blockerDepth = max(sp.z - blk, 0.0) / zPerMetre;
penumbra = info.blockerDepth * mix(0.0066, 0.0200, rainStrength) * SHADOW_SOFTNESS;
}
float filterWorld = clamp(penumbra, texel * 0.9, 2.1 + texel);
vec3 acc = vec3(0.0);
for (int i = 0; i < filterSamples; i++) {
vec2 o = vogelDisk(i, filterSamples, rot + 1.3) * filterWorld;
vec2 uv = sp.xy + o * uvPerMetre;
float bias = (length(o) * tanTheta * 0.5 + texel * 0.35 + sink) * zPerMetre;
float v1 = texture(shadowtex1HW, vec3(uv, sp.z - bias));
#ifdef COLORED_SHADOWS
float v0 = texture(shadowtex0HW, vec3(uv, sp.z - bias));
if (v0 < v1 - 0.01) {
vec3 tint = textureLod(shadowcolor0, uv, 0.0).rgb;
acc += v1 * mix(tint, vec3(1.0), v0);
} else {
acc += vec3(v1);
}
#else
acc += vec3(v1);
#endif
}
info.light = acc / float(filterSamples);
float z0 = textureLod(shadowtex0, sp.xy, 0.0).r;
float z1 = textureLod(shadowtex1, sp.xy, 0.0).r;
if (z0 < z1 - 1e-5 && z0 < sp.z) {
float flag = textureLod(shadowcolor1, sp.xy, 0.0).r;
if (flag > 0.5) info.waterDepth = max(sp.z - z0, 0.0) / zPerMetre;
}
return info;
}
vec4 sampleShadowSimple(vec3 p) {
vec3 clip = (shadowProjection * vec4((shadowModelView * vec4(toShadowFrame(p), 1.0)).xyz, 1.0)).xyz;
if (maxOf(abs(clip.xy)) > 0.98 || abs(clip.z) * SHADOW_Z_SCALE > 0.98) return vec4(1.0, 1.0, 1.0, 0.0);
vec3 sp = shadowDistort(clip) * 0.5 + 0.5;
float v1 = texture(shadowtex1HW, sp);
vec4 r = vec4(v1, v1, v1, 0.0);
#ifdef COLORED_SHADOWS
float v0 = texture(shadowtex0HW, sp);
if (v0 < v1 - 0.01) {
float flag = textureLod(shadowcolor1, sp.xy, 0.0).r;
if (flag > 0.5) r.a = 1.0;
else r.rgb = v1 * mix(textureLod(shadowcolor0, sp.xy, 0.0).rgb, vec3(1.0), v0);
}
#endif
return r;
}
const float WATER_TEX_TILE = 16.000000;
const float WATER_TEX_PERIOD = 6.000000;
const float WATER_SLOPE_RANGE = 0.880000;
const float WATER_HEIGHT_RANGE= 0.372714;
const float WATER_CAUSTIC_MAX = 6.000000;
#ifndef VOXY_PATCH
uniform sampler3D waterTex;
uniform float stillNight;
uniform float nearSea;
#define waterTap(p) textureLod(waterTex, p, 0.0)
#else
vec4 waterTap(vec3 uvw) {
vec3 x = uvw * vec3(128.0, 128.0, 64.0) - 0.5;
ivec3 i = ivec3(floor(x));
vec3 f = x - vec3(i);
const ivec3 M = ivec3(127, 127, 63);
vec4 s = vec4(0.0);
for (int k = 0; k < 8; k++) {
ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2);
vec3 w = mix(1.0 - f, f, vec3(o));
s += texelFetch(waterTex, (i + o) & M, 0) * (w.x * w.y * w.z);
}
return s;
}
#endif
float gBroad = 0.0;
#define SEA_HERE max(nearSea, gBroad)
const vec3 SEA_ABSORB = vec3(0.400, 0.108, 0.078) / WATER_CLARITY;
const vec3 SEA_SCATTER = vec3(0.0070, 0.0190, 0.0290) / WATER_CLARITY;
const vec3 LAKE_ABSORB = vec3(0.430, 0.172, 0.190) / WATER_CLARITY;
const vec3 LAKE_SCATTER = vec3(0.0037, 0.0098, 0.0102) / WATER_CLARITY;
const vec3 MURK_ABSORB = vec3(0.460, 0.215, 0.250) / WATER_CLARITY;
const vec3 MURK_SCATTER = vec3(0.0060, 0.0125, 0.0105) / WATER_CLARITY;
#define WATER_EXT (mix(mix(LAKE_ABSORB + LAKE_SCATTER, MURK_ABSORB + MURK_SCATTER, inSwamp), SEA_ABSORB + SEA_SCATTER, SEA_HERE))
const float WATER_IOR = 1.333;
vec3 waterTransmittance(float d) { return exp(-WATER_EXT * max(d, 0.0)); }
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
const float WATER_WRAP = 320.0;
vec2 waterCoord(vec3 playerPos) {
vec2 base = mod(vec2(cameraPositionInt.xz), WATER_WRAP) + cameraPositionFract.xz;
return base + playerPos.xz;
}
struct WaterSurface {
vec2 slope;
float height;
float variance;
};
vec4 waterTexSmooth(vec2 uv, float z) {
const vec2 res = vec2(128.0);
vec2 pt = uv * res - 0.5;
vec2 f = fract(pt);
vec2 ip = floor(pt);
vec2 f2 = f * f;
vec2 f3 = f2 * f;
vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
vec2 w3 = f3 / 6.0;
vec2 w2 = 1.0 - w0 - w1 - w3;
vec2 g0 = w0 + w1;
vec2 g1 = w2 + w3;
vec2 c0 = (ip - 1.0 + w1 / g0 + 0.5) / res;
vec2 c1 = (ip + 1.0 + w3 / g1 + 0.5) / res;
return g0.y * (g0.x * waterTap(vec3(c0.x, c0.y, z)) + g1.x * waterTap(vec3(c1.x, c0.y, z)))
+ g1.y * (g0.x * waterTap(vec3(c0.x, c1.y, z)) + g1.x * waterTap(vec3(c1.x, c1.y, z)));
}
float gWaterOpen = 1.0;
WaterSurface waterSurface(vec2 xz, float t, float dist, float pixelAngle, float cosView) {
WaterSurface w;
w.slope = vec2(0.0);
w.height = 0.0;
w.variance = 0.0;
float foot = dist * pixelAngle / max(cosView, 0.06);
vec2 there = xz + vec2(cameraPositionInt.xz) - mod(vec2(cameraPositionInt.xz), WATER_WRAP);
float gust = noise2(there / 170.0 + t * 0.004) * 0.6 + noise2(there / 53.0 + 5.0 - t * 0.006) * 0.4;
float storm = rainStrength * gWaterOpen;
float gale = 1.0 + 0.45 * storm + 0.75 * thunderStrength * storm;
float ruffle = mix(smoothstep(0.42, 0.80, gust), 1.0, 0.7 * storm);
float calm = (1.0 - SEA_HERE) * (1.0 - storm);
float asleep = stillNight * (1.0 - storm);
const float scales[5] = float[5](10.0, 4.0, 1.0, 0.3125, 0.078125);
const float weights[5] = float[5](0.095, 0.240, 0.460, 0.400, 0.170);
for (int i = 0; i < 5; i++) {
float tile = WATER_TEX_TILE * scales[i];
float texel = tile / 128.0;
float keep = saturate(1.70 - foot / (texel * 8.0));
float patchy = i < 2 ? 1.0 : (i == 2 ? mix(0.42, 1.12, ruffle) : (i == 3 ? mix(0.10, 1.18, ruffle) : mix(0.04, 1.10, ruffle)));
float wgt = weights[i] * WATER_WAVE_SCALE * patchy * gale * mix(1.0, i < 2 ? LAKE_CALM_BIG : LAKE_CALM_SMALL, calm) * mix(1.0, i < 2 ? 0.55 : NIGHT_CALM, asleep);
float rms = 0.156 * wgt;
w.variance += rms * rms * (1.0 - keep * keep);
if (keep <= 0.0) continue;
vec2 uv = xz / tile + vec2(0.37, 0.61) * float(i);
float z = t / (WATER_TEX_PERIOD * sqrt(scales[i]));
#ifdef VOXY_PATCH
vec4 s = waterTap(vec3(uv, z));
#else
vec4 s = i < 3 ? waterTexSmooth(uv, z) : waterTap(vec3(uv, z));
#endif
w.slope += (s.rg * 2.0 - 1.0) * WATER_SLOPE_RANGE * wgt * keep;
w.height += (s.b * 2.0 - 1.0) * WATER_HEIGHT_RANGE * scales[i] * wgt * keep;
}
float micro = mix(0.003, 0.010, ruffle) * WATER_WAVE_SCALE * mix(1.0, LAKE_CALM_MICRO, calm) * mix(1.0, NIGHT_CALM, asleep);
w.variance += micro * micro;
return w;
}
vec2 waterRainRipples(vec2 xz, float t) {
vec2 sum = vec2(0.0);
for (int l = 0; l < 2; l++) {
vec2 q = xz * (l == 0 ? 1.45 : 2.60) + float(l) * 17.3;
vec2 cell = floor(q);
vec2 f = fract(q);
for (int b = -1; b <= 1; b++) {
for (int a = -1; a <= 1; a++) {
vec2 g = vec2(float(a), float(b));
vec3 h = hash33(vec3(cell + g, float(l) * 5.0 + 1.0));
float life = fract(t * (0.9 + 0.6 * h.z) + h.x * 9.0);
vec2 c = g + 0.15 + 0.7 * h.xy - f;
float d = length(c);
float x = (d - life * 0.85) * 26.0;
float ring = sin(x) * exp(-x * x * 0.22) * (1.0 - life) * (1.0 - life);
sum += c / max(d, 1e-4) * ring;
}
}
}
return sum * 0.11;
}
float fallingVeil(vec2 q, float t) {
float wander = (noise2(vec2(q.x * 0.7, q.y * 0.25 + t * 0.8)) - 0.5) * 0.16;
return noise2(vec2((q.x + wander) * 2.3, q.y * 0.34 + t * 1.9)) * 0.48
+ noise2(vec2((q.x + wander) * 5.9 + 7.0, q.y * 0.62 + t * 3.6)) * 0.32
+ noise2(vec2(q.x * 13.0 + 3.0, q.y * 1.10 + t * 6.4)) * 0.20;
}
vec3 fallingShape(vec2 q, float t, float e) {
vec3 h = vec3(0.0);
for (int k = 0; k < 3; k++) h[k] = fallingVeil(q + (k == 0 ? vec2(0.0) : (k == 1 ? vec2(e, 0.0) : vec2(0.0, e))), t);
return vec3(h.x, h.yz - h.x);
}
vec2 fallingCoord(vec3 playerPos, vec3 n) {
vec3 a = abs(n);
return vec2(a.x > a.z ? playerPos.z + cameraPositionFract.z + float(cameraPositionInt.z % 2560) : playerPos.x + cameraPositionFract.x + float(cameraPositionInt.x % 2560),
playerPos.y + cameraPositionFract.y + float(cameraPositionInt.y));
}
const float TOUCH_FALLS = 1.0, TOUCH_PANE = 0.976;
float packTouch(float stirred, float foam) { return foam > 0.02 ? 0.505 + 0.46 * saturate(foam) : 0.48 * saturate(stirred); }
vec3 waterNormal(WaterSurface w) {
return normalize(vec3(-w.slope.x, 1.0, -w.slope.y));
}
float waterCaustics(vec2 xz, float t, float depth) {
#ifdef WATER_CAUSTICS
float a = waterTap(vec3(xz / WATER_TEX_TILE, t / WATER_TEX_PERIOD)).a;
float b = waterTap(vec3(xz / (WATER_TEX_TILE * 0.5) + 0.31, t / (WATER_TEX_PERIOD * sqrt(0.5)))).a;
float c = (a * a * WATER_CAUSTIC_MAX) * 0.6 + (b * b * WATER_CAUSTIC_MAX) * 0.4;
float wide = smoothstep(0.7, 3.4, depth);
if (wide > 0.0) {
float d = waterTap(vec3(xz / (WATER_TEX_TILE * 2.5) + 0.17, t / (WATER_TEX_PERIOD * 1.581))).a, e = waterTap(vec3(xz / (WATER_TEX_TILE * 1.25) + 0.57, t / (WATER_TEX_PERIOD * 1.118))).a;
c = mix(c, (d * d * WATER_CAUSTIC_MAX) * 0.68 + (e * e * WATER_CAUSTIC_MAX) * 0.32, wide * 0.88);
}
c = pow(c, 1.5) * 0.90;
float focus = smoothstep(0.0, 1.3, depth) * exp(-depth * 0.085);
return mix(1.0, c, focus * 0.92 * min(WATER_WAVE_SCALE * 1.5, 1.0));
#else
return 1.0;
#endif
}
float fresnelSchlick(float cosTheta, float f0) {
return f0 + (1.0 - f0) * pow5(1.0 - saturate(cosTheta));
}
float fresnelDielectric(float cosI, float eta) {
float sin2T = (1.0 - cosI * cosI) / (eta * eta);
if (sin2T >= 1.0) return 1.0;
float cosT = sqrt(1.0 - sin2T);
float rs = (cosI - eta * cosT) / (cosI + eta * cosT);
float rp = (eta * cosI - cosT) / (eta * cosI + cosT);
return 0.5 * (rs * rs + rp * rp);
}
#define MAT_DEFAULT 0
#define MAT_WATER 1
#define MAT_LAVA 2
#define MAT_LEAVES 3
#define MAT_PLANT 4
#define MAT_PLANT_UPPER 6
#define MAT_VINE 7
#define MAT_WATER_PLANT 8
#define MAT_LILY 9
#define MAT_STEM 10
#define MAT_FIRE 20
#define MAT_TORCH 21
#define MAT_LANTERN 22
#define MAT_GLOW_FULL 23
#define MAT_SOUL 24
#define MAT_REDSTONE 25
#define MAT_MAGMA 26
#define MAT_GLOW_PARTIAL 27
#define MAT_PORTAL 28
#define MAT_END_PORTAL 29
#define MAT_GLASS 30
#define MAT_ICE 31
#define MAT_SLIME 32
#define MAT_PAVED 33
#define MAT_COPPER_FIRE 34
#define MAT_METAL 40
#define MAT_GEM 41
#define MAT_POLISHED 42
#define MAT_SNOW 43
#define MAT_SAND 44
#define MAT_WOOD 45
#define MAT_MASONRY 46
#define MAT_CLOTH 47
#define MAT_GLAZED 48
#define MAT_ORE 49
#define MAT_WATER_PANE 61
#define MAT_UNLIT 60
float matSubsurface(int m) {
if (m == MAT_LEAVES) return 0.85;
if (m == MAT_WATER_PLANT) return 0.22;
if (m >= MAT_PLANT && m <= MAT_LILY) return 1.0;
if (m == MAT_STEM) return 0.45;
if (m == MAT_SNOW) return 0.14;
if (m == MAT_ICE || m == MAT_SLIME) return 0.5;
return 0.0;
}
float matEmission(int m, vec3 albedo, float lightLevel) {
float lum = luminance(albedo);
float mx = maxOf(albedo);
float sat = mx > 1e-4 ? (mx - minOf(albedo)) / mx : 0.0;
if (m == MAT_LAVA) return 0.50 + 0.50 * smoothstep(0.40, 0.80, lum);
if (m == MAT_FIRE) return 1.0;
if (m == MAT_SOUL) return smoothstep(0.30, 0.75, mx) * smoothstep(-0.14, 0.02, albedo.b - albedo.r);
if (m == MAT_COPPER_FIRE) return smoothstep(0.66, 0.92, mx) * smoothstep(0.02, 0.20, max(albedo.g - albedo.r, minOf(albedo) - 0.70));
if (m == MAT_TORCH) return smoothstep(0.55, 0.92, mx) * smoothstep(0.25, 0.6, albedo.r - albedo.b * 0.6);
if (m == MAT_LANTERN) return smoothstep(0.55, 0.95, mx) * smoothstep(0.15, 0.5, albedo.r - albedo.b);
if (m == MAT_GLOW_FULL) return 0.35 + 0.65 * smoothstep(0.3, 0.9, lum);
if (m == MAT_REDSTONE) return smoothstep(0.45, 0.9, albedo.r) * smoothstep(0.25, 0.6, albedo.r - albedo.g);
if (m == MAT_MAGMA) return smoothstep(0.35, 0.85, albedo.r) * smoothstep(0.1, 0.45, albedo.r - albedo.b) * 0.8;
if (m == MAT_GLOW_PARTIAL) return smoothstep(0.45, 0.95, mx) * smoothstep(0.25, 0.7, sat) * 0.8;
if (m == MAT_PORTAL || m == MAT_END_PORTAL) return 0.9;
if (m == MAT_UNLIT) return 1.0;
#ifdef GLOWING_ORES
if (m == MAT_ORE) return smoothstep(0.24, 0.55, sat) * smoothstep(0.25, 0.75, mx) * 0.40;
#endif
if (lightLevel > 0.3 && (m == MAT_DEFAULT || m == MAT_VINE))
return lightLevel * smoothstep(0.5, 0.95, mx) * 0.8;
return 0.0;
}
vec2 matSpecular(int m, vec3 albedo) {
if (m == MAT_METAL) return vec2(0.78, 1.00);
if (m == MAT_GEM) return vec2(0.86, 0.08);
if (m == MAT_POLISHED) return vec2(0.70, 0.04);
if (m == MAT_PAVED) return vec2(0.57, 0.045);
if (m == MAT_GLASS) return vec2(0.95, 0.04);
if (m == MAT_ICE) return vec2(0.88, 0.02);
if (m == MAT_SLIME) return vec2(0.80, 0.04);
if (m == MAT_SNOW) return vec2(0.30, 0.02);
if (m == MAT_LEAVES) return vec2(0.40, 0.03);
if (m == MAT_LAVA) return vec2(0.0, 0.0);
if (m == MAT_GLAZED) return vec2(0.80, 0.05);
if (m == MAT_WOOD) return vec2(0.30, 0.035);
if (m == MAT_MASONRY) return vec2(0.22, 0.035);
if (m == MAT_CLOTH) return vec2(0.0, 0.02);
return vec2(0.12, 0.03);
}
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
float voxelFade(vec3 c) {
vec3 d = min(c, vec3(VOX_SIZE) - c);
return saturate((minOf(d) - 2.0) / 10.0);
}
const uint VOX_TINT = 2u;
const uint VOX_SOLID = 4u;
const uint VOX_LIGHT = 8u;
uint voxelKind(uint v) { return v >> 28; }
float voxelLevel(uint v) { return float((v >> 24) & 15u) / 15.0; }
vec3 voxelColor(uint v) { return vec3(float((v >> 12) & 63u), float((v >> 6) & 63u), float(v & 63u)) / 63.0; }
float voxelBright(uint v) { return float((v >> 18) & 63u) / 63.0; }
bool voxelIsLeaf(uint v) { return (v >> 24) == ((VOX_TINT << 4) | 15u); }
vec3 voxelLeafColor(uint v) { return sqr(voxelColor(v)) * sqr(voxelBright(v)); }
vec3 voxelTint(uint v) { return voxelIsLeaf(v) ? 0.56 + 0.20 * voxelColor(v) : voxelColor(v); }
#if defined VOXEL_LIGHT && !defined VOXEL_WRITER && !defined VOXEL_FLOOD
uniform sampler3D floodTexA;
vec3 voxelLight(vec3 p) {
vec3 c = voxelCoord(p);
float f = voxelFade(c);
return f > 0.0 ? textureLod(floodTexA, c / vec3(VOX_SIZE), 0.0).rgb * f : vec3(0.0);
}
vec3 voxelLightHue(vec3 p, vec3 n, out float known) {
vec3 L = voxelLight(p + n * 0.55);
float m = maxOf(L);
known = smoothstep(2e-5, 4e-4, m);
return L / max(m, 1e-8);
}
#endif
vec3 heldLightColor(int id) {
if (id == 10024) return vec3(0.20, 0.85, 1.00);
if (id == 10025) return vec3(1.00, 0.12, 0.04);
if (id == 10034) return vec3(0.30, 1.00, 0.34);
if (id == 10050 || id == 10057) return vec3(0.70, 0.95, 1.00);
if (id == 10051) return vec3(0.55, 1.00, 0.45);
if (id == 10052) return vec3(1.00, 0.62, 0.92);
if (id == 10054) return vec3(1.00, 0.36, 0.08);
if (id == 10055) return vec3(1.00, 0.94, 0.98);
if (id == 10056) return vec3(0.75, 0.50, 1.00);
return vec3(1.00, 0.66, 0.34);
}
#ifdef NO_SKY_WORLD
const float LAVA_LEVEL = 31.9;
const vec3 LAVA_LIGHT = vec3(1.0, 0.27, 0.052);
vec3 lavaGlow(float worldY) {
float h = max(worldY - LAVA_LEVEL, 0.0);
return LAVA_LIGHT * (0.150 * exp(-h / 24.0) + 0.040 * exp(-h / 80.0));
}
#endif
struct Surface {
vec3 albedo;
vec3 normal;
vec3 flatNormal;
vec3 pos;
vec3 view;
float blockLight;
float skyLight;
float ao;
float smoothness;
float f0;
float emission;
float sss;
int material;
vec3 indirect;
bool traced;
};
struct LightEnv {
vec3 lightDir;
vec3 lightColor;
SH1 ambient;
SH1 sky;
};
const float SUN_STRENGTH = 1.24;
const float AMBIENT_STRENGTH = 0.80;
LightEnv getLightEnv() {
LightEnv e;
e.lightDir = gLightDir;
e.lightColor = stateFetch(STATE_LIGHT);
e.ambient = stateEnvSH();
e.sky = stateSkySH();
return e;
}
#ifndef TRACED_GAIN
#define TRACED_GAIN 1.20
#endif
#ifndef SHADE_COOL
#define SHADE_COOL 0.28
#endif
#ifndef SKY_SHEEN
#define SKY_SHEEN 0.6
#endif
#ifndef SIDE_FILL
#define SIDE_FILL 0.50
#endif
#ifndef GROUND_FILL
#define GROUND_FILL 0.48
#endif
vec3 fillLight(LightEnv env, vec3 n) {
#ifdef NO_SKY_WORLD
return shIrradiance(env.ambient, n);
#else
vec3 sky = shIrradiance(env.sky, n);
vec3 top = stateFetch(STATE_ZENITH);
float l = luminance(sky);
sky = mix(sky, top * (l / max(luminance(top), 1e-6)), SHADE_COOL * gDayFactor * (1.0 - rainStrength));
sky *= mix(1.0, mix(SIDE_FILL, 1.0, smoothstep(-1.0, 1.0, n.y)), gDayFactor * (1.0 - 0.5 * rainStrength));
vec3 ground = max(shIrradiance(env.ambient, n) - shIrradiance(env.sky, n), vec3(0.0)) * mix(1.0, GROUND_FILL, gDayFactor);
float empty = stateFetch(STATE_VOID).r;
if (empty > 0.01) {
vec3 mist = env.lightColor * (0.30 * max(gLightDir.y, 0.0)) + shIrradiance(env.sky, vec3(0.0, 1.0, 0.0)) * 0.60;
ground = mix(ground, mist * ((0.5 - 0.5 * n.y) * 0.42), empty);
}
return sky + ground;
#endif
}
vec3 blockLightHued(float l, vec3 hue, float known) {
if (l <= 0.0) return vec3(0.0);
float d = (1.0 - l) * 15.0;
float core = 1.0 / (1.0 + d * d * 0.55);
float tail = l * l * l * 0.080;
float i = (core * core * 2.8 + core * 0.42 + tail) * BLOCKLIGHT_BRIGHTNESS;
i *= 1.0 - 0.52 * rainStrength * gDayFactor;
vec3 warm = mix(vec3(1.0, 0.46, 0.16), vec3(1.0, 0.73, 0.43), saturate(core * 1.6));
vec3 col = mix(vec3(1.0, 0.93, 0.85), warm, BLOCKLIGHT_WARMTH);
if (known > 0.0) {
vec3 h = mix(hue, vec3(1.0), 0.24 * saturate(core * 1.6));
h *= sqrt(0.60 / max(luminance(h), 0.08));
col = mix(col, h, known);
}
return col * i;
}
vec3 blockLightAt(float l, vec3 p, vec3 n) {
#ifdef VOXEL_LIGHT
if (l <= 0.0) return vec3(0.0);
float known;
vec3 hue = voxelLightHue(p, n, known);
return blockLightHued(l, hue, known);
#else
return blockLightHued(l, vec3(1.0), 0.0);
#endif
}
#ifndef COVER_FALL
#define COVER_FALL 0.40
#endif
float skyVisibility(float skyLight) {
return exp2((skyLight - 1.0) * 15.0 * COVER_FALL) * smoothstep(0.0, 0.25, skyLight);
}
float roughDiffuse(vec3 N, vec3 L, vec3 V, float sigma) {
float NoL = dot(N, L), NoV = saturate(dot(N, V));
float s2 = sigma * sigma;
float A = 1.0 - 0.5 * s2 / (s2 + 0.33);
float B = 0.45 * s2 / (s2 + 0.09);
float sv = dot(L, V) - NoL * NoV;
float t = sv > 0.0 ? max(max(NoL, NoV), 1e-3) : 1.0;
return saturate(NoL) * max(A + B * sv / t, 0.0);
}
vec3 multiBounceAO(float ao, vec3 albedo) {
vec3 a = 2.0404 * albedo - 0.3324;
vec3 b = -4.7951 * albedo + 0.6417;
vec3 c = 2.7552 * albedo + 0.6903;
return max(vec3(ao), ((ao * a + b) * ao + c) * ao);
}
float ggxD(float NoH, float a) {
float a2 = a * a;
float d = NoH * NoH * (a2 - 1.0) + 1.0;
return a2 / (PI * d * d);
}
float ggxVisibility(float NoL, float NoV, float a) {
float a2 = a * a;
float gv = NoL * sqrt(NoV * NoV * (1.0 - a2) + a2);
float gl = NoV * sqrt(NoL * NoL * (1.0 - a2) + a2);
return 0.5 / max(gv + gl, 1e-5);
}
vec3 fresnelSchlick3(float c, vec3 f0) {
return f0 + (1.0 - f0) * pow5(1.0 - saturate(c));
}
float roughnessFromSmoothness(float s) {
float r = 1.0 - s;
return max(r * r, 0.0025);
}
vec3 specularHighlight(vec3 N, vec3 V, vec3 L, vec3 f0, float alpha, vec3 lc) {
float NoL = dot(N, L);
if (NoL <= 0.0) return vec3(0.0);
float a = max(alpha, 0.012);
vec3 H = normalize(V + L);
float NoH = saturate(dot(N, H));
float NoV = max(dot(N, V), 0.05);
float VoH = saturate(dot(V, H));
float D = ggxD(NoH, a);
float Vis = ggxVisibility(NoL, NoV, a);
vec3 F = fresnelSchlick3(VoH, f0);
return lc * PI * NoL * D * Vis * F;
}
#ifndef CROWN_SHAPE
#define CROWN_SHAPE 1.0
#endif
#ifndef NEG_FILL
#define NEG_FILL 0.40
#endif
#ifndef LEAF_GLOW
#define LEAF_GLOW 0.70
#endif
#ifndef CROWN_SUN
#define CROWN_SUN 0.28
#endif
#ifndef NEEDLE_GLOW
#define NEEDLE_GLOW 0.48
#endif
#ifndef BLADE_GLOW
#define BLADE_GLOW 0.60
#endif
#ifndef AMID_WALL
#define AMID_WALL 3.2
#endif
#ifndef LAVA_HOLD
#define LAVA_HOLD 0.40
#endif
#ifndef LAVA_PALE
#define LAVA_PALE 0.30
#endif
#ifndef AMID_LAMP
#define AMID_LAMP 0.36
#endif
float gLampShare = 0.0;
#if DEBUG_VIEW > 0
vec3 gDbgDirect, gDbgIndirect, gDbgShadow;
#endif
vec3 shadeSurface(Surface s, LightEnv env, ShadowInfo shadow, float cloudSh) {
vec3 N = s.normal;
vec3 L = env.lightDir;
bool tuft = s.material >= MAT_PLANT && s.material <= MAT_STEM && s.material != MAT_VINE;
if (s.material == MAT_VINE) N = normalize(mix(N, vec3(0.0, 1.0, 0.0), 0.30));
vec3 Nblade = N;
if (tuft) N = normalize(mix(N, vec3(0.0, 1.0, 0.0), s.flatNormal.y > 0.9 ? 0.42 : 0.82));
float NoL = dot(N, L);
vec3 fillUp = fillLight(env, vec3(0.0, 1.0, 0.0)), fillN = fillLight(env, N);
bool metal = s.f0 >= 0.9;
vec3 f0 = metal ? s.albedo : vec3(s.f0);
vec3 diffAlbedo = metal ? s.albedo * (s.material == MAT_METAL ? 0.42 : 0.14) : s.albedo;
float skyVis = skyVisibility(s.skyLight);
#ifdef NO_SKY_WORLD
vec3 vis = mix(vec3(1.0), shadow.light, shadow.fade);
#else
vec3 vis = mix(vec3(smoothstep(0.55, 0.95, s.skyLight) * shadow.beyond), shadow.light, shadow.fade);
if (shadow.waterDepth <= 0.0) vis *= smoothstep(0.0, 0.10, s.skyLight);
#endif
float beam = cloudBeam(cloudSh);
float cloudGlow = max(cloudSh - beam, 0.0);
#ifdef NO_SKY_WORLD
vec3 lc = env.lightColor * SUN_STRENGTH * mix(1.9, 1.0, gDayFactor);
#else
vec3 lc = env.lightColor * SUN_STRENGTH * mix(mix(1.9, 1.0, moonlitNight()), 1.0, gDayFactor);
#endif
vec3 waterT = vec3(1.0);
float underwater = 0.0;
if (shadow.waterDepth > 0.0) {
underwater = 1.0;
float down = shadow.waterDepth * max(L.y, 0.02), cosW = sqrt(1.0 - (1.0 - L.y * L.y) / (WATER_IOR * WATER_IOR));
waterT = waterTransmittance(down / cosW) * (1.0 - fresnelDielectric(max(L.y, 0.02), WATER_IOR));
vec3 Lw = normalize(vec3(L.xz / WATER_IOR, cosW)).xzy;
vec2 surfXZ = waterCoord(s.pos + Lw * (down / cosW));
waterT *= waterCaustics(surfXZ, gTime, down);
}
lc *= waterT;
vec3 lcGlow = lc * cloudGlow;
#ifndef NO_SKY_WORLD
{
vec3 up = fillUp;
lcGlow = mix(lcGlow, up * (luminance(lcGlow) / max(luminance(up), 1e-6)), 0.80 * gDayFactor);
}
#endif
lc *= beam;
s.albedo = max(s.albedo, vec3(0.05 * maxOf(s.albedo)));
float wrap = 0.35 * s.sss;
float lambert = saturate((NoL + wrap) / (1.0 + wrap));
#ifdef ROUGH_DIFFUSE
if (s.sss <= 0.0 && !metal && underwater <= 0.0) lambert = roughDiffuse(N, L, s.view, mix(0.45, 0.20, saturate(s.smoothness * 1.6)));
#endif
if (tuft) lambert *= mix(1.0, 0.30, smoothstep(-0.10, 0.80, dot(-s.view, L)));
vec3 direct = lc * vis * lambert;
vec3 transmitted = vec3(0.0);
float against = s.material == MAT_LEAVES || s.material == MAT_VINE ? CROWN_SHAPE * smoothstep(0.10, 0.72, dot(-s.view, L)) * (1.0 - smoothstep(0.36, 0.78, L.y)) : 0.0;
if (s.material == MAT_LEAVES || s.material == MAT_VINE) direct *= 1.0 + CROWN_SUN * mix(0.35, 1.0, smoothstep(16.0, 64.0, length(s.pos))) * (1.0 - against) * gDayFactor * (1.0 - rainStrength);
#ifdef SUBSURFACE_SCATTERING
if (s.sss > 0.0) {
bool crownLeaf = s.material == MAT_LEAVES;
float through = shadow.blockerDepth < 0.0 ? 1.0 : (crownLeaf ? exp(-max(shadow.blockerDepth - 0.45, 0.0) * mix(2.3, 4.6, against)) : exp(-shadow.blockerDepth * mix(1.9, s.material >= MAT_PLANT && s.material <= MAT_PLANT_UPPER ? 1.35 : 0.44, s.sss)));
if (shadow.blockerDepth >= 0.0) through *= shadow.leafy;
vec3 visFar = vis * mix(0.26, 1.0, smoothstep(-0.25, 0.60, NoL));
vec3 visT = mix(visFar, max(vis, vec3(through)), shadow.fade);
float VoL = dot(-s.view, L);
float forward = pow4(saturate(VoL * 0.5 + 0.5));
float spread = saturate(0.62 - 0.55 * NoL);
float mx = max(maxOf(s.albedo), 1e-3);
float fresh = (1.0 - smoothstep(0.72, 0.98, s.albedo.r / max(s.albedo.g, 1e-4)));
vec3 pigment = pow(s.albedo / mx, vec3(mix(1.02, crownLeaf ? 1.30 : 1.10, fresh))) * vec3(1.00, 1.0, 0.86) * pow(mx, 0.62);
if (!crownLeaf) pigment = mix(pigment, vec3(luminance(pigment)) * vec3(1.16, 0.98, 0.62), 0.30 * fresh);
if (crownLeaf) pigment = mix(vec3(luminance(pigment)), pigment, 0.86) * vec3(1.09, 0.98, 0.94);
bool frozen = s.material == MAT_SNOW || s.material == MAT_ICE;
if (frozen) pigment = s.albedo * vec3(0.75, 0.9, 1.0);
float ahead = sqr(forward);
float off = max(1.0 - VoL, 0.0);
float blaze = 0.95 * exp(-12.0 * off) + 1.30 * exp2(-26.0 * sqrt(off));
float thin = crownLeaf && s.f0 < 0.025 ? NEEDLE_GLOW : 1.0;
transmitted = lc * visT * pigment * s.sss * thin * ((crownLeaf ? 0.31 * (1.0 - 0.60 * against) : 0.40) * spread + (crownLeaf ? LEAF_GLOW * (0.42 * (1.0 - 0.60 * against) * ahead + blaze) * vec3(1.09, 1.0, 0.86)
: 0.46 * forward + (tuft ? BLADE_GLOW * (0.80 * ahead + 0.60 * blaze) * vec3(1.14, 1.0, 0.92) : vec3(0.0))));
if (tuft && s.flatNormal.y > 0.9) transmitted *= mix(0.64, 0.92, ahead);
}
#endif
float inHall = 1.0;
#ifndef NIGHT_FILL
#define NIGHT_FILL 2.3
#endif
vec3 ambientGain = AMBIENT_STRENGTH * mix(NIGHT_FILL, mix(mix(1.00, 0.84, gGolden), 1.80, rainStrength * (1.0 - snowStorm)), gDayFactor) * gShadeTint;
vec3 ambN = fillN * ambientGain;
if (s.material == MAT_LEAVES && s.albedo.r > s.albedo.g * 1.08) {
ambN = mix(ambN, luminance(ambN) * vec3(1.10, 0.96, 1.02), 0.62);
ambN *= mix(vec3(1.0), s.albedo / max(luminance(s.albedo), 1e-3), 0.40);
}
if (s.sss > 0.0) ambN = mix(ambN, fillUp * ambientGain, 0.45 * s.sss);
if (s.material == MAT_LEAVES || s.material == MAT_VINE) ambN *= 1.0 + mix(0.42, 0.18, gDayFactor) * (1.0 - smoothstep(0.10, 0.45, luminance(s.albedo)));
ambN *= 1.0 - 0.42 * against;
#ifndef NO_SKY_WORLD
if (s.material == MAT_LEAVES && !s.traced) ambN *= mix(0.46, 1.10, smoothstep(0.62, 1.0, s.skyLight));
#endif
bool snowy = s.material == MAT_SNOW;
vec3 aoColor = multiBounceAO(snowy ? pow(s.ao, 1.7) : s.ao, diffAlbedo * (snowy ? 0.45 : 1.0));
#ifdef NO_SKY_WORLD
ambN += lavaGlow(s.pos.y + cameraPosition.y) * sqr(0.62 - 0.38 * N.y) * mix(0.16, 1.0, lavaSight(s.pos + s.flatNormal * 0.6, 2.5));
vec3 ambient = ambN * aoColor;
#else
vec3 ambient = ambN * skyVis * aoColor;
float hall = eyeIndoors() * gDayFactor * (1.0 - inCave);
if (s.traced) {
ambient = s.indirect * (ambientGain / gShadeTint) * mix(vec3(1.0), aoColor, 0.60) * TRACED_GAIN;
if (hall > 0.01) {
float opened = luminance(s.indirect) / max(luminance(fillUp), 1e-5);
float well = smoothstep(0.70, 1.0, s.skyLight) * (1.0 - smoothstep(0.35, 0.85, opened));
inHall = mix(1.0, mix(0.13, 1.25, smoothstep(0.02, 0.82, s.skyLight)) * (1.0 + 0.95 * well), hall);
inHall = mix(inHall, 1.0, smoothstep(0.80, 0.97, luminance(s.indirect) / max(luminance(fillN * gShadeTint), 1e-5)));
ambient *= inHall;
}
if (s.material == MAT_LEAVES || s.material == MAT_VINE) ambient *= 1.38;
}
#endif
#ifdef GRASS_3D
if (tuft) ambient *= 1.95;
#else
if (tuft) ambient *= 1.0 - 0.22 * rainStrength;
#endif
#ifndef NO_SKY_WORLD
if (s.sss < 0.05 && !tuft) ambient *= 1.0 - NEG_FILL * gDayFactor * (1.0 - rainStrength) * (1.0 - inCave) * smoothstep(0.04, 0.20, gSunDir.y) * (1.0 - smoothstep(-0.50, 0.12, dot(N, gSunDir))) * (1.0 - smoothstep(0.35, 0.80, abs(N.y)));
#endif
ambient += lcGlow * (max(L.y, 0.0) * (0.5 + 0.5 * N.y)) * skyVis * aoColor;
if (underwater > 0.0) ambient *= exp(-WATER_EXT * shadow.waterDepth * max(L.y, 0.2));
vec3 block = blockLightAt(s.blockLight, s.pos, s.flatNormal) * mix(vec3(1.0), aoColor, 0.75);
#ifdef HANDHELD_LIGHT
float held = float(max(heldBlockLightValue, heldBlockLightValue2)) / 15.0;
if (held > 0.0) {
float dist = length(s.pos);
float hl = saturate(held - dist / 15.0);
float facing = saturate(dot(N, s.view) * 0.6 + 0.4);
int item = heldBlockLightValue >= heldBlockLightValue2 ? heldItemId : heldItemId2;
#ifdef VOXEL_LIGHT
vec3 heldHue = blockLightHued(hl, heldLightColor(item), 1.0);
#else
vec3 heldHue = blockLightHued(hl, vec3(1.0), 0.0);
#endif
block += heldHue * facing * mix(vec3(1.0), aoColor, 0.5);
}
#endif
block *= mix(1.35, 1.0 + 5.5 * rainSeen, gDayFactor);
float dayHere = s.skyLight;
#ifndef NO_SKY_WORLD
if (s.traced) dayHere *= mix(0.40, 1.0, smoothstep(0.03, 0.50, luminance(s.indirect) / max(luminance(fillUp), 1e-5)));
#endif
block *= 1.0 + mix(2.4, 0.35, inCave) * gDayFactor * (1.0 - smoothstep(0.12, 0.86, dayHere));
block *= mix(1.0, 0.22, gDayFactor * smoothstep(0.02, 0.30, gSunDir.y) * (1.0 - rainStrength) * sqr(dayHere));
block /= 1.0 + maxOf(block) * stateFetch(STATE_EXPOSURE).r * mix(1.0 / 8.0, 1.0 / AMID_WALL, amidLamps());
if (s.material == MAT_LAVA) block = vec3(0.0);
block *= 1.0 - 0.9 * s.emission;
vec3 minLight = vec3(0.60, 0.72, 1.0) * 0.0042 * MIN_LIGHT * aoColor;
minLight += vec3(0.55, 0.75, 1.0) * 0.16 * nightVision;
if (gStrike > 0.01) {
vec3 sd = gStrikePos - s.pos;
float sr = length(sd);
float facing = saturate(dot(N, sd / max(sr, 1.0)) * 0.8 + 0.2);
ambient += HELL_STRIKE * gStrikeLand * aoColor * (0.05 + 1.5 * facing / (1.0 + sqr(sr / 62.0))) * mix(0.06, 1.0, lavaSight(s.pos + s.flatNormal * 0.6, 2.5));
}
vec3 bounced = s.traced ? vec3(0.0) : s.indirect * INDIRECT_STRENGTH * mix(1.0, s.ao, 0.5);
#ifndef NO_SKY_WORLD
float lavaDay = smoothstep(0.15, 0.45, gDayFactor);
if (s.material == MAT_LAVA) diffAlbedo *= mix(1.0, LAVA_PALE, lavaDay);
#endif
vec3 color = diffAlbedo * (direct + ambient + block + minLight + bounced) + transmitted;
#if DEBUG_VIEW > 0
gDbgDirect = direct + transmitted / max(diffAlbedo, vec3(0.02));
gDbgIndirect = ambient + block + minLight + bounced;
gDbgShadow = vec3(maxOf(vis), beam, saturate(NoL));
#endif
gLampShare = saturate(luminance(diffAlbedo * block) / max(luminance(color), 1e-7));
gLampShare = max(gLampShare, s.emission);
float alpha = roughnessFromSmoothness(s.smoothness);
if (s.smoothness > 0.02) {
float gloss = metal ? 1.0 : smoothstep(0.02, 0.35, s.smoothness);
vec3 Ns = tuft ? (dot(Nblade, s.view) < 0.0 ? -Nblade : Nblade) : N;
vec3 wax = tuft ? 0.42 * mix(vec3(1.0), diffAlbedo / max(maxOf(diffAlbedo), 1e-3), 0.72) : vec3(1.0);
if (s.material == MAT_LEAVES || s.material == MAT_VINE) wax = mix(0.20 * mix(vec3(1.0), diffAlbedo / max(maxOf(diffAlbedo), 1e-3), 0.72), vec3(0.75), soak);
color += specularHighlight(Ns, s.view, L, f0, alpha, lc * vis) * gloss * wax;
}
#ifndef NO_SKY_WORLD
if (!metal && s.smoothness < 0.45 && underwater <= 0.0 && s.emission < 0.5) {
vec3 Ns = tuft ? normalize(mix(dot(Nblade, s.view) < 0.0 ? -Nblade : Nblade, vec3(0.0, 1.0, 0.0), 0.45)) : N;
float nv = saturate(dot(Ns, s.view));
vec3 R = reflect(-s.view, Ns);
vec3 seen = shRadiance(env.ambient, R) * gShadeTint;
float open = s.traced ? saturate(luminance(s.indirect) / max(luminance(fillN), 1e-6)) : skyVis;
color += seen * aoColor * (open * inHall * SKY_SHEEN * (s.sss > 0.0 ? 0.55 : 0.85) * (0.03 + 0.21 * pow5(1.0 - nv)));
}
#endif
if ((s.material == MAT_SNOW || s.material == MAT_ICE || s.material == MAT_SAND) && luminance(lc * vis) > 0.001) {
float dist = length(s.pos);
float near = 1.0 - smoothstep(18.0, 46.0, dist);
if (near > 0.0) {
float lod = exp2(floor(log2(max(dist, 1.5) / 3.0) + 0.5));
vec3 cell = floor((fract(cameraPositionFract + s.pos) + vec3(((cameraPositionInt + 2048) & 4095) - 2048 + ivec3(floor(cameraPositionFract + s.pos)))) * 42.0 / max(lod, 0.5));
vec3 hr = hash33(cell);
vec3 cn = normalize(N + (hr - 0.5) * 1.5);
float g = pow(saturate(dot(cn, normalize(s.view + L))), 900.0);
float amount = s.material == MAT_SAND ? 0.09 : 1.0;
color += lc * vis * g * step(0.55, hr.z) * near * amount * 26.0;
}
}
if (s.emission > 0.0) {
vec3 e = s.albedo * (0.6 + 0.4 * s.albedo / max(maxOf(s.albedo), 1e-3));
float gain = min(6.5, 5.5 / max(stateFetch(STATE_EXPOSURE).r, 0.25));
gain /= 1.0 + (s.material == MAT_GLOW_FULL || s.material == MAT_GLOW_PARTIAL ? 2.6 : 0.5) * luminance(s.albedo);
float held = mix(1.0, AMID_LAMP, amidLamps());
#ifndef NO_SKY_WORLD
if (s.material == MAT_LAVA) held = min(held, mix(1.0, LAVA_HOLD, lavaDay));
#endif
gain *= held;
color += e * s.emission * gain * EMISSIVE_STRENGTH;
}
return color;
}
const int RIPPLE_N = 1024;
const int RIPPLE_MASK = RIPPLE_N - 1;
const float RIPPLE_CELLS = 8.0;
const float RIPPLE_REACH = float(RIPPLE_N / 2) / RIPPLE_CELLS - 3.0;
ivec2 rippleCell(vec2 playerXZ) {
return cameraPositionInt.xz * int(RIPPLE_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * RIPPLE_CELLS));
}
#ifdef RIPPLES_ON
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
void rippleReportWater(vec3 p) {
if (max(abs(p.x), abs(p.z)) > RIPPLE_REACH) return;
imageStore(waterLevelImg, rippleCell(p.xz) & RIPPLE_MASK, vec4(p.y + cameraPosition.y, float(frameCounter), 0.0, 0.0));
}
uniform sampler2D colortex14;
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
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
const int SHORE_N = 192;
const int SHORE_PAGES = 3;
#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D shoreTexA;
uniform sampler2D foamTex;
const float FOAM_SLOPE = 8.0;
vec4 shoreTexel(vec2 xz) { return texelFetch(shoreTexA, clamp(ivec2(floor(xz + cameraPositionFract.xz)) + SHORE_N / 2, ivec2(0), ivec2(SHORE_N - 1)), 0); }
vec4 shorePage(vec2 xz, int page) {
vec2 p = clamp((xz + cameraPositionFract.xz) / float(SHORE_N) + 0.5, 0.5 / float(SHORE_N), 1.0 - 0.5 / float(SHORE_N));
return textureLod(shoreTexA, vec2(p.x, (p.y + float(page)) / float(SHORE_PAGES)), 0.0);
}
vec2 shoreWorld(vec2 xz) { return eyePlace().xz + xz; }
float broadWater(vec2 xz) { return smoothstep(23.0, 34.0, shorePage(xz, 0).g); }
float surfFoam(vec2 p, vec2 flow, vec4 f, float wave, float t, float foot, out vec2 slope, out float crease) {
slope = vec2(0.0);
crease = 1.0;
if (f.x * f.z < 0.012) return 0.0;
float at = atan(flow.y, flow.x) * (3.0 / PI), k0 = floor(at), over = smoothstep(0.36, 0.64, at - k0);
float bare = 0.0, pores = 0.0, fine = (1.0 - smoothstep(0.012, 0.035, foot));
vec3 lump = vec3(0.0);
for (int j = 0; j < 2; j++) {
float w = j == 0 ? 1.0 - over : over;
if (w < 0.002) continue;
float th = (k0 + float(j)) * (PI / 3.0);
vec2 e = vec2(cos(th), sin(th)), n = vec2(-e.y, e.x);
vec2 q = vec2(dot(p, e) + f.w, dot(p, n)) * 0.125 + vec2(hash11(wave * 0.713 + 1.0), hash11(wave * 0.391 + 7.0));
float big = textureLod(foamTex, q * vec2(0.90, 1.0), 0.0).r;
bare += w * mix(big, big * 0.70 + 0.30 * textureLod(foamTex, q.xy * vec2(2.3, 2.6) + 0.37, 0.0).r, fine);
pores += w * textureLod(foamTex, q * vec2(5.3, 6.1) + 0.71, 0.0).r;
if (f.y > 0.02) {
for (int c = 0; c < 2; c++) {
float x = fract(t * 0.9 + 0.5 * float(c)), v = 1.0 - abs(2.0 * x - 1.0);
vec4 m = textureLod(foamTex, (q + vec2((0.5 - x) * 0.26 + float(c) * 0.41, float(c) * 0.23)) * 1.15, 0.0);
vec2 g = (m.ba * 2.0 - 1.0) * FOAM_SLOPE;
vec4 m2 = textureLod(foamTex, (q + vec2((0.5 - x) * 0.26, float(c) * 0.37)) * 3.7, 0.0);
vec2 g2 = (m2.ba * 2.0 - 1.0) * FOAM_SLOPE;
lump += w * v * vec3(m.g * (0.62 + 0.55 * m2.g), e * (g.x + g2.x * 0.7) + n * (g.y + g2.y * 0.7));
}
}
}
float share_ = saturate(f.x * (0.72 + 0.56 * noise2(p * 0.43 + 11.0)));
float soft = 0.10 + 0.5 * smoothstep(0.02, 0.30, foot), edge = 1.0 - min(share_ * 1.12, 1.0);
float cover = smoothstep(edge - soft, edge + mix(0.62, 0.22, saturate(f.y * 1.6)), bare);
cover *= mix(1.0, mix(0.58, 0.90, saturate(f.y * 1.4)) + 0.52 * pores, fine * 0.9 + 0.1);
cover = saturate(cover);
cover = mix(cover, share_, smoothstep(0.10, 0.50, foot));
if (f.y > 0.02) {
crease = mix(1.0, lump.x, saturate(f.y * 1.3));
slope = lump.yz * f.y * (1.0 - smoothstep(0.03, 0.20, foot));
}
return cover * f.z;
}
#endif
float rainRoofSoft(vec3 p) { return 0.0; }
in vec2 vUv;
in vec2 vLight;
in vec4 vColor;
in vec3 vNormal;
in vec3 vPlayerPos;
in vec3 vShift;
in vec3 vSurfN;
in vec4 vFoam;
in vec3 vFlow;
flat in float vWave;
flat in int vMaterial;
uniform sampler2D gtexture;
uniform float alphaTestRef;
/* RENDERTARGETS: 0,8,9 */
layout(location = 0) out vec4 sceneOut;
layout(location = 1) out vec4 waterData;
layout(location = 2) out vec4 waterAux;
uniform sampler2D colortex12;
uniform sampler2D depthtex1;
#define SSR_SCENE colortex12
#define TRACER
#if defined TRACED_LIGHT && defined INDIRECT_LIGHT && AO_QUALITY > 0 && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define TRACED
#endif
#if defined TRACED && defined TRACER
uniform usampler3D voxelTex;
#define TRACED_MIRROR
float tracedShare(vec3 p) {
vec3 c = voxelCoord(p), d = min(c, vec3(VOX_SIZE) - c);
return saturate((minOf(d) - 3.0) / 14.0);
}
struct Around { vec3 sun, up, below; };
Around aroundNow() {
Around a;
LightEnv env = getLightEnv();
a.sun = env.lightColor * SUN_STRENGTH;
a.up = shIrradiance(env.sky, vec3(0.0, 1.0, 0.0)) * gShadeTint;
vec3 level = a.sun * max(gLightDir.y, 0.0) + a.up;
a.below = mix(level * vec3(0.10, 0.12, 0.07), level * 0.30, stateFetch(STATE_VOID).r);
return a;
}
float gLeafAt;
uint gLeafKind;
float walk(vec3 p, vec3 D, int steps, bool lamps, out vec3 face, out uint v, out vec3 T) {
gLeafAt = -1.0;
gLeafKind = 0u;
vec3 c = voxelCoord(p);
ivec3 cell = ivec3(floor(c)), way = ivec3(sign(D));
vec3 inv = 1.0 / max(abs(D), vec3(1e-5));
vec3 next = mix(c - vec3(cell), vec3(cell) + 1.0 - c, step(vec3(0.0), D)) * inv;
T = vec3(1.0);
face = vec3(0.0);
v = 0u;
for (int i = 0; i < steps; i++) {
float t;
if (next.x < next.y && next.x < next.z) { t = next.x; next.x += inv.x; cell.x += way.x; face = vec3(-float(way.x), 0.0, 0.0); }
else if (next.y < next.z) { t = next.y; next.y += inv.y; cell.y += way.y; face = vec3(0.0, -float(way.y), 0.0); }
else { t = next.z; next.z += inv.z; cell.z += way.z; face = vec3(0.0, 0.0, -float(way.z)); }
if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOX_SIZE))) return -1.0;
v = texelFetch(voxelTex, cell, 0).r;
if (v == 0u) continue;
uint kind = voxelKind(v);
if (kind == VOX_SOLID || (lamps && kind == VOX_LIGHT)) return t;
if (kind == VOX_TINT) {
if (voxelIsLeaf(v)) { if (gLeafAt < 0.0) { gLeafAt = t; gLeafKind = v; } T *= 0.42; if (T.g < 0.08) return t; }
else T *= voxelTint(v);
}
}
return -1.0;
}
vec3 gLampOnFace = vec3(0.0);
vec3 lightOnFace(vec3 hit, vec3 face, Around a) {
float NoL = dot(face, gLightDir);
vec3 E = a.up * (0.60 + 0.26 * face.y) + a.sun * 0.035;
if (NoL > 0.0) E += a.sun * sampleShadowSimple(hit).rgb * (NoL * cloudShadow(hit, gLightDir));
gLampOnFace = voxelLight(hit + face * 0.5) * 0.9;
return E + gLampOnFace;
}
float gMirrorLamp = 0.0;
vec4 tracedMirror(vec3 p, vec3 D) {
gMirrorLamp = 0.0;
float share = tracedShare(p);
if (share <= 0.0) return vec4(0.0);
vec3 face, T;
uint v;
float t = walk(p + D * 0.05, D, 128, true, face, v, T);
Around a = aroundNow();
if (t < 0.0) {
float left = luminance(T);
return vec4(vec3(0.05, 0.09, 0.03) * a.up * (1.0 - left), (1.0 - left) * share);
}
vec3 hit = p + D * t + face * 0.08, c = voxelLeafColor(v);
vec3 L;
if (voxelKind(v) == VOX_LIGHT) L = voxelColor(v) * voxelLevel(v) * min(5.0, mix(4.0, 1.4, gDayFactor) / max(stateFetch(STATE_EXPOSURE).r, 0.25));
else if (voxelIsLeaf(v)) L = c * a.up * 1.3;
else L = c * lightOnFace(hit, face, a);
if (voxelKind(v) == VOX_LIGHT) gMirrorLamp = 1.0;
else if (!voxelIsLeaf(v)) gMirrorLamp = saturate(luminance(c * gLampOnFace) / max(luminance(L), 1e-9));
return vec4(T * L, share * tracedShare(hit));
}
#endif
float edgeFade(vec2 uv) {
vec2 e = smoothstep(vec2(0.0), vec2(0.07), uv) * smoothstep(vec2(0.0), vec2(0.07), 1.0 - uv);
return e.x * e.y;
}
vec3 traceScreen(vec3 P, vec3 R, float dither, int steps) {
if (steps <= 0) return vec3(0.0);
float dist = length(P);
float stepLen = 0.035 * dist + 0.06;
const float growth = 1.26;
float t = stepLen * (0.35 + 0.65 * dither);
float tPrev = 0.0;
for (int i = 0; i < steps; i++) {
vec3 p = P + R * t;
if (p.z > -0.06) break;
vec3 sp = viewToScreen(p);
if (sp.x < 0.0 || sp.y < 0.0 || sp.x > 1.0 || sp.y > 1.0) break;
#ifndef FAR_TERRAIN
if (sp.z >= 1.0) break;
#endif
float d = sceneDepth1uv(sp.xy);
float sceneZ = linearDepth(d), rayZ = -p.z;
if (d >= 0.56 && sceneZ < rayZ) {
float thick = (t - tPrev) * 1.6 + 0.35 + rayZ * 0.012;
if (rayZ - sceneZ < thick) {
float lo = tPrev, hi = t;
vec3 best = sp;
for (int k = 0; k < ROUNDS(6); k++) {
float mid = 0.5 * (lo + hi);
vec3 pm = P + R * mid, q = viewToScreen(pm);
float dq = sceneDepth1uv(q.xy);
if (linearDepth(dq) < -pm.z && dq >= 0.56) { hi = mid; best = q; } else { lo = mid; }
}
float dFinal = sceneDepth1uv(best.xy);
if (dFinal >= SKY_DEPTH) return vec3(0.0);
float err = abs(linearDepth(dFinal) + (P + R * hi).z);
float tol = 0.18 + 0.022 * linearDepth(dFinal);
float conf = 1.0 - smoothstep(tol, tol * 2.0, err);
return vec3(best.xy, conf * edgeFade(best.xy));
}
}
tPrev = t;
stepLen *= growth;
t += stepLen;
}
return vec3(0.0);
}
vec3 reflectionMiss(vec3 P, vec3 Rw) {
vec3 Rv = worldDirToView(Rw), onScreen = vec3(0.0);
float share = 0.0;
if (Rv.z < -1e-4) {
vec4 c = gbufferProjection * vec4(Rv, 0.0);
vec2 vp = c.xy / c.w * 0.5 + 0.5 + taaJitterNdc() * 0.5;
if (vp.y > 0.0 && vp.y < 1.0) {
vec2 q = vec2(clamp(vp.x, 0.004, 0.996), vp.y);
float dv = sceneDepth1uv(q);
if (dv >= SKY_DEPTH) share = edgeFade(vp);
else if (linearDepth(dv) > -P.z) share = 1.0 - smoothstep(0.10, 0.70, abs(vp.x - q.x));
if (share > 0.0) onScreen = min(textureLod(SSR_SCENE, q, 0.0).rgb, vec3(24.0));
if (share >= 1.0) return onScreen;
}
}
return mix(envSample(normalize(vec3(Rw.x, max(Rw.y, -0.02), Rw.z))), onScreen, share);
}
float gReflLamp = 0.0;
vec3 reflectionColor(vec3 P, vec3 Rw, float skyOcc, vec3 around, float dither, int steps) {
vec3 miss = reflectionMiss(P, Rw) * skyOcc + around * (1.0 - skyOcc);
gReflLamp = 1.0 - skyOcc;
vec3 hit = traceScreen(P, worldDirToView(Rw), dither, steps);
#ifdef TRACED_MIRROR
if (hit.z < 0.98) {
vec4 blocks = tracedMirror(viewToPlayer(P), Rw);
miss = mix(miss, blocks.rgb, blocks.a);
gReflLamp = mix(gReflLamp, gMirrorLamp * (1.0 - gDayFactor), blocks.a);
}
#endif
if (hit.z > 0.0) {
vec4 hc = textureLod(SSR_SCENE, hit.xy, 0.0);
gReflLamp = mix(gReflLamp, saturate(1.0 - hc.a), hit.z);
return mix(miss, hc.rgb, hit.z);
}
return miss;
}
#ifndef GLASS_BODY
#define GLASS_BODY 0.68
#endif
#ifndef GLASS_SHINE
#define GLASS_SHINE 0.115
#endif
struct Pane { vec3 T, N, dye; float F; };
Pane paneOf(inout Surface s, vec3 pigment, float texAlpha) {
Pane g;
float mx = max(maxOf(pigment), 1e-3);
float rim = smoothstep(0.45, 0.60, texAlpha);
g.T = mix(vec3(1.0), pow(pigment / mx, vec3(0.70)), 0.95) * mix(0.26, 0.98, pow(mx, 0.35));
g.T = pow(g.T, vec3(mix(1.0, 1.7, rim)));
vec3 wp = s.pos + cameraPositionFract + vec3(cameraPositionInt & 8191);
vec3 tilt = (hash33(floor(wp - s.normal * 0.1) + 3.0) - 0.5) * 0.015
+ (vec3(noise2(wp.zy * 0.8125 + wp.x), noise2(wp.xz * 0.8125 + wp.y), noise2(wp.xy * 0.8125 + wp.z)) - 0.5) * 0.013;
g.N = normalize(s.normal + tilt - s.normal * dot(tilt, s.normal));
float dyed = smoothstep(0.15, 0.75, (mx - min(min(pigment.r, pigment.g), pigment.b)) / mx) * GLASS_BODY;
g.F = mix(mix(0.185, GLASS_SHINE, dyed / GLASS_BODY), 1.0, pow5(1.0 - saturate(dot(g.N, s.view))));
g.dye = mix(vec3(1.0), pow(pigment / mx, vec3(0.46)) * 1.10, 0.80 * dyed);
s.albedo = pigment * (0.035 + 0.26 * min(min(pigment.r, pigment.g), pigment.b)) * mix(1.0, 2.2, rim) + mix(pigment, vec3(luminance(pigment)), 0.12) * (0.36 * dyed);
s.smoothness = 0.93;
s.f0 = 0.05;
return g;
}
void main() {
initGlobals();
vec4 tex = texture(gtexture, vUv);
vec3 N = normalize(vNormal);
float dist = length(vPlayerPos);
vec3 V = -vPlayerPos / max(dist, 1e-4);
if (vMaterial == MAT_WATER || vMaterial == MAT_WATER_PANE) {
#if defined GB_WATER && defined SHORE_ON
if (vFlow.z < 0.04 * noise2(shoreWorld(vPlayerPos.xz) * 9.0) && shoreTexel(vPlayerPos.xz).b < 0.0) discard;
#endif
if (!gl_FrontFacing) N = -N;
vec3 Nw = N;
float rough = 0.0;
float touch = 0.0;
if (abs(N.y) > 0.5) {
float pixelAngle = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
vec3 rest = vPlayerPos - vShift;
#ifdef SHORE_ON
gBroad = broadWater(rest.xz);
#endif
if (rainStrength > 0.01) gWaterOpen = smoothstep(0.35, 0.80, vLight.y) * (1.0 - rainRoofSoft(vPlayerPos));
WaterSurface w = waterSurface(waterCoord(rest), gTime, dist, pixelAngle, abs(V.y));
#if defined GB_WATER && defined RIPPLES_ON
if (max(abs(vPlayerPos.x), abs(vPlayerPos.z)) < RIPPLE_REACH) {
rippleReportWater(rest);
float seen = saturate(1.75 - dist * pixelAngle / max(abs(V.y), 0.06) / 0.70);
vec2 stir = rippleSlope(rest.xz) * (WATER_RIPPLE_STRENGTH * seen);
float owned = saturate(length(stir) * 6.0);
touch = packTouch(length(stir) * 2.4, 0.0);
w.slope = w.slope * mix(1.0, 0.25, owned) + stir;
w.variance *= mix(1.0, 0.3, owned);
}
#endif
float drops = rainStrength * (1.0 - snowStorm) * gWaterOpen;
if (drops > 0.01 && vLight.y > 0.85) {
float fadeR = 1.0 - smoothstep(24.0, 56.0, dist);
if (fadeR > 0.0) w.slope += waterRainRipples(waterCoord(vPlayerPos), gTime) * drops * fadeR;
}
Nw = waterNormal(w);
#if defined GB_WATER && defined SHORE_ON
vec3 ns = normalize(vSurfN);
float stands = 1.0 - ns.y;
if (stands > 1e-4) {
vec3 small = vec3(-w.slope.x, 0.0, -w.slope.y) * mix(1.0, 0.45, saturate(stands * 4.0));
w.variance = w.variance * mix(1.0, 0.45, saturate(stands * 4.0)) + sqr(0.19 * smoothstep(0.20, 0.75, stands));
Nw = normalize(ns + small - ns * dot(small, ns));
}
{
float foot = dist * pixelAngle / max(abs(dot(V, Nw)), 0.12);
vec2 at = shoreWorld(vPlayerPos.xz) - ns.xz * (vShift.y * 0.9), slope;
float crease, foam = surfFoam(at, vFlow.xy, vFoam, vWave, gTime, foot, slope, crease);
if (foam > 0.02) {
vec3 lumps = vec3(-slope.x, 0.0, -slope.y) * 0.60;
Nw = normalize(mix(Nw, normalize(ns + lumps - ns * dot(lumps, ns)), saturate(foam * 1.5)));
touch = packTouch(0.0, foam);
if (foam > 0.5) w.variance = sqr(0.4 * mix(1.0, crease, smoothstep(0.5, 0.75, foam)));
}
}
#endif
if (N.y < 0.0 || (isEyeInWater == 1 && vPlayerPos.y > 0.0)) Nw = -Nw;
rough = saturate(sqrt(w.variance) * 2.5);
} else if (vMaterial == MAT_WATER_PANE) {
touch = TOUCH_PANE;
} else {
vec2 q = fallingCoord(vPlayerPos, N);
const float e = 0.04;
vec2 dh = fallingShape(q, gTime, e).yz;
vec3 across = abs(N.x) > abs(N.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
Nw = normalize(N - (across * dh.x + vec3(0.0, 1.0, 0.0) * dh.y) / e * 0.16);
rough = 0.30;
touch = TOUCH_FALLS;
}
vec3 tint = vColor.rgb;
float bright = max((tint.r + 2.0 * tint.g + tint.b) * 0.25, 1e-3);
float co = (tint.r - tint.b) / bright;
float cg = (tint.g - 0.5 * (tint.r + tint.b)) / bright;
sceneOut = vec4(0.0);
waterData = vec4(encodeNormal(Nw), encodeWaterDist(dist), 1.0);
waterAux = vec4(pack2x8(vec2(vLight.y, rough)), pack2x8(clamp(vec2(co, cg) * 0.125 + 0.5, 0.0, 1.0)), pack2x8(vec2(vLight.x, touch)), 1.0);
return;
}
waterData = vec4(0.0);
waterAux = vec4(0.0);
vec4 col = tex * vColor;
float puff = 0.0, wide = 0.0;
if (puff <= 0.0 && col.a < max(alphaTestRef, 0.004)) discard;
if (col.a > 0.9) {
waterData = vec4(0.0, 0.0, 0.0, 1.0);
waterAux = vec4(0.0, 0.0, 0.0, 1.0);
}
LightEnv env = getLightEnv();
vec3 albedo = srgbToLinear(col.rgb);
if (!gl_FrontFacing) N = -N;
Surface s;
s.albedo = albedo;
s.normal = N;
s.flatNormal = N;
s.pos = vPlayerPos;
s.view = V;
s.blockLight = vLight.x;
s.skyLight = vLight.y;
s.ao = 1.0;
vec2 sp = matSpecular(vMaterial, albedo);
s.smoothness = sp.x;
s.f0 = sp.y;
s.emission = matEmission(vMaterial, col.rgb, -1.0);
s.sss = matSubsurface(vMaterial);
s.material = vMaterial;
s.indirect = vec3(0.0);
s.traced = false;
vec4 noise = blueNoise(gl_FragCoord.xy);
ShadowInfo shd = sampleShadow(vPlayerPos, N, env.lightDir, noise.xy, 6, 8);
float cs = cloudShadow(vPlayerPos, env.lightDir);
vec3 refl = vec3(0.0);
bool pane = vMaterial == MAT_GLASS;
Pane glass;
if (pane) glass = paneOf(s, albedo, tex.a);
if (s.smoothness > 0.5) {
vec3 from = (gbufferModelView * vec4(vPlayerPos, 1.0)).xyz;
if (pane) from += worldDirToView(N) * 0.03;
refl = reflectionColor(from, reflect(-V, pane ? glass.N : N), skyVisibility(vLight.y), pane ? blockLightAt(vLight.x, vPlayerPos, vec3(0.0)) * 0.22 : vec3(0.0), noise.x, pane ? 15 : 13);
}
vec3 color = shadeSurface(s, env, shd, cs);
float alpha = col.a;
if (pane) {
vec3 own = color + refl * glass.dye * glass.F, pass = glass.T * (1.0 - glass.F), bg = texelFetch(colortex12, ivec2(gl_FragCoord.xy), 0).rgb;
float a = clamp(1.0 - (pass.r + pass.g + pass.b) / 3.0, 0.03, 1.0);
sceneOut = vec4((bg * (pass - (1.0 - a)) + own) / a, a);
return;
}
if (s.smoothness > 0.5) {
float F = fresnelSchlick(dot(N, V), max(s.f0, 0.02));
float a2 = alpha + (1.0 - alpha) * F;
color = (color * alpha * (1.0 - F) + refl * F) / max(a2, 1e-4);
alpha = a2;
}
sceneOut = vec4(color, alpha);
}

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_COMPOSITE
#define WORLD_NETHER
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
uniform float far;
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
uniform float bowFade;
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
vec3 decodeNormal(vec2 e) {
e = e * 2.0 - 1.0;
vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
if (v.z < 0.0) v.xy = (1.0 - abs(v.yx)) * octSign(v.xy);
return normalize(v);
}
vec2 unpack2x8(float p) {
float v = floor(p * 65535.0 + 0.5);
float hi = floor(v / 256.0);
return vec2(hi, v - hi * 256.0) / 255.0;
}
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
float decodeWaterDist(float c) { return 0.05 * exp2(c * 20.0); }
#define farWaterHidden(code, solid, uv) ((code) > 0.0 && (solid) < 1.0 && decodeWaterDist(code) > ((solid) < 0.56 ? 0.0 : length(screenToView(uv, solid)) * 1.01 + 0.5))
vec2 taaJitterPixels() {
#ifdef TAA
return jitterPixels(frameCounter);
#else
return vec2(0.0);
#endif
}
vec2 viewSize() { return vec2(viewWidth, viewHeight); }
vec2 viewTexel() { return 1.0 / vec2(viewWidth, viewHeight); }
vec2 taaJitterNdc() { return taaJitterPixels() * 2.0 / vec2(viewWidth, viewHeight); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#define gameDepth0(p) min(texelFetch(depthtex0, p, 0).r, texelFetch(depthtex1, p, 0).r)
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
const float SKY_DEPTH = 1.9;
#if defined VOXY
uniform sampler2D vxDepthTexOpaque;
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProj;
#define farDepthTex0 vxDepthTexTrans
#define farDepth1(p) texelFetch(vxDepthTexOpaque, p, 0).r
#define farProject vxProj
#else
uniform sampler2D dhDepthTex0;
uniform sampler2D dhDepthTex1;
uniform mat4 dhProjection;
#define farDepthTex0 dhDepthTex0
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
#define sceneDepth0(p) mergeDepth(gameDepth0(p), texelFetch(farDepthTex0, p, 0).r)
#define sceneDepth1(p) mergeDepth(texelFetch(depthtex1, p, 0).r, farDepth1(p))
#define sceneDepth1uv(u) sceneDepth1(depthPixel(u))
#else
const float SKY_DEPTH = 1.0;
#define sceneDepth0(p) gameDepth0(p)
#define sceneDepth1(p) texelFetch(depthtex1, p, 0).r
#define sceneDepth1uv(u) textureLod(depthtex1, u, 0.0).r
#endif
vec3 projectAndDivide(mat4 m, vec3 p) {
vec4 h = m * vec4(p, 1.0);
return h.xyz / h.w;
}
vec3 screenToView(vec2 uv, float depth) {
#ifdef FAR_TERRAIN
if (depth >= 1.0) {
vec3 v = projectAndDivide(gbufferProjectionInverse, vec3(uv * 2.0 - 1.0 - taaJitterNdc(), 0.0));
return v * (max((depth - 1.0) * FAR_CODE, 1.0) / -v.z);
}
#endif
vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
ndc.xy -= taaJitterNdc();
return projectAndDivide(gbufferProjectionInverse, ndc);
}
vec3 viewToScreen(vec3 viewPos) {
vec3 ndc = projectAndDivide(gbufferProjection, viewPos);
ndc.xy += taaJitterNdc();
return ndc * 0.5 + 0.5;
}
vec3 viewToPlayer(vec3 viewPos) { return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz; }
vec3 viewDirToWorld(vec3 d) { return mat3(gbufferModelViewInverse) * d; }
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
#ifndef LAKE_GOLD
#define LAKE_GOLD 1.0
#endif
#ifndef TANK_CLEAR
#define TANK_CLEAR 0.60
#endif
#ifndef TANK_LAMPS
#define TANK_LAMPS 6.0
#endif
#ifndef LAKE_BODY
#define LAKE_BODY 1.10
#endif
uniform sampler2D colortex4;
const float ATLAS_SIZE = 1024.0;
const vec4 REGION_ENV = vec4( 0.0, 0.0, 512.0, 512.0);
const vec4 REGION_CSHAD = vec4(512.0, 0.0, 512.0, 512.0);
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
vec4 atlasSample(vec4 region, vec2 p) {
vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
float phaseHG(float c, float g) {
float g2 = g * g;
return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * c, 1e-5), 1.5));
}
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
vec3 atmSkyGain(float muS) {
float dip = clamp(-muS, 0.0, 0.15);
vec3 blueHour = mix(vec3(1.0), vec3(0.58, 0.92, 1.22), smoothstep(0.015, 0.10, dip));
return SKY_BRIGHTNESS * exp(30.0 * dip) * blueHour;
}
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
const int STATE_RIDGE = 8;
const int STATE_SKY_SH = 12;
const int STATE_VOID = 11;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
float amidLamps() { return saturate(texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(STATE_EXPOSURE, 0), 0).a * 2.0 - 2.0); }
const int RIM_BINS = 128;
vec2 rimFetch(int i) {
i &= RIM_BINS - 1;
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i & 31, 1 + (i >> 5)), 0).rg;
}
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
const vec3 BOW[41] = vec3[41](
vec3(0.111, 0.137, 0.197), vec3(0.112, 0.139, 0.202), vec3(0.113, 0.141, 0.206), vec3(0.114, 0.144, 0.210), vec3(0.117, 0.147, 0.214), vec3(0.119, 0.150, 0.218),
vec3(0.122, 0.152, 0.224), vec3(0.125, 0.153, 0.229), vec3(0.128, 0.156, 0.236), vec3(0.131, 0.160, 0.243), vec3(0.135, 0.164, 0.251), vec3(0.138, 0.168, 0.259),
vec3(0.142, 0.173, 0.268), vec3(0.145, 0.180, 0.278), vec3(0.150, 0.185, 0.289), vec3(0.153, 0.192, 0.302), vec3(0.159, 0.198, 0.318), vec3(0.164, 0.206, 0.335),
vec3(0.164, 0.214, 0.356), vec3(0.183, 0.222, 0.380), vec3(0.183, 0.236, 0.411), vec3(0.192, 0.243, 0.453), vec3(0.200, 0.259, 0.492), vec3(0.215, 0.276, 0.595),
vec3(0.261, 0.278, 0.829), vec3(0.291, 0.284, 0.999), vec3(0.180, 0.384, 0.845), vec3(0.000, 0.656, 0.460), vec3(0.168, 0.857, 0.117), vec3(0.726, 0.752, 0.000),
vec3(0.969, 0.432, 0.000), vec3(0.695, 0.162, 0.000), vec3(0.329, 0.043, 0.000), vec3(0.115, 0.008, 0.000), vec3(0.032, 0.001, 0.000), vec3(0.008, 0.000, 0.000),
vec3(0.002, 0.000, 0.000), vec3(0.000, 0.000, 0.000), vec3(0.000, 0.000, 0.000), vec3(0.000, 0.000, 0.000), vec3(0.000, 0.000, 0.000));
const vec3 BOW2[21] = vec3[21](
vec3(0.001, 0.000, 0.000), vec3(0.004, 0.000, 0.000), vec3(0.019, 0.001, 0.000), vec3(0.076, 0.006, 0.000), vec3(0.228, 0.035, 0.000), vec3(0.426, 0.138, 0.000),
vec3(0.376, 0.321, 0.000), vec3(0.025, 0.392, 0.033), vec3(0.000, 0.270, 0.219), vec3(0.110, 0.132, 0.402), vec3(0.125, 0.115, 0.429), vec3(0.096, 0.118, 0.290),
vec3(0.083, 0.113, 0.211), vec3(0.084, 0.103, 0.197), vec3(0.081, 0.098, 0.175), vec3(0.063, 0.095, 0.159), vec3(0.075, 0.093, 0.148), vec3(0.085, 0.077, 0.140),
vec3(0.039, 0.087, 0.129), vec3(0.084, 0.080, 0.125), vec3(0.052, 0.074, 0.118));
const float BOW_FAR = 1500.0;
float rainbowAmount() {
#ifdef RAINBOW
return bowFade * (1.0 - smoothstep(0.10, 0.85, rainStrength)) * gSunVis * (1.0 - smoothstep(0.44, 0.68, gSunDir.y)) * RAINBOW_BRIGHTNESS;
#else
return 0.0;
#endif
}
vec3 bowAt(float a) {
float t = clamp((a - 36.0) * 5.0, 0.0, 39.999), u = clamp((a - 49.0) * 2.5, 0.0, 19.999);
int i = int(t), j = int(u);
vec3 one = mix(BOW[i], BOW[i + 1], t - float(i)) * (a < 36.0 ? 0.35 + 0.65 * smoothstep(4.0, 36.0, a) : (a > 44.0 ? 0.0 : 1.0));
vec3 two = a > 49.0 ? mix(BOW2[j], BOW2[j + 1], u - float(j)) * (1.0 - smoothstep(54.5, 59.0, a)) : vec3(0.0);
return one + two * 0.30 * smoothstep(0.50, 0.85, hash11(float(worldDay % 64) * 3.11 + 9.0));
}
vec3 throughRainbow(vec3 color, vec3 rd, float dist, vec3 sunC) {
float amount = rainbowAmount() * smoothstep(0.55 * BOW_FAR, 1.4 * BOW_FAR, dist);
if (amount <= 0.003) return color;
float a = degrees(acos(clamp(dot(rd, -gSunDir), -1.0, 1.0)));
if (a > 60.0) return color;
vec2 way = rd.xz / max(length(rd.xz), 0.05), at = cameraPosition.xz + way * BOW_FAR;
float up = rd.y / max(length(rd.xz), 0.05) * BOW_FAR, day = float(worldDay % 64) * 5.37;
float rain = noise2(at / 780.0 + vec2(day, gTime * 0.006)) * 0.66 + noise2(at / 290.0 + vec2(gTime * 0.013, day)) * 0.34;
rain = mix(0.20, 1.0, smoothstep(0.32, 0.62, rain)) * mix(0.62, 1.0, hash11(day + 3.0));
rain *= mix(1.0, 0.42, smoothstep(0.35, 1.25, up / max(CLOUD_ALTITUDE + 60.0 - cameraPosition.y, 80.0))) * smoothstep(-0.05, 0.02, rd.y);
float k = amount * rain;
color *= mix(vec3(1.0), vec3(0.74, 0.79, 0.86), 0.80 * k * (1.0 - smoothstep(36.0, 60.0, a)));
vec3 bow = bowAt(a);
bow = max(mix(vec3(luminance(bow)), bow, 1.18), 0.0);
return color + bow * sunC * (1.10 * k);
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
#define WATER_SCATTER (mix(mix(LAKE_SCATTER, MURK_SCATTER, inSwamp), SEA_SCATTER, SEA_HERE))
#define WATER_EXT (mix(mix(LAKE_ABSORB + LAKE_SCATTER, MURK_ABSORB + MURK_SCATTER, inSwamp), SEA_ABSORB + SEA_SCATTER, SEA_HERE))
const float WATER_F0 = 0.020;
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
float gaussQuantile(float u) {
float x = 2.0 * u - 1.0;
float l = log(max(1.0 - x * x, 1e-6));
float tt = 4.3307 + 0.5 * l;
return 1.41421356 * sign(x) * sqrt(max(sqrt(tt * tt - l / 0.147) - tt, 0.0));
}
float fallingVeil(vec2 q, float t) {
float wander = (noise2(vec2(q.x * 0.7, q.y * 0.25 + t * 0.8)) - 0.5) * 0.16;
return noise2(vec2((q.x + wander) * 2.3, q.y * 0.34 + t * 1.9)) * 0.48
+ noise2(vec2((q.x + wander) * 5.9 + 7.0, q.y * 0.62 + t * 3.6)) * 0.32
+ noise2(vec2(q.x * 13.0 + 3.0, q.y * 1.10 + t * 6.4)) * 0.20;
}
vec2 fallingCoord(vec3 playerPos, vec3 n) {
vec3 a = abs(n);
return vec2(a.x > a.z ? playerPos.z + cameraPositionFract.z + float(cameraPositionInt.z % 2560) : playerPos.x + cameraPositionFract.x + float(cameraPositionInt.x % 2560),
playerPos.y + cameraPositionFract.y + float(cameraPositionInt.y));
}
vec3 unpackTouch(float v) {
if (v > 0.985) return vec3(0.0, 0.0, 1.0);
if (v > 0.968) return vec3(0.0, 0.0, 2.0);
return v > 0.492 ? vec3(0.0, saturate((v - 0.505) / 0.46), 0.0) : vec3(v / 0.48, 0.0, 0.0);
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
vec3 swellShare() { return texelFetch(colortex4, ivec2(297, 512), 0).rgb; }
bool surfNear() { return texelFetch(colortex4, ivec2(297, 512), 0).a > 0.9; }
vec4 shoreTexel(vec2 xz) { return texelFetch(shoreTexA, clamp(ivec2(floor(xz + cameraPositionFract.xz)) + SHORE_N / 2, ivec2(0), ivec2(SHORE_N - 1)), 0); }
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
float broadWater(vec2 xz) { return smoothstep(23.0, 34.0, shorePage(xz, 0).g); }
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
vec2 swellCrest(int k, float i, vec2 w) {
vec2 o = vec2(hash11(i * 0.317 + float(k) * 7.1 + 5.0), hash11(i * 0.731 + float(k) * 3.3 + 9.0)) * 251.0;
float set = 0.80 + 0.20 * sin(i * 0.86 + float(k) * 2.0);
float part = noise2(w * 0.026 + o) * 0.82 + noise2(w * 0.071 + o.yx) * 0.18;
return vec2(set * mix(0.34, 1.22, smoothstep(0.22, 0.64, part)),
(noise2(w * 0.034 + o.yx + 31.0) - 0.5) * 0.19 + (noise2(w * 0.12 + o) - 0.5) * 0.03);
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
float sprayNoise(vec3 p) {
float i = floor(p.y), f = fract(p.y);
f = f * f * (3.0 - 2.0 * f);
return mix(noise2(p.xz + i * vec2(37.0, 17.0)), noise2(p.xz + (i + 1.0) * vec2(37.0, 17.0)), f);
}
vec4 fogShadow(vec3 p, out float waterDepth);
const float SPRAY_TOP = 9.0 * max(SHORE_WAVE_HEIGHT, 1.0);
vec4 wallSpray(vec3 rd, float tEnd, vec3 sun, vec3 sky, float t, float dither) {
float lvl = 62.9 - cameraPosition.y;
float ta = 0.25, tb = min(tEnd, 56.0);
if (abs(rd.y) > 1e-4) {
float a = (lvl - 0.4) / rd.y, b = (lvl + SPRAY_TOP) / rd.y;
ta = max(ta, min(a, b)); tb = min(tb, max(a, b));
} else if (lvl > 0.4 || lvl < -SPRAY_TOP) return vec4(0.0);
if (tb <= ta) return vec4(0.0);
if (!surfNear()) return vec4(0.0);
vec3 S = vec3(0.0); float T = 1.0;
vec3 share = swellShare();
float tt = ta + dither * 0.9;
for (int i = 0; i < 56; i++) {
if (tt >= tb) break;
vec3 p = rd * tt;
vec4 c = shoreTexel(p.xz);
if (abs(c.r) > 3.4 || c.a > 0.62 || shoreFade(p.xz) <= 0.0) { tt += 0.9; continue; }
float dt = 0.17;
tt += dt;
Shore s = shoreAt(p.xz);
if (s.size <= 0.25 || s.beach > 0.6 || s.d > 3.2) continue;
float wall = (1.0 - s.beach) * smoothstep(0.25, 0.50, s.size), level = abs(c.b) - 1000.0, yy = p.y + cameraPosition.y - level;
float H = surfTall(s.size) * shoreFade(p.xz), dens = 0.0;
float best = 0.0, tau = 0.0, n = 0.0, kind = 0.0;
WallHit hit;
for (int m = 0; m < 6; m++) {
int k = m >> 1;
float a = dot(s.n, SWELL_DIR[k]), amp = swellHere(s, k, share, a), at = swellAtShore(s, k, a, t), i1 = floor(at) - float(m & 1);
vec2 crest = swellCrest(k, i1, s.w);
float tau1 = (at - i1 - crest.y) * SWELL_P[k], h = H * amp * crest.x;
if (amp >= 0.03 && tau1 >= -0.2 && tau1 <= 4.5 && h >= 0.06) {
WallHit hit1 = wallHit(h, max(s.depth, 0.5), tau1);
float size = max(hit1.jet, hit1.top * (1.0 - hit1.fall * hit1.fall) * step(0.001, hit1.fall)) + 0.5 * hit1.rise;
if (size > best) { best = size; hit = hit1; tau = tau1; n = i1; kind = float(k); }
}
}
if (best > 0.0) {
float vary = noise2(s.w * 0.31 + n * 3.1 + kind * 9.0) * 0.7 + noise2(s.w * 0.83 + n * 1.7) * 0.3;
vary = 0.25 + 2.3 * vary * vary;
float jetNow = hit.jet * vary, Hj = hit.top * vary;
vec3 q = vec3(s.w.x, yy, s.w.y);
float grain = sprayNoise(q * vec3(2.6, 1.9, 2.6) + vec3(0.0, -tau * 3.0, n * 7.3 + kind * 3.1)) * 0.65 + sprayNoise(q * 6.1 + vec3(5.0, -tau * 5.0, n * 3.7)) * 0.35;
float strands = sprayNoise(vec3((s.w.x + s.w.y) * 3.1, yy * 0.45 - tau * 2.6, n * 5.0)) * 0.6 + sprayNoise(vec3((s.w.x - s.w.y) * 7.9, yy * 1.3 - tau * 4.0, n * 2.0 + 9.0)) * 0.4;
float edge = jetNow * (0.55 + 0.80 * strands);
float sheet = (1.0 - smoothstep(0.15, 0.95, s.d)) * smoothstep(hit.rise * 0.5 - 0.1, hit.rise * 0.5 + 0.35, yy) * (1.0 - smoothstep(edge - 0.45, edge + 0.25, yy)) * (1.0 - hit.fall) * smoothstep(0.05, 0.4, jetNow);
float top = Hj * (1.0 - hit.fall * hit.fall) * (0.75 + 0.5 * strands), out_ = 0.35 + 2.4 * hit.fall;
float cloud = (1.0 - smoothstep(out_ - 0.5, out_ + 0.7, s.d)) * (1.0 - smoothstep(top - 0.6, top + 0.8, yy)) * smoothstep(-0.3, 0.5, yy) * smoothstep(0.0, 0.25, hit.fall) * (1.0 - hit.fall);
float drops = smoothstep(0.40, 0.74, grain);
float lace = (1.0 - smoothstep(0.05, 0.60, s.d)) * exp(-sqr((yy - hit.rise) / 0.40)) * smoothstep(0.15, 0.5, hit.rise);
dens = wall * (sheet * (0.35 + 1.2 * strands) * 3.2 + cloud * drops * 4.5 + cloud * 0.35 + lace * drops * 1.6);
}
if (dens <= 0.002) continue;
float sigma = dens * 2.4, Ts = exp(-sigma * dt);
float fwd = 0.45 + 0.9 * pow(saturate(dot(rd, gLightDir) * 0.5 + 0.5), 6.0);
float under;
vec3 lit = sun * fogShadow(p, under).rgb * (cloudShadow(p, gLightDir) * fwd * 0.62) + sky * 0.85;
S += T * lit * (1.0 - Ts);
T *= Ts;
if (T < 0.02) break;
}
return vec4(S, 1.0 - T);
}
#endif
#define MAT_DEFAULT 0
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
in vec2 vUv;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex8;
uniform sampler2D colortex9;
uniform sampler2D colortex15;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 sceneOut;
#define SSR_SCENE colortex0
#ifndef NIGHT_MIRROR
#define NIGHT_MIRROR 4.0
#endif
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
#ifndef AIR_DAY_SCALE
#define AIR_DAY_SCALE 2.0
#endif
#ifndef AIR_ALPHA
#define AIR_ALPHA 0.55
#endif
#ifndef AIR_CLEAR_NEAR
#define AIR_CLEAR_NEAR 0.50
#endif
#ifndef AIR_NEAR_SUN
#define AIR_NEAR_SUN 0.75
#endif
float layerPath(float y, float mu, float t, float h0, float H) {
if (abs(mu) < 1e-4) return t * exp(-max(y - h0, 0.0) / H);
float sc = (h0 - y) / mu;
float below, a = 0.0, b = t;
if (mu > 0.0) { below = clamp(sc, 0.0, t); a = below; }
else { below = t - clamp(sc, 0.0, t); b = t - below; }
float above = b > a ? H / mu * (exp(-(y + mu * a - h0) / H) - exp(-(y + mu * b - h0) / H)) : 0.0;
return below + max(above, 0.0);
}
#ifndef AIR_GLOW
#define AIR_GLOW 0.95
#endif
vec3 airSunTint() {
float s = (1.0 - smoothstep(0.16, 0.72, gSunDir.y)) * smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - rainStrength);
float low = (1.0 - smoothstep(0.10, 0.45, gSunDir.y)) * s;
float gold = (1.0 - smoothstep(0.30, 0.98, gSunDir.y)) * smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - rainStrength);
return mix(vec3(1.0), vec3(1.20, 1.0, 0.66), max(gold, s)) * mix(1.0, AIR_GLOW, s) * mix(1.0, 1.10, low);
}
#ifndef VALLEY_AIR
#define VALLEY_AIR 1.0
#endif
float valleyFloor() {
return min(clamp(cameraPosition.y - 14.0, 63.0, 84.0), cameraPosition.y - 2.0);
}
#ifndef BODY_LOW
#define BODY_LOW 0.0016
#endif
#ifndef BODY_NOON
#define BODY_NOON 0.0005
#endif
#ifndef BODY_TROPIC
#define BODY_TROPIC 0.0150
#endif
#ifndef SHAFT_SKY
#define SHAFT_SKY 0.22
#endif
#ifndef BODY_HIGH
#define BODY_HIGH 7.0
#endif
#ifndef BODY_REACH
#define BODY_REACH 175.0
#endif
#ifndef BODY_TAKES
#define BODY_TAKES 0.42
#endif
#ifndef BODY_GOLD
#define BODY_GOLD 0.45
#endif
#ifndef BODY_KNEE
#define BODY_KNEE 0.9
#endif
#ifndef BODY_SKY
#define BODY_SKY vec3(0.06, 0.12, 0.26)
#endif
#ifndef SKY_FILTER
#define SKY_FILTER 0.66
#endif
#ifndef SKYLIT
#define SKYLIT 0.00046
#endif
#ifndef SKYLIT_REACH
#define SKYLIT_REACH 260.0
#endif
#ifndef SKYLIT_AHEAD
#define SKYLIT_AHEAD 0.70
#endif
#ifndef SKYLIT_SHADE
#define SKYLIT_SHADE 0.10
#endif
#ifndef SKYLIT_SUN
#define SKYLIT_SUN vec3(1.06, 1.00, 0.94)
#endif
#ifndef SKYLIT_HUE
#define SKYLIT_HUE vec3(0.22, 0.64, 1.10)
#endif
float litAgainst(float cosSun) { return smoothstep(-0.30, 0.45, cosSun) * (1.0 - smoothstep(0.34, 0.62, gSunDir.y)); }
#ifndef AIR_SEA
#define AIR_SEA 1.0
#endif
#ifndef LIT_AIR
#define LIT_AIR 0.0032
#endif
#ifndef LIT_FILL
#define LIT_FILL 1.0
#endif
#ifndef LIT_TAKES
#define LIT_TAKES 0.70
#endif
#ifndef LIT_HIGH
#define LIT_HIGH 10.0
#endif
#ifndef LIT_FROM
#define LIT_FROM 30.0
#endif
#ifndef LIT_FULL
#define LIT_FULL 105.0
#endif
#ifndef LIT_FAR
#define LIT_FAR vec3(0.80, 0.98, 1.20)
#endif
#ifndef LIT_REACH
#define LIT_REACH 75.0
#endif
#ifndef LIT_PEARL
#define LIT_PEARL 0.62
#endif
float litAir() {
float up = smoothstep(-0.10, 0.12, gSunDir.y), noon = smoothstep(0.55, 0.95, gSunDir.y);
return LIT_AIR * up * mix(1.0, 0.72, noon) * AIR_BODY * M_AIR * (1.0 - rainStrength) * (1.0 - 0.75 * inDesert) * (1.0 - 0.85 * inJungle) * (1.0 - 0.60 * inSwamp);
}
float litPhase(float cosT) { float p = mix(phaseHG(cosT, 0.76), phaseHG(cosT, 0.30), 0.42); return LIT_FILL * 0.0796 + 0.60 * p / (1.0 + BODY_KNEE * p); }
vec3 litSunlight(vec3 E, float cosT) { vec3 g = airSunTint(); return E * mix(vec3(1.0), mix(vec3(1.0), g / luminance(g), 0.70 * (1.0 - rainStrength)), 0.30) * litPhase(cosT); }
vec3 litSkylight(vec3 amb) { return mix(amb, vec3(luminance(amb)) * vec3(1.05, 1.00, 1.03), LIT_PEARL); }
vec3 litTone(float t) { return mix(vec3(1.0), LIT_FAR, smoothstep(60.0, 180.0, t)); }
vec4 litAirPath(vec3 from, vec3 dir, float len, float off, vec3 amb) {
float now = litAir() * (1.0 - litAgainst(dot(dir, gSunDir)));
if (now < 1e-6) return vec4(0.0, 0.0, 0.0, 1.0);
float y = from.y - valleyFloor(), m = off + 0.5 * len;
float tau = now * (0.76 * layerPath(y, dir.y, len, 1.5, LIT_HIGH * 1.4427) + 0.24 * layerPath(y, dir.y, len, 0.0, 66.4)) * smoothstep(LIT_FROM, LIT_FULL, m) * exp(-m / LIT_REACH);
vec3 E = stateFetch(STATE_LIGHT) * PI * atmSkyGain(gSunDir.y);
return vec4((litSunlight(E, dot(dir, gLightDir)) * 0.85 + litSkylight(amb)) * litTone(m) * tau, exp(-tau * LIT_TAKES));
}
const float FAR_SEA_LEVEL = 62.9;
#ifndef MIST_SUN
#define MIST_SUN 0.33
#endif
#ifndef LOWLAND
#define LOWLAND 0.86
#endif
#ifndef LOWLAND_CLEAR
#define LOWLAND_CLEAR 1900.0
#endif
#ifndef FAR_OVER
#define FAR_OVER 0.016
#endif
#ifndef MIST_SKY
#define MIST_SKY 0.70
#endif
vec3 farSea(vec3 rd, vec3 sunC, vec3 skyUp) {
float c = saturate(-rd.y);
float t = max(cameraPosition.y - FAR_SEA_LEVEL, 1.2) / max(c, 1e-4);
vec2 wxz = cameraPosition.xz + rd.xz * t;
float covers = t / max(c, 1e-3) * 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
float lanes = (noise2(wxz * vec2(0.0021, 0.0029) + gTime * 0.0016) - 0.5) * saturate(400.0 / covers - 0.5)
+ (noise2(wxz * vec2(0.0083, 0.0110) - gTime * 0.0042) - 0.5) * saturate(105.0 / covers - 0.5) * 0.8
+ (noise2(wxz * vec2(0.0370, 0.0450) + gTime * 0.0130) - 0.5) * saturate(24.0 / covers - 0.5) * 0.7
+ (noise2(wxz * vec2(0.1500, 0.1900) - gTime * 0.0400) - 0.5) * saturate(6.0 / covers - 0.5) * 0.6;
float F = 0.02 + 0.34 * pow5(1.0 - c) * (1.0 + 0.85 * lanes);
vec3 refl = vec3(0.0);
float wsum = 0.0;
vec2 side = vec2(-rd.z, rd.x);
vec4 bn = blueNoise(gl_FragCoord.xy);
for (int i = 0; i < 9; i++) {
vec2 j = fract(bn.xy + float(i) * vec2(0.754878, 0.569840));
float x = float(i) + j.x;
float lift = 0.015 + 0.048 * x + 0.004 * x * x;
float w = exp(-x * 0.26);
float spread = 3.0 * (0.20 + 0.05 * x);
for (int k = 0; k < 3; k++) {
vec2 d = rd.xz + side * (((float(k) + j.y) / 3.0 - 0.5) * spread);
refl += envSample(normalize(vec3(d.x, c + lift, d.y))) * w;
wsum += w;
}
}
refl /= wsum;
vec3 deep = WATER_SCATTER / WATER_EXT * (sunC * max(gLightDir.y, 0.0) * 0.22 + skyUp * 0.24) * 1.45;
vec3 lane = specularHighlight(vec3(0.0, 1.0, 0.0), -rd, gLightDir, vec3(WATER_F0), 0.13, sunC);
return deep * (1.0 - F) + refl * F + lane * (0.72 / (1.0 + 0.55 * luminance(lane) * max(stateFetch(STATE_EXPOSURE).r, 0.25)));
}
float seaBeyond(vec2 h) {
#ifdef FAR_TERRAIN
return 0.0;
#else
float base = (atan(h.y, h.x) / TAU + 0.5) * float(RIM_BINS) - 0.5, sum = 0.0, all = 1e-4, own = 0.0, near = 1e-4;
int mid = int(floor(base));
for (int k = -17; k <= 18; k++) {
float w = max(1.0 - abs(float(mid + k) - base) / 18.0, 0.0);
vec2 v = rimFetch(mid + k);
sum += w * v.r * v.g;
all += w * v.g;
float c = max(1.0 - abs(float(mid + k) - base) / 7.0, 0.0);
own += c * v.r * v.g;
near += c * v.g;
}
return max(smoothstep(0.38, 0.66, sum / all) * smoothstep(0.3, 1.5, all), smoothstep(0.80, 0.97, own / near) * smoothstep(0.6, 2.4, near));
#endif
}
#ifndef HILLS_CLEAR
#define HILLS_CLEAR 5200.0
#endif
#ifndef HILLS_HEIGHT
#define HILLS_HEIGHT 1.55
#endif
float farShadow(vec3 viewPos, vec3 Lv, float noise, float from) {
float z = -viewPos.z;
float len = max(min(0.60 * z, 280.0), min(from * 2.0, 600.0));
float bias = 0.35 + 0.0032 * z;
bool away = Lv.z < -0.15;
const int N = 22;
for (int i = 0; i < N; i++) {
float t = (float(i) + noise) / float(N);
float s = from + 0.9 + 0.003 * z + len * t * t * (from > 1.0 ? 1.0 : t);
vec3 p = viewPos + Lv * s;
if (p.z > -2.0) break;
vec3 sp = viewToScreen(p);
if (minOf(min(sp.xy, 1.0 - sp.xy)) < 0.0) break;
float d = sceneDepth0(ivec2(sp.xy * viewSize()));
if (d < 0.56 || d >= SKY_DEPTH) continue;
float there = linearDepth(d);
float behind = -p.z - there;
if (behind > bias && (behind < 5.0 + 0.45 * s || (away && there > z - 3.0 - 0.02 * z))) return 0.0;
}
return 1.0;
}
float ridgeShadow(vec3 playerPos, vec3 L) {
float edge = stateFetch(STATE_RIDGE).r;
float flatL = max(length(L.xz), 1e-3);
float along = dot(playerPos.xz, L.xz) / flatL;
return smoothstep(-5.0, 5.0, playerPos.y + cameraPosition.y - edge - along * L.y / flatL);
}
float distantShadow(vec3 viewPos, vec3 playerPos, vec3 L, vec3 Lv, float noise) {
#ifdef NO_SKY_WORLD
return 1.0;
#else
float flatL = max(length(L.xz), 1e-3);
float along = dot(playerPos.xz, L.xz) / flatL;
float R = shadowDistance * 0.92;
float leave = max(sqrt(max(R * R - dot(playerPos.xz, playerPos.xz) + along * along, 0.0)) - along, 0.0);
float doubt = 1.0 - smoothstep(28.0, 70.0, leave * L.y / flatL);
if (doubt <= 0.0) return 1.0;
vec4 c = gbufferProjection * vec4(Lv, 0.0);
float inside = 0.0;
if (c.w > 1e-3) {
vec2 uv = c.xy / c.w * 0.5 + 0.5;
inside = smoothstep(0.0, 0.08, minOf(min(uv, 1.0 - uv)));
}
float v = inside < 1.0 ? ridgeShadow(playerPos, L) : 1.0;
if (inside > 0.0) v = mix(v, farShadow(viewPos, Lv, noise, leave), inside);
return mix(1.0, v, doubt);
#endif
}
vec4 fogShadow(vec3 p, out float waterDepth) {
waterDepth = 0.0;
vec3 clip = (shadowProjection * vec4((shadowModelView * vec4(toShadowFrame(p), 1.0)).xyz, 1.0)).xyz;
float edge = max(maxOf(abs(clip.xy)), abs(clip.z) * SHADOW_Z_SCALE);
if (edge > 0.98) return vec4(1.0);
vec3 sp = shadowDistort(clip) * 0.5 + 0.5;
float v1 = texture(shadowtex1HW, sp);
vec3 light = vec3(v1);
if (v1 <= 0.01) return vec4(light, v1);
float v0 = texture(shadowtex0HW, sp);
if (v0 < v1 - 0.01) {
if (textureLod(shadowcolor1, sp.xy, 0.0).r > 0.5) {
float z0 = textureLod(shadowtex0, sp.xy, 0.0).r;
waterDepth = max(sp.z - z0, 0.0) / (0.5 * SHADOW_Z_SCALE * abs(shadowProjection[2][2]));
} else {
#ifdef COLORED_SHADOWS
light = v1 * mix(textureLod(shadowcolor0, sp.xy, 0.0).rgb, vec3(1.0), v0);
#endif
}
}
return vec4(light, v1);
}
float waterPhase(float cosT) { return mix(1.0 / (4.0 * PI), phaseHG(cosT, 0.66), 0.55) * 1.25; }
vec3 sunInWater(vec3 p, vec3 L, vec3 sunlight, float clear, out float wd) {
vec4 sh = fogShadow(p, wd);
vec3 sun = sunlight * sh.rgb * cloudShadow(p, L) * 0.97;
if (wd > 0.0) {
float ly = max(L.y, 0.02), down = wd * ly, cosW = sqrt(1.0 - (1.0 - ly * ly) / (WATER_IOR * WATER_IOR));
bool tank = clear < 0.999;
float path = tank ? wd : down / cosW;
vec2 top = waterCoord(p + (tank ? L : normalize(vec3(L.x / WATER_IOR, cosW, L.z / WATER_IOR))) * path);
sun *= waterTransmittance(path * 0.80 * clear) * mix(1.0, waterCaustics(top, gTime, tank ? wd : down), 0.6) * (tank ? 1.0 : ly / cosW);
float sw = noise2(top * 0.27 + vec2(gTime * 0.11, -gTime * 0.07)) * 0.60
+ noise2(top * 0.71 - vec2(gTime * 0.16, gTime * 0.10)) * 0.40;
float shaft = smoothstep(0.40, 0.74, sw);
sun *= mix(1.0, 0.10 + 3.7 * shaft * shaft, smoothstep(0.5, 4.0, wd));
}
return sun;
}
vec3 tankWater(vec3 P, vec3 rd, float len, vec3 L, vec3 sunlight, vec3 amb, vec3 scat, float jitter, out vec3 T) {
const int N = 4 + VL_STEPS / 2;
float end = min(len, 48.0), phase = waterPhase(dot(rd, L)), prev = 0.0;
vec3 S = vec3(0.0);
T = vec3(1.0);
for (int i = 0; i < ROUNDS(N); i++) {
float a = float(i + 1) / float(N), t1 = end * a * sqrt(a), dt = t1 - prev, wd;
vec3 p = P + rd * mix(prev, t1, jitter);
prev = t1;
vec3 J = sunInWater(p, L, sunlight, TANK_CLEAR, wd) * phase;
J += amb * exp(-(WATER_EXT * TANK_CLEAR) * max(wd, 0.0) * max(L.y, 0.25) * 1.4);
#ifdef VOXEL_LIGHT
vec3 lamp = voxelLight(p);
J += lamp * maxOf(lamp) / (1.0 + 9.0 * maxOf(lamp)) * TANK_LAMPS;
#endif
vec3 Ts = exp(-(WATER_EXT * TANK_CLEAR) * dt);
S += T * J * (scat * TANK_CLEAR) * (1.0 - Ts) / (WATER_EXT * TANK_CLEAR);
T *= Ts;
}
T = exp(-(WATER_EXT * TANK_CLEAR) * len);
return S;
}
vec3 heldMirror(vec3 R, LightEnv env, vec3 L) {
vec3 sky = envSample(normalize(vec3(R.x, max(R.y, 0.01), R.z)));
vec3 land = (shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)) + env.lightColor * PI * max(L.y, 0.0) * 0.35) * vec3(0.040, 0.043, 0.026);
return mix(land, sky, smoothstep(-0.30, 0.10, R.y));
}
void main() {
initGlobals();
ivec2 px = ivec2(gl_FragCoord.xy);
vec4 scene = texelFetch(colortex0, px, 0);
vec3 color = scene.rgb;
float unlit = scene.a;
vec4 wd = texelFetch(colortex8, px, 0);
vec4 noise = blueNoise(gl_FragCoord.xy);
vec3 rdView = normalize(screenToView(vUv, 1.0));
vec3 rd = viewDirToWorld(rdView);
LightEnv env = getLightEnv();
vec3 L = env.lightDir;
#ifdef FAR_TERRAIN
{ float solid = texelFetch(depthtex1, px, 0).r; if (farWaterHidden(wd.b, solid, vUv)) wd = vec4(0.0); }
if (wd.b > 0.0 && abs(wd.a - 0.75) < 0.1) {
vec4 aux = texelFetch(colortex9, px, 0);
vec2 lm = unpack2x8(aux.r), rg = unpack2x8(aux.g), ba = unpack2x8(aux.b);
Surface s;
s.normal = s.flatNormal = decodeNormal(wd.rg);
if (dot(s.normal, rd) > 0.0) s.normal = s.flatNormal = -s.normal;
s.pos = rd * decodeWaterDist(wd.b);
s.view = -rd;
s.albedo = srgbToLinear(vec3(rg, ba.x));
s.skyLight = lm.x;
s.blockLight = lm.y;
s.ao = 1.0;
s.material = int(aux.a * 255.0);
vec2 sp = matSpecular(s.material, s.albedo);
s.smoothness = sp.x;
s.f0 = sp.y;
s.emission = matEmission(s.material, vec3(rg, ba.x), -1.0);
s.sss = matSubsurface(s.material);
s.indirect = vec3(0.0);
s.traced = false;
ShadowInfo shd = sampleShadow(s.pos, s.normal, L, noise.xy, 4, 6);
vec3 own = shadeSurface(s, env, shd, cloudShadow(s.pos, L));
float F = s.smoothness > 0.5 ? fresnelSchlick(dot(s.normal, s.view), max(s.f0, 0.02)) : 0.0;
vec3 refl = F > 0.0 ? reflectionMiss(rdView * decodeWaterDist(wd.b), reflect(rd, s.normal)) * skyVisibility(s.skyLight) : vec3(0.0);
vec3 through = color;
float a = ba.y;
if (s.material == MAT_GLASS) {
through *= pow(s.albedo / max(maxOf(s.albedo), 1e-3), vec3(0.52));
a = min(a, 0.45);
}
color = mix(through, own, a) * (1.0 - F) + refl * F;
unlit = mix(unlit, 1.0 - gLampShare, a);
} else
#endif
if (wd.a > 0.5 && wd.b > 0.0) {
vec3 Nw = decodeNormal(wd.rg);
float distW = decodeWaterDist(wd.b);
vec4 aux = texelFetch(colortex9, px, 0);
vec2 sr = unpack2x8(aux.r);
vec2 cc = unpack2x8(aux.g) * 8.0 - 4.0;
float skyL = sr.x;
float rough = sr.y / 2.5;
float blockL = unpack2x8(aux.b).x;
vec3 touch = unpackTouch(unpack2x8(aux.b).y);
float crease = 1.0;
if (touch.y > 0.5) { crease = sr.y; rough = 0.08; }
vec3 V = -rd;
vec3 Pv = rdView * distW;
vec3 Pw = rd * distW;
bool below = isEyeInWater == 1;
bool pane = touch.z > 1.5, upright = touch.z > 0.5, sheet = upright && !pane;
float NoV = dot(Nw, V);
if (NoV < 0.03) { Nw = normalize(Nw + V * (0.03 - NoV)); NoV = dot(Nw, V); }
float y = 1.0;
vec3 tint = max(vec3(y + 0.5 * cc.x - 0.5 * cc.y, y + 0.5 * cc.y, y - 0.5 * cc.x - 0.5 * cc.y), vec3(0.0));
tint /= max(maxOf(tint), 1e-3);
const vec3 TINT_REF = vec3(0.276, 0.518, 1.0);
vec3 hue = mix(vec3(1.0), clamp(tint / TINT_REF, 0.25, 4.0), WATER_BIOME_TINT);
hue /= max(luminance(hue), 0.3);
#ifdef SHORE_ON
gBroad = broadWater(Pw.xz);
if (distW > far * 0.8) rough = max(rough, 0.085 * gBroad * (1.0 - 0.6 * stillNight) * (1.0 - rainStrength) * smoothstep(far * 0.8, far * 1.3, distW));
#endif
vec3 scat = WATER_SCATTER * hue;
float dOpaque = sceneDepth1(px);
float distO = dOpaque >= SKY_DEPTH ? 1e5 : length(screenToView(vUv, dOpaque));
vec2 ruv = vUv;
#ifdef WATER_REFRACTION
{
vec3 flatN = pane ? Nw : vec3(0.0, below ? -1.0 : 1.0, 0.0);
vec3 dN = worldDirToView(Nw - flatN * dot(Nw, flatN));
float thick = below ? 3.0 : min(max(distO - distW, 0.0), 7.0);
vec2 offs = dN.xy * (below ? 0.5 : 0.26) * thick / max(distW, 0.5)
* 0.5 * vec2(gbufferProjection[0][0], gbufferProjection[1][1]);
vec2 tuv = vUv + offs;
if (tuv.x > 0.001 && tuv.y > 0.001 && tuv.x < 0.999 && tuv.y < 0.999) {
float d1 = sceneDepth1uv(tuv);
float dist1 = d1 >= SKY_DEPTH ? 1e5 : length(screenToView(tuv, d1));
if (below || dist1 > distW) { ruv = tuv; distO = dist1; }
}
}
#endif
vec3 behind = textureLod(colortex0, ruv, 0.0).rgb;
float blurPx = clamp((max(distO - distW, 0.0) - 2.5) * 0.45, 0.0, 4.0);
if (!below && blurPx > 0.0) {
vec2 bt = viewTexel() * blurPx;
vec3 sum = behind * 2.0;
float parts = 2.0;
for (int k = 0; k < 4; k++) {
vec2 at = ruv + bt * vec2(k < 2 ? (k == 0 ? 1.0 : -1.0) : 0.0, k < 2 ? 0.0 : (k == 2 ? 1.0 : -1.0));
float zt = sceneDepth1uv(at);
if (zt >= SKY_DEPTH || length(screenToView(at, zt)) > distW) { sum += textureLod(colortex0, at, 0.0).rgb; parts += 1.0; }
}
behind = sum / parts;
}
vec4 sh = sampleShadowSimple(Pw + vec3(0.0, 0.05, 0.0));
float cs = cloudShadow(Pw, L);
if (maxOf(sh.rgb) > 0.005) sh.rgb *= distantShadow(Pv, Pw, L, worldDirToView(L), noise.z);
vec3 sunC = env.lightColor * SUN_STRENGTH * mix(1.9, 1.0, gDayFactor) * sh.rgb * cs;
float skyOcc = skyVisibility(skyL);
vec3 result;
if (!below) {
float muV = sqrt(max(1.0 - (1.0 - rd.y * rd.y) / (WATER_IOR * WATER_IOR), 0.0));
float muS = sqrt(max(1.0 - (1.0 - L.y * L.y) / (WATER_IOR * WATER_IOR), 0.0));
float dw = max(distO - distW, 0.0);
if (distO >= 0.9e5 && rd.y < 0.0) dw = mix(dw, 3.2 / max(-rd.y, 0.25), smoothstep(0.15, 0.55, stateFetch(STATE_VOID).r));
if (sheet) dw = min(dw, 0.9);
if (!pane) dw = min(dw, dw * mix(abs(rd.y) / max(muV, 0.2), 1.0, 0.72));
vec3 T = exp(-WATER_EXT * dw);
vec3 cSun = WATER_EXT * (1.0 + muV / max(muS, 0.2));
vec3 cAmb = WATER_EXT * (1.0 + muV * 1.6);
vec3 ambUp = shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)) * skyOcc;
vec3 inSun = scat * (sunC * PI * 0.97 * max(L.y, 0.0)) * (1.0 / (4.0 * PI)) * (1.0 - exp(-cSun * dw)) / cSun;
vec3 inAmb = scat * (ambUp * PI) * (1.0 / (4.0 * PI)) * (1.0 - exp(-cAmb * dw)) / cAmb;
vec3 own = (inSun * 1.6 + inAmb * 3.0 * gShadeTint) * (1.0 + LAKE_BODY * (1.0 - SEA_HERE) * gDayFactor * smoothstep(2.5, 9.0, dw));
own = mix(own, vec3(luminance(own)) * vec3(0.94, 1.0, 1.10), 0.34 * smoothstep(3.0, 14.0, dw));
{
vec2 toSun = normalize(L.xz + vec2(1e-4)), look = normalize(rd.xz + vec2(1e-4));
float against = pow(saturate(dot(look, toSun)), 3.0) * (1.0 - smoothstep(0.35, 0.85, L.y));
float lean = smoothstep(0.06, 0.34, dot(Nw.xz, -toSun));
own += scat / WATER_EXT * sunC * (lean * against * 0.50 * (upright ? 0.0 : 1.0));
}
if (pane) own = tankWater(Pw, rd, dw, L, env.lightColor * PI * mix(2.4, 1.0, gDayFactor), env.ambient.c0 * (0.282095 * skyOcc) * gShadeTint, scat * 1.35, noise.y, T);
vec3 volume = behind * T + own;
if (sheet) {
float veil = fallingVeil(fallingCoord(Pw, Nw), gTime);
float rope = smoothstep(0.40, 0.72, veil) * 0.62 + 0.10;
vec3 lit = vec3(0.80, 0.92, 0.97) * (sunC * (0.22 + 0.20 * abs(dot(L, Nw))) + ambUp * 0.62
+ blockLightAt(blockL, Pw, Nw) / (1.0 + 8.0 * stateFetch(STATE_EXPOSURE).r * blockL * 0.2) * 0.5);
volume = mix(volume, lit, rope);
}
float sigma = rough;
vec2 vh = V.xz / max(length(V.xz), 1e-4);
bool falling = upright || Nw.y < 0.40;
vec3 sN = falling ? Nw : Nw / Nw.y;
vec3 fT = normalize(cross(Nw, abs(Nw.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
vec3 fB = cross(Nw, fT);
if (sheet) sigma = max(sigma, 0.10);
float nightSea = (1.0 - gDayFactor) * (1.0 - rainStrength);
if (!upright) sigma = max(sigma, 0.026 * nightSea);
#if REFLECTION_QUALITY >= 3
int TAPS = sigma < 0.018 ? 3 : (sigma < 0.05 ? 4 : 5);
if (nightSea > 0.5) TAPS = 6;
#else
int TAPS = sigma < 0.018 ? 1 : (sigma < 0.05 ? 2 : 3);
#endif
vec3 reflSum = vec3(0.0);
float fSum = 0.0, lampSum = 0.0;
#ifdef TRACED_MIRROR
vec4 blocks = vec4(0.0);
if (skyOcc > 0.02) {
vec3 Rm = reflect(rd, pane ? Nw : normalize(Nw + vec3(noise.x - 0.5, 0.0, noise.y - 0.5) * (0.06 + sigma)));
if (!pane && Rm.y < 0.02) { Rm.y = 0.02; Rm = normalize(Rm); }
blocks = tracedMirror(Pw + (pane ? Nw * 1.2 : vec3(0.0, 0.17, 0.0)), Rm);
blocks.rgb *= min(1.0, 1.2 * pow(8000.0, gDayFactor) / max(maxOf(blocks.rgb) * max(stateFetch(STATE_EXPOSURE).r, 0.25), 1e-4));
}
#endif
float wSum = 0.0;
vec3 ambHere = stateEnvSH().c0 * 0.282095;
for (int k = 0; k < TAPS; k++) {
float g1 = gaussQuantile(clamp((float(k) + noise.x) / float(TAPS), 0.03, 0.97));
float g2 = gaussQuantile(clamp(fract(noise.y + float(k) * 0.618034), 0.03, 0.97));
vec3 n = normalize(sN + (falling ? fT * g1 + fB * g2 : vec3(vh.x * g1 - vh.y * g2, 0.0, vh.y * g1 + vh.x * g2)) * sigma);
float nv = dot(n, V);
if (nv < 0.02) { n = normalize(n + V * (0.02 - nv)); nv = 0.02; }
float vis = nv / max(falling ? dot(n, Nw) : n.y, 0.2);
float Fk = fresnelSchlick(nv, WATER_F0);
vec3 Rk = reflect(rd, n);
if (!pane && Rk.y < 0.015) { Rk.y = 0.015 + abs(Rk.y) * 0.4; Rk = normalize(Rk); }
vec3 ck = skyOcc <= 0.0 ? vec3(0.0) : reflectionMiss(Pv, Rk) * (skyOcc * (pane ? 0.35 : 1.0));
if (rainbowAmount() > 0.003) ck = throughRainbow(ck, Rk, 1e5, stateFetch(STATE_LIGHT) * skyOcc);
#ifdef TRACED_MIRROR
ck = mix(ck, blocks.rgb, blocks.a);
#endif
vec3 hit = traceScreen(Pv, worldDirToView(Rk), fract(noise.w + float(k) * 0.754878), SSR_STEPS);
#ifdef TRACED_MIRROR
float lampK = blocks.a * gMirrorLamp * (1.0 - gDayFactor);
#else
float lampK = 0.0;
#endif
if (hit.z > 0.0) {
vec4 seen = textureLod(colortex0, hit.xy, 0.0);
seen.rgb *= min(1.0, 2.2 * pow(4500.0, gDayFactor) / max(maxOf(seen.rgb) * max(stateFetch(STATE_EXPOSURE).r, 0.25), 1e-4));
#if defined VOLUMETRIC_AIR && defined VOLUMETRIC_FOG && !defined NO_SKY_WORLD
if (!pane) { vec4 between = litAirPath(Pw + cameraPosition, Rk, length(screenToView(hit.xy, textureLod(depthtex1, hit.xy, 0.0).r) - Pv), distW, ambHere); seen.rgb = seen.rgb * between.a + between.rgb; }
#endif
ck = mix(ck, seen.rgb, hit.z);
lampK = mix(lampK, saturate(1.0 - seen.a), hit.z);
}
ck *= 1.0 + NIGHT_MIRROR * lampK * (1.0 - gDayFactor);
reflSum += ck * (vis * Fk);
lampSum += luminance(ck) * lampK * (vis * Fk);
fSum += vis * Fk;
wSum += vis;
}
float F = fSum / max(wSum, 1e-5);
vec3 refl = reflSum / max(fSum, 1e-6);
float gild = LAKE_GOLD * (1.0 - smoothstep(0.14, 0.46, abs(gSunDir.y))) * (1.0 - rainStrength) * (1.0 - 0.65 * SEA_HERE) * (falling ? 0.0 : 1.0) * skyOcc;
F = mix(F, pow(F, 0.52), gild);
refl += blockLightAt(blockL, Pw, vec3(0.0, 1.0, 0.0)) * 0.03 * (1.0 - skyOcc);
float alpha = clamp(rough * 1.41, 0.012, 0.5);
float foot = distW * 2.0 * gbufferProjectionInverse[1][1] / viewHeight / max(NoV, 0.12), fine = pane ? 0.0 : 1.0 - smoothstep(0.012, 0.060, foot);
vec3 Ns = Nw;
if (fine > 0.0 && dot(reflect(rd, Nw), L) > 0.90) {
vec2 w = Pw.xz + cameraPositionFract.xz + vec2(cameraPositionInt.xz & 1023);
vec2 r = (noise2v(w * 6.1 + gTime * vec2(0.83, 0.47)) + noise2v(w * 6.7 - gTime * vec2(0.55, 0.91) + 7.0) - 1.0) * 0.105
+ (noise2v(w * 15.3 + gTime * vec2(-1.31, 0.94)) + noise2v(w * 17.1 + gTime * vec2(1.17, -1.53) + 31.0) - 1.0) * 0.085;
Ns = normalize(Nw + vec3(r.x, 0.0, r.y) * fine);
}
alpha = clamp(sqrt(alpha * alpha * mix(1.0, 0.25, fine) + sqr(0.045 * (1.0 - fine))), 0.012, 0.5);
vec3 spec = specularHighlight(Ns, V, L, vec3(WATER_F0), alpha, sunC * (cloudBeam(cs) / max(cs, 0.05)));
result = volume * (1.0 - F) + refl * F + spec;
float out_ = smoothstep(230.0, 560.0, distW) * (upright ? 0.0 : 1.0) * SEA_HERE * skyOcc;
#ifndef FAR_TERRAIN
if (!upright && distW > far * 0.45) out_ = max(out_, smoothstep(far * 0.45, far * 0.96, length(Pw.xz)) * seaBeyond(rd.xz / max(length(rd.xz), 1e-4)) * skyOcc);
#endif
if (out_ > 0.0) result = mix(result, farSea(rd, sunC, shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0))), out_);
unlit = 1.0 - saturate((1.0 - textureLod(colortex0, ruv, 0.0).a) * luminance(behind * T) * (1.0 - F)
/ max(luminance(result), 1e-7) * sqr(T.r / max(maxOf(T), 1e-4)));
unlit = min(unlit, 1.0 - saturate(lampSum / max(fSum, 1e-6) * F / max(luminance(result), 1e-7)));
if (touch.y > 0.0) {
vec3 ambF = shIrradiance(env.ambient, Nw) * skyOcc;
float nl = dot(Nw, L), soft = saturate((nl + 0.30) / 1.30);
vec3 lampF = blockLightAt(blockL, Pw, Nw);
lampF /= 1.0 + maxOf(lampF) * stateFetch(STATE_EXPOSURE).r * (1.0 / 8.0);
vec3 lit = vec3(0.76, 0.80, 0.82) * (sunC * mix(saturate(nl), soft, 0.5) + ambF + lampF + vec3(0.004) * MIN_LIGHT);
lit *= mix(vec3(0.20, 0.31, 0.38), vec3(1.0), smoothstep(0.05, 0.80, crease));
float cover = touch.y * mix(0.80, 0.97, touch.y);
result = mix(result, lit, cover);
unlit = mix(unlit, 1.0 - saturate(luminance(lampF) / max(luminance(sunC * soft + ambF + lampF), 1e-7)), cover);
}
} else {
float F = fresnelDielectric(NoV, 1.0 / WATER_IOR);
vec3 upLight = shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)) * skyOcc;
vec3 deep = scat / WATER_EXT * (upLight * 0.52 + sunC * max(L.y, 0.0) * 0.20);
vec3 Rw = reflect(rd, Nw);
vec3 hit = traceScreen(Pv, worldDirToView(Rw), noise.w, SSR_STEPS);
vec3 refl = deep;
if (hit.z > 0.0) {
float leg = length(screenToView(hit.xy, sceneDepth1uv(hit.xy)) - Pv);
vec3 Tl = exp(-WATER_EXT * leg);
refl = mix(deep, textureLod(colortex0, hit.xy, 0.0).rgb * Tl + deep * (1.0 - Tl), hit.z);
}
vec3 Rt = refract(rd, Nw, WATER_IOR), out_ = pane ? behind : vec3(0.0);
if (!pane && dot(Rt, Rt) > 0.5) {
if (Rt.y < 0.01) { Rt.y = 0.01; Rt = normalize(Rt); }
out_ = reflectionMiss(Pv, Rt) * mix(0.35, 1.0, skyOcc);
#ifdef TRACED_MIRROR
vec4 blocks = tracedMirror(Pw + vec3(0.0, 0.17, 0.0), Rt);
out_ = mix(out_, blocks.rgb, blocks.a);
#endif
vec3 seen = traceScreen(Pv, worldDirToView(Rt), noise.z, SSR_STEPS);
if (seen.z > 0.0) out_ = mix(out_, textureLod(colortex0, seen.xy, 0.0).rgb, seen.z);
float disc = smoothstep(cos(radians(2.6)), cos(radians(0.9)), dot(Rt, L));
out_ += sunC * (disc * 46.0);
out_ *= 1.70;
}
result = mix(out_, refl, F);
if (touch.y > 0.0) result = mix(result, vec3(0.70, 0.78, 0.80) * (sunC * max(L.y, 0.0) * 0.30 + upLight * 0.45), 0.80 * touch.y);
}
#if defined GLOWING_SEA && !defined NO_SKY_WORLD
float stirred = max(touch.x, touch.y * 0.85);
float dark = inOcean * (1.0 - smoothstep(-0.15, -0.05, gSunDir.y));
if (dark > 0.01 && stirred > 0.03) {
vec2 q = waterCoord(Pw);
float s1 = noise2(q * 11.0 + vec2(gTime * 0.9, 3.0)), s2 = noise2(q * 23.0 - vec2(5.0, gTime * 1.3));
float sparks = pow4(saturate(s1 * 0.6 + s2 * 0.55)) * 2.6;
float k = smoothstep(0.03, 1.15, stirred);
vec3 glow = mix(vec3(0.008, 0.20, 1.0), vec3(0.02, 0.46, 1.0), k) * k * (0.09 + 1.35 * sparks);
glow *= dark * 1.05 / max(stateFetch(STATE_EXPOSURE).r, 0.25);
unlit = min(unlit, 1.0 - saturate(luminance(glow) / max(luminance(result + glow), 1e-7)));
result += glow;
}
#endif
color = any(isnan(result)) || any(isinf(result)) ? behind : result;
}
#if REFLECTION_QUALITY > 0
else {
float depth = sceneDepth0(px);
if (depth < SKY_DEPTH && sceneDepth1(px) - depth < 1e-7) {
bool held = depth < 0.56;
vec4 t3 = texelFetch(colortex3, px, 0);
float smoothness = t3.r;
if (smoothness > 0.45) {
vec4 t1 = texelFetch(colortex1, px, 0);
vec3 N = decodeNormal(t1.rg);
vec2 lm = unpack2x8(t1.a);
vec3 Pv = screenToView(vUv, depth);
vec3 V = -rd;
bool metal = t3.g >= 0.9;
float alpha = roughnessFromSmoothness(smoothness);
vec3 Nr = normalize(N + (noise.xyz - 0.5) * alpha * 1.6);
vec3 Rw = reflect(rd, Nr);
vec3 Ng = decodeNormal(unpack2x8(t1.b));
if (dot(Rw, Ng) < 0.02) Rw = normalize(Rw + Ng * (0.02 - dot(Rw, Ng)));
float skyOcc = skyVisibility(lm.y);
vec3 room = blockLightAt(lm.x, viewToPlayer(Pv), N);
room = room / (1.0 + maxOf(room) * stateFetch(STATE_EXPOSURE).r * (1.0 / 8.0)) * 0.30 + vec3(0.0010, 0.0012, 0.0016) * MIN_LIGHT;
vec3 refl = held ? heldMirror(Rw, env, L) * skyOcc + room * (1.0 - skyOcc) : reflectionColor(Pv + worldDirToView(Ng) * 0.02, Rw, skyOcc, room, noise.w, SSR_STEPS);
float NoV = max(dot(N, V), 0.0);
float gloss = smoothstep(0.42, 0.78, smoothness), lampOwn = luminance(color) * (1.0 - unlit), Fr;
if (metal) {
vec3 alb = srgbToLinear(texelFetch(colortex2, px, 0).rgb);
color += refl * fresnelSchlick3(NoV, alb) * gloss * 0.78;
Fr = luminance(alb) * gloss * 0.78;
} else {
float F = fresnelSchlick(NoV, max(t3.g, 0.02));
color = color * (1.0 - F * gloss) + refl * F * gloss;
Fr = F * gloss;
}
unlit = 1.0 - saturate((lampOwn + luminance(refl) * gReflLamp * Fr) / max(luminance(color), 1e-7));
}
}
}
#endif
#ifdef SHORE_ON
if (isEyeInWater == 0) {
float dEnd = sceneDepth0(px);
float tEnd = dEnd >= SKY_DEPTH ? 1e4 : (dEnd < 0.56 ? 0.0 : length(screenToView(vUv, dEnd)));
vec4 spray = wallSpray(rd, tEnd, env.lightColor * PI * ridgeShadow(vec3(0.0), L), shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)), gTime, noise.z);
color = color * (1.0 - spray.a) + spray.rgb;
}
#endif
vec4 over = texelFetch(colortex15, px, 0);
color = color * (1.0 - saturate(over.a)) + over.rgb;
if (any(isnan(color)) || any(isinf(color))) color = vec3(0.0);
sceneOut = vec4(clamp(color, vec3(0.0), vec3(4000.0)), unlit);
}

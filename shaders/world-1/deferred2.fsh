#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_DEFERRED2
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 cameraPosition;
uniform vec3 cameraPositionFract;
uniform vec3 previousCameraPosition;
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
const float PI = 3.14159265358979;
const float TAU = 6.28318530717959;
const float HALF_PI = 1.57079632679490;
#define saturate(x) clamp(x, 0.0, 1.0)
float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }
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
#define gameDepth0(p) texelFetch(depthtex0, p, 0).r
#define gameDepth0uv(u) textureLod(depthtex0, u, 0.0).r
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
const float SKY_DEPTH = 1.9;
#if defined VOXY
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProj;
#define farDepthTex0 vxDepthTexTrans
#define farProject vxProj
#else
uniform sampler2D dhDepthTex0;
uniform mat4 dhProjection;
#define farDepthTex0 dhDepthTex0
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
#define sceneDepth0uv(u) sceneDepth0(depthPixel(u))
#else
const float SKY_DEPTH = 1.0;
#define sceneDepth0(p) gameDepth0(p)
#define sceneDepth0uv(u) gameDepth0uv(u)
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
vec3 viewToPlayer(vec3 viewPos) { return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz; }
#ifndef VOXY_PATCH
vec3 toShadowFrame(vec3 p) {
return p;
}
#endif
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
const int STATE_ENV_SH = 0;
const int STATE_LIGHT = 4;
const int STATE_ZENITH = 6;
const int STATE_SKY_SH = 12;
const int STATE_VOID = 11;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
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
uniform sampler2D bluenoisetex;
#endif
vec4 blueNoise(vec2 fragCoord) {
vec4 n = texelFetch(bluenoisetex, ivec2(fragCoord) & 127, 0);
#ifdef TAA
n = fract(n + float(frameCounter % 64) * vec4(0.61803399, 0.75487767, 0.56984029, 0.41421356));
#endif
return n;
}
const float CLOUD_SEA = 63.0;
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
uniform sampler2DShadow shadowtex0HW;
uniform sampler2DShadow shadowtex1HW;
uniform sampler2D shadowcolor0;
uniform sampler2D shadowcolor1;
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
#define MAT_LEAVES 3
#define MAT_PLANT 4
#define MAT_VINE 7
#define MAT_STEM 10
bool matIsFoliage(int m) { return m >= MAT_LEAVES && m <= MAT_STEM; }
struct GBufferData {
vec3 albedo;
vec3 normal;
vec3 flatNormal;
float blockLight;
float skyLight;
float ao;
float smoothness;
float f0;
float emission;
int material;
int shade;
};
GBufferData decodeGBuffer(vec4 t1, vec4 t2, vec4 t3) {
GBufferData g;
g.normal = decodeNormal(t1.rg);
g.flatNormal = decodeNormal(unpack2x8(t1.b));
vec2 lm = unpack2x8(t1.a);
g.blockLight = lm.x;
g.skyLight = lm.y;
g.albedo = srgbToLinear(t2.rgb);
g.ao = t2.a;
g.smoothness = t3.r;
g.f0 = t3.g;
g.emission = t3.b;
int m = int(t3.a * 255.0);
g.material = m & 63;
g.shade = m >> 6;
return g;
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
#endif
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
#ifndef COVER_FALL
#define COVER_FALL 0.40
#endif
float skyVisibility(float skyLight) {
return exp2((skyLight - 1.0) * 15.0 * COVER_FALL) * smoothstep(0.0, 0.25, skyLight);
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
#define TRACER
#if defined TRACED_LIGHT && defined INDIRECT_LIGHT && AO_QUALITY > 0 && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define TRACED
#endif
#if defined TRACED && defined TRACER
uniform usampler3D voxelTex;
#if AO_QUALITY >= 3
#define TRACED_RAYS 3
#define TRACED_STEPS 88
#else
#define TRACED_RAYS 2
#define TRACED_STEPS 60
#endif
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
vec3 lightFromAfar(vec3 D, Around a, float open) {
vec3 L = D.y > 0.0 ? envSample(D) * gShadeTint : a.below;
if (D.y > 0.0) L *= mix(0.45, 1.0, smoothstep(0.02, 0.22, D.y));
return L * open;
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
vec3 tracedLight(vec3 p, vec3 D, Around a, float open) {
vec3 face, T;
uint v;
float t = walk(p, D, TRACED_STEPS, false, face, v, T);
vec3 lit = vec3(0.0);
if (gLeafAt >= 0.0) {
vec3 leaf = voxelLeafColor(gLeafKind), at = p + D * (gLeafAt + 0.4);
lit = leaf * (a.up * 0.40 + a.sun * sampleShadowSimple(at).rgb * (0.30 * cloudShadow(at, gLightDir)) * vec3(1.10, 1.0, 0.80)) * (1.0 - min(T.g, 1.0));
}
if (t < 0.0) return lit + T * lightFromAfar(D, a, open);
vec3 c = voxelLeafColor(v);
return lit + T * c * (voxelIsLeaf(v) ? a.up : lightOnFace(p + D * t + face * 0.08, face, a)) * (INDIRECT_STRENGTH / 1.75);
}
vec3 tracedFill(vec3 p, vec3 n, vec3 xi, float open) {
Around a = aroundNow();
vec3 t = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0))), b = cross(n, t);
vec3 from = p + n * 0.55, sum = vec3(0.0);
for (int r = 0; r < TRACED_RAYS; r++) {
vec2 u = fract(xi.xy + (float(r) + xi.z) * vec2(0.75487767, 0.56984029));
float ph = TAU * u.x, s = sqrt(u.y);
sum += tracedLight(from, normalize((t * cos(ph) + b * sin(ph)) * s + n * sqrt(max(1.0 - u.y, 0.0))), a, open);
}
return sum / float(TRACED_RAYS);
}
#endif
in vec2 vUv;
uniform sampler2D depthtex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex5;
uniform sampler2D colortex10;
/* RENDERTARGETS: 10 */
layout(location = 0) out vec4 aoOut;
#if AO_QUALITY == 1
#define AO_SLICES 2
#define AO_STEPS 4
#elif AO_QUALITY == 2
#define AO_SLICES 3
#define AO_STEPS 6
#else
#define AO_SLICES 4
#define AO_STEPS 9
#endif
const float AO_RADIUS = 2.2;
#ifdef INDIRECT_LIGHT
#if AO_QUALITY >= 3
#define GI_RAYS 5
#define GI_STEPS 15
#define GI_GROWTH 1.42
#else
#define GI_RAYS 2
#define GI_STEPS 12
#define GI_GROWTH 1.56
#endif
vec2 previousUv(vec3 viewPos, out float prevZ) {
vec3 p = viewToPlayer(viewPos) + (cameraPosition - previousCameraPosition);
vec4 v = gbufferPreviousModelView * vec4(p, 1.0);
prevZ = -v.z;
vec4 c = gbufferPreviousProjection * v;
return c.w > 0.0 ? c.xy / c.w * 0.5 + 0.5 : vec2(-1.0);
}
vec3 gatherIndirect(vec3 P, vec3 N, vec4 noise) {
float z = -P.z;
vec3 T = normalize(abs(N.y) < 0.9 ? cross(N, vec3(0.0, 1.0, 0.0)) : cross(N, vec3(1.0, 0.0, 0.0)));
vec3 B = cross(N, T);
float cap = 6.0 / max(stateFetch(STATE_EXPOSURE).r, 0.25);
vec3 sum = vec3(0.0);
for (int r = 0; r < GI_RAYS; r++) {
vec3 xi = fract(noise.xyz + float(r) * vec3(0.75487767, 0.56984029, 0.61803399));
float ph = TAU * xi.x;
float su = sqrt(xi.y);
vec3 D = normalize((T * cos(ph) + B * sin(ph)) * su + N * sqrt(max(1.0 - xi.y, 0.0)));
float first = 0.07 + 0.006 * z;
vec3 O = P + N * (0.015 + 0.004 * z);
float last = 0.0;
vec4 c0 = gbufferProjection * vec4(O, 1.0);
vec4 cd = gbufferProjection * vec4(D, 0.0);
vec2 jit = taaJitterNdc();
float grow = pow(GI_GROWTH, xi.z);
for (int i = 0; i < GI_STEPS; i++) {
float t = first * (grow - 0.75);
grow *= GI_GROWTH;
vec3 p = O + D * t;
if (p.z > -0.08) break;
vec4 c = c0 + cd * t;
vec3 sp = vec3((c.xy / c.w + jit) * 0.5 + 0.5, 0.0);
if (minOf(min(sp.xy, 1.0 - sp.xy)) < 0.0) break;
float d = sceneDepth0uv(sp.xy);
if (d >= SKY_DEPTH || d < 0.56) { last = t; continue; }
float behind = -p.z - linearDepth(d);
if (behind > 0.0 && behind < (t - last) * 1.3 + 0.25 + 0.01 * z) {
vec3 hn = normalize(mat3(gbufferModelView) * decodeNormal(texelFetch(colortex1, ivec2(sp.xy * viewSize()), 0).rg));
if (dot(hn, D) < 0.15) {
float pz;
vec2 puv = previousUv(screenToView(sp.xy, d), pz);
if (minOf(min(puv, 1.0 - puv)) > 0.0) {
vec3 c = textureLod(colortex5, puv, 0.0).rgb;
if (!any(isnan(c)) && !any(isinf(c))) sum += c * min(1.0, cap / max(maxOf(c), 1e-6));
}
}
break;
}
last = t;
}
}
return sum / float(GI_RAYS);
}
#endif
void main() {
aoOut = vec4(1.0, 0.0, 0.0, 0.0);
initGlobals();
#if AO_QUALITY > 0
ivec2 px = ivec2(gl_FragCoord.xy);
float depth = sceneDepth0(px);
if (depth >= SKY_DEPTH || depth < 0.56) return;
vec3 P = screenToView(vUv, depth);
vec4 t1 = texelFetch(colortex1, px, 0);
vec3 Nw = decodeNormal(t1.rg);
if (!matIsFoliage(int(texelFetch(colortex3, px, 0).a * 255.0) & 63)) Nw = normalize(mix(decodeNormal(unpack2x8(t1.b)), Nw, 0.25));
vec3 N = normalize(mat3(gbufferModelView) * Nw);
vec3 V = normalize(-P);
vec4 noise = blueNoise(gl_FragCoord.xy);
#ifdef INDIRECT_LIGHT
vec3 gi = vec3(0.0);
{
bool known = false;
vec3 before = vec3(0.0);
float pz;
vec2 puv = previousUv(P, pz);
if (minOf(min(puv, 1.0 - puv)) > 0.0) {
float hz = texelFetch(colortex5, ivec2(puv * viewSize()), 0).a;
vec4 h = textureLod(colortex10, puv, 0.0);
if (abs(hz - pz) < 0.06 * pz + 0.1 && !any(isnan(h)) && !any(isinf(h))) { known = true; before = h.gba; }
}
bool turn = (((px.x >> 3) + (px.y >> 3) + frameCounter) & 1) == 0;
if (known && !turn) gi = before;
else {
#ifdef TRACED
GBufferData g = decodeGBuffer(texelFetch(colortex1, px, 0), texelFetch(colortex2, px, 0), texelFetch(colortex3, px, 0));
vec3 pw = viewToPlayer(P), n = Nw;
if (g.material >= MAT_PLANT && g.material <= MAT_STEM && g.material != MAT_VINE) n = normalize(mix(Nw, vec3(0.0, 1.0, 0.0), 0.8));
else if (g.material == MAT_LEAVES || g.material == MAT_VINE) n = normalize(mix(Nw, vec3(0.0, 1.0, 0.0), 0.3));
float share = tracedShare(pw);
if (share < 1.0) {
gi = fillLight(getLightEnv(), n) * gShadeTint * skyVisibility(g.skyLight);
if (-P.z < 140.0) gi += gatherIndirect(P, N, noise.wzyx) * (INDIRECT_STRENGTH / AMBIENT_STRENGTH);
}
if (share > 0.0) gi = mix(gi, tracedFill(pw, n, noise.xyz, smoothstep(0.0, 0.22, g.skyLight)), share);
#else
gi = -P.z < 140.0 ? gatherIndirect(P, N, noise.wzyx) : vec3(0.0);
#endif
if (known) gi = mix(gi, before, 0.90);
}
}
aoOut = vec4(1.0, gi);
#endif
float pxPerUnit = 0.5 * viewHeight * gbufferProjection[1][1] / max(-P.z, 0.05);
float radiusPx = min(AO_RADIUS * pxPerUnit, 0.22 * viewHeight);
if (radiusPx < 2.5) return;
float radius = radiusPx / pxPerUnit;
vec2 texel = viewTexel();
float vis = 0.0;
for (int s = 0; s < AO_SLICES; s++) {
float phi = (float(s) + noise.x) / float(AO_SLICES) * PI;
vec2 omega = vec2(cos(phi), sin(phi));
vec3 dirV = vec3(omega, 0.0);
vec3 orthoDir = dirV - dot(dirV, V) * V;
vec3 axis = normalize(cross(dirV, V));
vec3 projN = N - axis * dot(N, axis);
float projLen = length(projN);
if (projLen < 1e-4) { vis += 1.0; continue; }
float cosN = clamp(dot(projN / projLen, V), -1.0, 1.0);
float n = (dot(orthoDir, projN) < 0.0 ? -1.0 : 1.0) * acos(cosN);
float hc[2];
for (int side = 0; side < 2; side++) {
float sgn = side == 0 ? -1.0 : 1.0;
float maxC = -1.0;
for (int j = 0; j < AO_STEPS; j++) {
float t = (float(j) + noise.y) / float(AO_STEPS);
t = t * t;
vec2 off = sgn * omega * max(t * radiusPx, 1.2 + float(j));
vec2 suv = vUv + off * texel;
if (suv.x < 0.0 || suv.y < 0.0 || suv.x > 1.0 || suv.y > 1.0) break;
float sd = sceneDepth0uv(suv);
if (sd < 0.56) continue;
vec3 S = screenToView(suv, sd);
vec3 d = S - P;
float len2 = dot(d, d);
float c = dot(d, V) * inversesqrt(len2 + 1e-6);
float fall = saturate(len2 / (radius * radius) * 1.5 - 0.5);
c = mix(c, -1.0, fall);
maxC = max(maxC, c);
}
hc[side] = maxC;
}
float h0 = -acos(clamp(hc[0], -1.0, 1.0));
float h1 = acos(clamp(hc[1], -1.0, 1.0));
h0 = n + max(h0 - n, -HALF_PI);
h1 = n + min(h1 - n, HALF_PI);
float sinN = sin(n);
float a0 = 0.25 * (cosN + 2.0 * h0 * sinN - cos(2.0 * h0 - n));
float a1 = 0.25 * (cosN + 2.0 * h1 * sinN - cos(2.0 * h1 - n));
vis += projLen * (a0 + a1);
}
vis = saturate(vis / float(AO_SLICES));
aoOut.r = pow(vis, AO_STRENGTH);
#endif
}

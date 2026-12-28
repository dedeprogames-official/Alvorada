#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define GB_TEXTURED
#define PROGRAM_GBUFFERS_TEXTURED_LIT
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
float pow4(float x) { x *= x; return x * x; }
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
float decodeWaterDist(float c) { return 0.05 * exp2(c * 20.0); }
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
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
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
const float ATLAS_SIZE = 1024.0;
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
struct SH1 { vec3 c0; vec3 c1; vec3 c2; vec3 c3; };
vec3 shIrradiance(SH1 sh, vec3 n) {
vec3 e = sh.c0 * 0.282095 + (sh.c1 * n.y + sh.c2 * n.z + sh.c3 * n.x) * (0.488603 * 2.0 / 3.0);
return max(e, vec3(0.0));
}
const int STATE_ENV_SH = 0;
const int STATE_LIGHT = 4;
const int STATE_SKY_SH = 12;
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
const float WATER_TEX_TILE = 16.000000;
const float WATER_TEX_PERIOD = 6.000000;
const float WATER_SLOPE_RANGE = 0.880000;
const float WATER_HEIGHT_RANGE= 0.372714;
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
vec3 waterNormal(WaterSurface w) {
return normalize(vec3(-w.slope.x, 1.0, -w.slope.y));
}
#define MAT_WATER 1
#define MAT_WATER_PANE 61
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
float voxelFade(vec3 c) {
vec3 d = min(c, vec3(VOX_SIZE) - c);
return saturate((minOf(d) - 2.0) / 10.0);
}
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
struct LightEnv {
vec3 lightDir;
vec3 lightColor;
SH1 ambient;
SH1 sky;
};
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
vec4 flameLight(float heat, bool blue) {
vec3 c = blue ? mix(mix(vec3(0.010, 0.11, 0.42), vec3(0.045, 0.50, 0.85), smoothstep(0.0, 0.45, heat)), vec3(0.50, 0.95, 1.00), smoothstep(0.45, 1.0, heat))
: mix(mix(vec3(0.72, 0.050, 0.004), vec3(1.00, 0.215, 0.014), smoothstep(0.0, 0.42, heat)), vec3(1.00, 0.50, 0.085), smoothstep(0.42, 1.0, heat));
return vec4(c, mix(0.05, 0.24, heat * heat * (1.6 - 0.6 * heat)));
}
#ifdef RIPPLES_ON
#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#endif
in vec2 vUv;
in vec2 vLight;
in vec4 vColor;
in vec3 vNormal;
in vec3 vPlayerPos;
flat in int vMaterial;
in vec2 vCorner;
uniform sampler2D depthtex1;
uniform sampler2D colortex8;
uniform sampler2D gtexture;
uniform float alphaTestRef;
/* RENDERTARGETS: 15 */
layout(location = 0) out vec4 sceneOut;
vec4 waterData;
vec4 waterAux;
vec4 particlePicture(out float soft, out float cover) {
cover = 1.0;
vec4 hard = texture(gtexture, vUv);
vec2 size = vec2(textureSize(gtexture, 0)), ux = dFdx(vUv) * size, uy = dFdy(vUv) * size, cx = dFdx(vCorner), cy = dFdy(vCorner);
vec2 ext = vec2(dot(vec2(ux.x, uy.x), vec2(cx.x, cy.x)), dot(vec2(ux.y, uy.y), vec2(cx.y, cy.y))) / max(vec2(dot(vec2(cx.x, cy.x), vec2(cx.x, cy.x)), dot(vec2(cx.y, cy.y), vec2(cx.y, cy.y))), vec2(1e-12));
vec2 a = vUv * size - vCorner * ext, lo = floor(min(a, a + ext) + 0.5), hi = floor(max(a, a + ext) + 0.5);
soft = minOf(hi - lo) > 6.5 && maxOf(hi - lo) < 64.5 ? (abs(hi.x - lo.x - 16.0) < 0.5 ? 2.0 : 1.0) : 0.0;
if (soft < 0.5) return hard;
cover = 0.0;
for (int k = 0; k < 36; k++) cover += texelFetch(gtexture, ivec2(lo + (hi - lo) * (vec2(k % 6, k / 6) + 0.5) / 6.0), 0).a / 36.0;
vec2 p = vUv * size - 0.5, i = floor(p), f = p - i, g = 1.0 - f;
vec2 w[4] = vec2[4](g * g * g / 6.0, (4.0 + 3.0 * f * f * f - 6.0 * f * f) / 6.0, (4.0 + 3.0 * g * g * g - 6.0 * g * g) / 6.0, f * f * f / 6.0);
vec4 sum = vec4(0.0);
for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) {
vec2 q = i + vec2(x - 1, y - 1);
if (any(lessThan(q, lo)) || any(greaterThanEqual(q, hi))) continue;
vec4 c = texelFetch(gtexture, ivec2(q), 0);
sum += vec4(c.rgb * c.a, c.a) * (w[x].x * w[y].y);
}
return vec4(sum.rgb / max(sum.a, 1e-4), sum.a);
}
void main() {
initGlobals();
float softened, cover;
vec4 tex = particlePicture(softened, cover);
vec3 N = normalize(vNormal);
float dist = length(vPlayerPos);
vec3 V = -vPlayerPos / max(dist, 1e-4);
if (vMaterial == MAT_WATER || vMaterial == MAT_WATER_PANE) {
if (!gl_FrontFacing) N = -N;
vec3 Nw = N;
float rough = 0.0;
float touch = 0.0;
if (abs(N.y) > 0.5) {
float pixelAngle = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
vec3 rest = vPlayerPos;
#ifdef SHORE_ON
gBroad = broadWater(rest.xz);
#endif
WaterSurface w = waterSurface(waterCoord(rest), gTime, dist, pixelAngle, abs(V.y));
float drops = rainStrength * (1.0 - snowStorm) * gWaterOpen;
if (drops > 0.01 && vLight.y > 0.85) {
float fadeR = 1.0 - smoothstep(24.0, 56.0, dist);
if (fadeR > 0.0) w.slope += waterRainRipples(waterCoord(vPlayerPos), gTime) * drops * fadeR;
}
Nw = waterNormal(w);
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
wide = length(dFdx(vPlayerPos)) / max(length(dFdx(vCorner)), 1e-6);
#if defined REAL_SMOKE && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && !defined WORLD_END
if (softened > 1.5 && wide > 0.45 && maxOf(tex.rgb) - minOf(tex.rgb) < 0.12) discard;
#endif
softened = min(softened, 1.0);
puff = softened * (1.0 - smoothstep(0.07, 0.18, maxOf(vColor.rgb) - minOf(vColor.rgb))) * (tex.a > 0.02 ? 1.0 - smoothstep(0.07, 0.18, maxOf(tex.rgb) - minOf(tex.rgb)) : 1.0) * max(smoothstep(0.10, 0.20, wide), smoothstep(0.03, 0.08, wide) * (1.0 - smoothstep(0.35, 0.55, maxOf(vColor.rgb)))) * float(isEyeInWater == 0);
gl_FragDepth = gl_FragCoord.z;
if (puff > 0.0) {
float back = texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).r;
vec4 water = texelFetch(colortex8, ivec2(gl_FragCoord.xy), 0);
if (water.b > 0.0 && water.a > 0.5) {
vec3 at = (gbufferModelView * vec4(vPlayerPos / max(length(vPlayerPos), 1e-4) * decodeWaterDist(water.b) * 0.995, 1.0)).xyz;
back = min(back, viewToScreen(at).z);
}
if (gl_FragCoord.z >= back) discard;
gl_FragDepth = back;
}
if (puff <= 0.0 && col.a < max(alphaTestRef, 0.004)) discard;
if (col.a > 0.9) {
waterData = vec4(0.0, 0.0, 0.0, 1.0);
waterAux = vec4(0.0, 0.0, 0.0, 1.0);
}
LightEnv env = getLightEnv();
vec3 albedo = srgbToLinear(col.rgb);
vec4 sh = sampleShadowSimple(vPlayerPos);
float cs = cloudShadow(vPlayerPos, env.lightDir);
float eye = max(stateFetch(STATE_EXPOSURE).r, 0.25);
vec3 lampP = blockLightAt(vLight.x, vPlayerPos, vec3(0.0));
lampP /= 1.0 + maxOf(lampP) * eye * (1.0 / 8.0);
lampP *= mix(1.0, 0.40, puff);
vec3 light = env.lightColor * sh.rgb * cs * 0.55 * skyVisibility(vLight.y)
+ shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)) * skyVisibility(vLight.y)
+ lampP
+ vec3(0.004) * MIN_LIGHT;
light = max(light, shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)) * 1.4 * skyVisibility(vLight.y));
float glow = smoothstep(0.93, 1.0, vLight.x) * smoothstep(0.35, 0.9, maxOf(col.rgb)) * (1.0 - puff);
float alphaP = col.a * (isEyeInWater == 1 ? 0.17 * smoothstep(1.2, 5.0, length(vPlayerPos)) : 1.0);
if (glow > 0.0 && softened > 0.5 && col.r > col.b * 1.6 && col.r > col.g) {
vec2 q = vec2(vCorner.x * 2.0 - 1.0, 1.0 - 2.0 * vCorner.y);
q.x += 0.10 * sin(gTime * 11.0 + vPlayerPos.y * 9.0) * (q.y + 0.6);
float in_ = saturate(1.0 - sqr(q.x / mix(0.40, 0.10, saturate(q.y * 0.5 + 0.5))) - sqr((q.y + 0.15) / 0.80));
vec4 hot = flameLight(sqrt(in_), false);
albedo = mix(albedo, hot.rgb, glow);
alphaP = mix(alphaP, smoothstep(0.0, 0.55, in_) * vColor.a, glow);
glow *= 0.25 + 1.6 * hot.a;
}
float blue = smoothstep(0.10, 0.34, col.b - max(col.r, col.g * 0.94)) * (1.0 - glow);
albedo = mix(albedo, vec3(0.42, 0.48, 0.53), blue);
alphaP *= (1.0 - 0.89 * blue) * (1.0 - blue * snowStorm);
if (puff > 0.0) {
vec3 w = vPlayerPos + cameraPosition;
w.y -= gTime * 0.30;
float folds = noise2(w.xz * 1.9 + w.y * vec2(1.7, -1.3)) * 0.50 + noise2(w.xz * 4.7 + w.y * vec2(-4.1, 4.7) + 17.0) * 0.32 + noise2(w.xz * 11.0 + w.y * vec2(9.7, 11.3) + 5.0) * 0.18;
float r = length(vCorner * 2.0 - 1.0) / mix(0.55, 1.0, smoothstep(0.0, 0.45, cover)), ball = sqr(saturate(1.0 - r * r)), big = smoothstep(0.16, 0.60, wide);
float a = ball * mix(1.0, smoothstep(0.16, 0.74, folds) * 1.35, big) * smoothstep(0.0, 0.22, cover) * vColor.a;
float back = texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).r, gap = (back >= 1.0 ? 1e4 : linearDepth(back)) - linearDepth(gl_FragCoord.z);
a *= mix(0.55, 0.36, big) * smoothstep(0.0, 0.40 * wide + 0.02, gap) * smoothstep(0.25, 1.1, dist);
alphaP = mix(alphaP, a, puff);
albedo = mix(albedo, vec3(luminance(srgbToLinear(vColor.rgb))) * vec3(0.94, 0.98, 1.05) * 0.46 + 0.012, puff);
light += env.lightColor * sh.rgb * cs * skyVisibility(vLight.y) * (puff * 0.8 * pow4(saturate(dot(-V, env.lightDir))));
}
if (isEyeInWater == 1) glow *= 0.12;
sceneOut = vec4(albedo * (light + glow * min(5.0, 5.0 / eye)), alphaP);
}

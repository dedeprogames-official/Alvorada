#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define PROGRAM_PREPARE
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform float eyeAltitude;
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
const float INV_PI = 0.31830988618379;
#define saturate(x) clamp(x, 0.0, 1.0)
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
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
uniform sampler2D colortex4;
const float ATLAS_SIZE = 1024.0;
const vec4 REGION_TRANS = vec4( 0.0, 512.0, 256.0, 64.0);
const vec4 REGION_SKYA = vec4( 0.0, 576.0, 256.0, 192.0);
const vec4 REGION_SKYB = vec4(256.0, 576.0, 256.0, 192.0);
vec4 atlasSample(vec4 region, vec2 p) {
vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
const float ATM_RG = 6371.0;
const float ATM_RT = 6471.0;
const vec3 SUN_IRRADIANCE = vec3(1.0, 0.985, 0.965) * PI;
const vec3 MOON_IRRADIANCE = vec3(0.62, 0.76, 1.0) * PI * 0.012;
float phaseCS(float c, float g) {
float g2 = g * g;
return (3.0 / (8.0 * PI)) * ((1.0 - g2) * (1.0 + c * c)) / ((2.0 + g2) * pow(max(1.0 + g2 - 2.0 * g * c, 1e-5), 1.5));
}
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
float atmHorizonCos(float r) {
float s = ATM_RG / r;
return -sqrt(max(1.0 - s * s, 0.0));
}
vec2 atmTransParam(float r, float mu) {
float H = sqrt(ATM_RT * ATM_RT - ATM_RG * ATM_RG);
float rho = sqrt(max(r * r - ATM_RG * ATM_RG, 0.0));
float disc = r * r * (mu * mu - 1.0) + ATM_RT * ATM_RT;
float d = max(-r * mu + sqrt(max(disc, 0.0)), 0.0);
float dMin = ATM_RT - r;
float dMax = rho + H;
return vec2((d - dMin) / (dMax - dMin), rho / H);
}
vec3 atmLightTransmittance(float r, float mu) {
r = clamp(r, ATM_RG + 1e-4, ATM_RT - 1e-4);
float vis = smoothstep(-0.014, 0.014, mu - atmHorizonCos(r));
return atlasSample(REGION_TRANS, atmTransParam(r, mu)).rgb * vis;
}
vec2 atmSkyParam(vec3 dir, vec3 sunDir, float r) {
float horizonZenith = acos(atmHorizonCos(r));
float theta = acos(clamp(dir.y, -1.0, 1.0));
float rows = REGION_SKYA.w;
float lo = 0.5 / (rows - 1.0);
float v;
if (theta <= horizonZenith) {
float c = sqrt(saturate(1.0 - theta / horizonZenith));
v = mix(0.5 + lo, 1.0, c);
} else {
float c = sqrt(saturate((theta - horizonZenith) / (PI - horizonZenith)));
v = mix(0.5 - lo, 0.0, c);
}
vec2 dh = dir.xz;
vec2 sh = sunDir.xz;
float ld = length(dh);
float ls = length(sh);
float cosPhi = (ld > 1e-5 && ls > 1e-5) ? dot(dh, sh) / (ld * ls) : 1.0;
float u = acos(clamp(cosPhi, -1.0, 1.0)) / PI;
return vec2(u, v);
}
float atmCameraRadius() {
return ATM_RG + clamp((eyeAltitude - 63.0) * 0.001, 0.0005, 60.0);
}
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0
#endif
void atmSkySplit(vec3 dir, vec3 sunDir, out vec3 a, out vec3 b) {
vec2 p = atmSkyParam(dir, sunDir, atmCameraRadius());
a = atlasSample(REGION_SKYA, p).rgb;
b = atlasSample(REGION_SKYB, p).rgb;
}
struct SH1 { vec3 c0; vec3 c1; vec3 c2; vec3 c3; };
void shAdd(inout SH1 sh, vec3 dir, vec3 L, float w) {
sh.c0 += L * (0.282095 * w);
sh.c1 += L * (0.488603 * dir.y * w);
sh.c2 += L * (0.488603 * dir.z * w);
sh.c3 += L * (0.488603 * dir.x * w);
}
vec3 shIrradiance(SH1 sh, vec3 n) {
vec3 e = sh.c0 * 0.282095 + (sh.c1 * n.y + sh.c2 * n.z + sh.c3 * n.x) * (0.488603 * 2.0 / 3.0);
return max(e, vec3(0.0));
}
SH1 shFromSky(vec3 sunDir) {
SH1 sh = SH1(vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
const int SQ = 6;
for (int i = 0; i < SQ; i++) {
for (int j = 0; j < SQ; j++) {
float u = (float(i) + 0.5) / float(SQ);
float v = (float(j) + 0.5) / float(SQ);
float cosT = 1.0 - 2.0 * u;
float sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
float phi = TAU * v;
vec3 d = vec3(sinT * cos(phi), cosT, sinT * sin(phi));
vec3 a, b;
atmSkySplit(d, sunDir, a, b);
vec3 L = a + b * phaseCS(dot(d, sunDir), 0.6);
shAdd(sh, d, L, 4.0 * PI / float(SQ * SQ));
}
}
return sh;
}
const float CLOUD_SEA = 63.0;
const float CLOUD_BASE_ALT = CLOUD_SEA + (CLOUD_ALTITUDE - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_TOP_ALT = CLOUD_BASE_ALT + CLOUD_THICKNESS * CLOUD_SCALE;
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
#define ALV_FLAT flat out
ALV_FLAT vec3 vClDir;
ALV_FLAT vec3 vClIrr;
ALV_FLAT float vClMoon;
ALV_FLAT vec3 vClSH0;
ALV_FLAT vec3 vClSH1;
ALV_FLAT vec3 vClSH2;
ALV_FLAT vec3 vClSH3;
ALV_FLAT vec3 vClGround;
void writeCloudLight() {
float altKm = (CLOUD_BASE_ALT + CLOUD_TOP_ALT) * 0.0005;
vec3 sunI = SUN_IRRADIANCE * atmLightTransmittance(ATM_RG + altKm, gSunDir.y);
vec3 moonI = MOON_IRRADIANCE * gMoonPhaseLit * atmLightTransmittance(ATM_RG + altKm, gMoonDir.y);
bool useMoon = luminance(moonI) > luminance(sunI);
vClDir = useMoon ? gMoonDir : gSunDir;
vClIrr = useMoon ? MOON_IRRADIANCE * gMoonPhaseLit : SUN_IRRADIANCE * mix(vec3(1.0), gLate, 0.75);
vClMoon = useMoon ? 1.0 : 0.0;
SH1 sh = shFromSky(gSunDir);
vClSH0 = sh.c0;
vClSH1 = sh.c1;
vClSH2 = sh.c2;
vClSH3 = sh.c3;
vec3 eG = SUN_IRRADIANCE * atmLightTransmittance(ATM_RG + 0.0005, gSunDir.y) * max(gSunDir.y, 0.0)
+ MOON_IRRADIANCE * gMoonPhaseLit * atmLightTransmittance(ATM_RG + 0.0005, gMoonDir.y) * max(gMoonDir.y, 0.0);
vClGround = (eG * INV_PI + shIrradiance(sh, vec3(0.0, 1.0, 0.0))) * 0.2;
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
void main() {
gl_Position = gl_ProjectionMatrix * (gl_ModelViewMatrix * gl_Vertex);
initGlobals();
writeCloudLight();
}

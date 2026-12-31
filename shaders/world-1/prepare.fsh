#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_PREPARE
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
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
vec3 eyePlace() { return vec3(((cameraPositionInt + 8192) & 16383) - 8192) + cameraPositionFract; }
uniform vec3 previousCameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform vec3 fogColor;
uniform float viewWidth;
uniform float viewHeight;
uniform float near;
uniform float far;
uniform float frameTime;
uniform float frameTimeCounter;
uniform float sunAngle;
uniform float rainStrength;
uniform float thunderStrength;
uniform float eyeAltitude;
uniform int frameCounter;
uniform int worldTime;
uniform int worldDay;
uniform int moonPhase;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;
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
uniform float inCrimson;
uniform float inWarped;
uniform float inSoul;
uniform float inBasalt;
#ifdef NO_SKY_WORLD
const float inCave = 0.0;
#else
uniform float inCave;
#endif
#define rainSeen (rainStrength * (1.0 - inCave))
const float PI = 3.14159265358979;
const float TAU = 6.28318530717959;
const float INV_PI = 0.31830988618379;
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
vec2 viewSize() { return vec2(viewWidth, viewHeight); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#ifdef FAR_TERRAIN
#if defined VOXY
uniform int vxRenderDistance;
float worldFar() { return max(float(vxRenderDistance) * 16.0, far); }
#else
uniform int dhRenderDistance;
float worldFar() { return max(float(dhRenderDistance), far); }
#endif
#else
float worldFar() { return far; }
#endif
vec3 viewDirToWorld(vec3 d) { return mat3(gbufferModelViewInverse) * d; }
#define ROUNDS(n) ((n) + min(frameCounter, 0))
#ifndef VOXY_PATCH
vec3 toShadowFrame(vec3 p) {
return p;
}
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
const vec3 STRIKE_COLOR = vec3(0.66, 0.77, 1.0);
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
const vec4 REGION_TRANS = vec4( 0.0, 512.0, 256.0, 64.0);
const vec4 REGION_MS = vec4(256.0, 512.0, 32.0, 32.0);
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
const vec4 REGION_SKYA = vec4( 0.0, 576.0, 256.0, 192.0);
const vec4 REGION_SKYB = vec4(256.0, 576.0, 256.0, 192.0);
bool inRegion(vec2 fragCoord, vec4 region) {
return all(greaterThanEqual(fragCoord, region.xy)) && all(lessThan(fragCoord, region.xy + region.zw));
}
vec4 atlasSample(vec4 region, vec2 p) {
vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
vec2 regionParam(vec2 fragCoord, vec4 region) {
return saturate((fragCoord - region.xy - 0.5) / (region.zw - 1.0));
}
const float ATM_RG = 6371.0;
const float ATM_RT = 6471.0;
const vec3 ATM_RAYLEIGH = vec3(5.802e-3, 13.558e-3, 33.1e-3);
#define ATM_MIE_EXT0 (max(3.912 / gAirVis.x - 0.01356, 0.012) * ATMOSPHERE_HAZE)
#define ATM_MIE_SCA (ATM_MIE_EXT0 * gAirVis.z)
#define ATM_MIE_ABS (ATM_MIE_EXT0 * (1.0 - gAirVis.z))
const vec3 ATM_OZONE = vec3(0.650e-3, 1.881e-3, 0.085e-3);
const float ATM_HR = 8.0;
const float ATM_HM = 1.2;
const vec3 ATM_GROUND_ALBEDO = vec3(0.25, 0.23, 0.16);
const float ATM_MIE_G = 0.78;
const vec3 SUN_IRRADIANCE = vec3(1.0, 0.985, 0.965) * PI;
const vec3 MOON_IRRADIANCE = vec3(0.62, 0.76, 1.0) * PI * 0.012;
vec3 atmScatteringR(float h) { return ATM_RAYLEIGH * exp(-max(h, 0.0) / ATM_HR); }
float atmScatteringM(float h) { return ATM_MIE_SCA * exp(-max(h, 0.0) / ATM_HM); }
vec3 atmExtinction(float h) {
h = max(h, 0.0);
float dR = exp(-h / ATM_HR);
float dM = exp(-h / ATM_HM);
float dO = max(0.0, 1.0 - abs(h - 25.0) / 15.0);
return ATM_RAYLEIGH * dR + (ATM_MIE_SCA + ATM_MIE_ABS) * dM + ATM_OZONE * dO;
}
float phaseRayleigh(float c) { return (3.0 / (16.0 * PI)) * (1.0 + c * c); }
float phaseHG(float c, float g) {
float g2 = g * g;
return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * c, 1e-5), 1.5));
}
float phaseCS(float c, float g) {
float g2 = g * g;
return (3.0 / (8.0 * PI)) * ((1.0 - g2) * (1.0 + c * c)) / ((2.0 + g2) * pow(max(1.0 + g2 - 2.0 * g * c, 1e-5), 1.5));
}
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
float phaseSkyMie(float c) {
float high = smoothstep(0.13, 0.42, gSunDir.y);
float p = phaseCS(c, mix(SKY_GLOW_G, 0.88, high)) * mix(0.215, 0.070, high) + phaseHG(c, 0.965) * mix(0.050, 0.150, high);
return p / (1.0 + p * (1.0 / 20.0));
}
vec2 atmRaySphere(float r, float mu, float R) {
float disc = r * r * (mu * mu - 1.0) + R * R;
if (disc < 0.0) return vec2(-1.0);
float s = sqrt(disc);
return vec2(-r * mu - s, -r * mu + s);
}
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
void atmTransFromParam(vec2 p, out float r, out float mu) {
float H = sqrt(ATM_RT * ATM_RT - ATM_RG * ATM_RG);
float rho = H * p.y;
r = sqrt(rho * rho + ATM_RG * ATM_RG);
float dMin = ATM_RT - r;
float dMax = rho + H;
float d = dMin + p.x * (dMax - dMin);
mu = d <= 0.0 ? 1.0 : (H * H - rho * rho - d * d) / (2.0 * r * d);
mu = clamp(mu, -1.0, 1.0);
}
vec3 atmComputeTransmittance(float r, float mu) {
float dTop = atmRaySphere(r, mu, ATM_RT).y;
const int N = 48;
float dt = dTop / float(N);
vec3 od = vec3(0.0);
for (int i = 0; i < N; i++) {
float t = (float(i) + 0.5) * dt;
float ri = sqrt(t * t + 2.0 * r * mu * t + r * r);
od += atmExtinction(ri - ATM_RG);
}
return exp(-od * dt);
}
vec3 atmLightTransmittance(float r, float mu) {
r = clamp(r, ATM_RG + 1e-4, ATM_RT - 1e-4);
float vis = smoothstep(-0.014, 0.014, mu - atmHorizonCos(r));
return atlasSample(REGION_TRANS, atmTransParam(r, mu)).rgb * vis;
}
vec3 atmMultiScatter(float h, float muS) {
vec2 p = vec2(muS * 0.5 + 0.5, saturate(h / (ATM_RT - ATM_RG)));
return atlasSample(REGION_MS, p).rgb;
}
vec3 atmComputeMultiScatter(vec2 p) {
float muS = p.x * 2.0 - 1.0;
float r = ATM_RG + clamp(p.y * (ATM_RT - ATM_RG), 0.005, ATM_RT - ATM_RG - 0.005);
vec3 sunDir = vec3(sqrt(max(1.0 - muS * muS, 0.0)), muS, 0.0);
const int SQ = 8;
const int STEPS = 20;
vec3 lumTotal = vec3(0.0);
vec3 fmsTotal = vec3(0.0);
for (int i = 0; i < SQ; i++) {
for (int j = 0; j < SQ; j++) {
float u = (float(i) + 0.5) / float(SQ);
float v = (float(j) + 0.5) / float(SQ);
float cosT = 1.0 - 2.0 * u;
float sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
float phi = TAU * v;
vec3 dir = vec3(sinT * cos(phi), cosT, sinT * sin(phi));
float mu = dir.y;
float nu = dot(dir, sunDir);
vec2 tg = atmRaySphere(r, mu, ATM_RG);
bool hitGround = tg.x > 0.0;
float tMax = hitGround ? tg.x : atmRaySphere(r, mu, ATM_RT).y;
float dt = tMax / float(STEPS);
vec3 T = vec3(1.0);
vec3 L = vec3(0.0);
vec3 F = vec3(0.0);
for (int k = 0; k < STEPS; k++) {
float t = (float(k) + 0.5) * dt;
float ri = sqrt(t * t + 2.0 * r * mu * t + r * r);
float hi = ri - ATM_RG;
float muSi = (r * muS + t * nu) / ri;
vec3 sca = atmScatteringR(hi) + vec3(atmScatteringM(hi));
vec3 ext = max(atmExtinction(hi), vec3(1e-9));
vec3 Tstep = exp(-ext * dt);
vec3 sunT = atmLightTransmittance(ri, muSi);
vec3 S = sca * sunT * (1.0 / (4.0 * PI));
L += T * (S - S * Tstep) / ext;
F += T * (sca - sca * Tstep) / ext;
T *= Tstep;
}
if (hitGround) {
float muSg = (r * muS + tMax * nu) / ATM_RG;
vec3 sunT = atmLightTransmittance(ATM_RG + 1e-3, muSg);
L += T * sunT * max(muSg, 0.0) * ATM_GROUND_ALBEDO * INV_PI;
}
lumTotal += L;
fmsTotal += F;
}
}
float inv = 1.0 / float(SQ * SQ);
return (lumTotal * inv) / (1.0 - fmsTotal * inv);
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
vec3 atmSkyDirFromParam(vec2 p, float r) {
float horizonZenith = acos(atmHorizonCos(r));
float rows = REGION_SKYA.w;
float lo = 0.5 / (rows - 1.0);
float theta;
if (p.y >= 0.5) {
float c = saturate((p.y - (0.5 + lo)) / (0.5 - lo));
theta = horizonZenith * (1.0 - c * c);
} else {
float c = saturate(((0.5 - lo) - p.y) / (0.5 - lo));
theta = horizonZenith + (PI - horizonZenith) * c * c;
}
float phi = p.x * PI;
float st = sin(theta);
return vec3(st * cos(phi), cos(theta), st * sin(phi));
}
vec3 atmSkyGain(float muS) {
float dip = clamp(-muS, 0.0, 0.15);
vec3 blueHour = mix(vec3(1.0), vec3(0.58, 0.92, 1.22), smoothstep(0.015, 0.10, dip));
return SKY_BRIGHTNESS * exp(30.0 * dip) * blueHour;
}
void atmComputeSkyView(float r, vec3 dir, float muS, float moonScale, out vec3 skyA, out vec3 skyB) {
vec3 eSun = SUN_IRRADIANCE * atmSkyGain(muS);
vec3 sunLocal = vec3(sqrt(max(1.0 - muS * muS, 0.0)), muS, 0.0);
float mu = dir.y;
float nu = dot(dir, sunLocal);
vec2 tg = atmRaySphere(r, mu, ATM_RG);
bool hitGround = tg.x > 0.0;
float tMax = hitGround ? tg.x : atmRaySphere(r, mu, ATM_RT).y;
const int STEPS = 40;
vec3 T = vec3(1.0);
skyA = vec3(0.0);
skyB = vec3(0.0);
float pR = phaseRayleigh(nu);
float pMm = phaseCS(-nu, ATM_MIE_G);
vec3 eMoon = MOON_IRRADIANCE * moonScale;
for (int k = 0; k < STEPS; k++) {
float a0 = float(k) / float(STEPS);
float a1 = float(k + 1) / float(STEPS);
float t0 = tMax * a0 * a0;
float t1 = tMax * a1 * a1;
float t = mix(t0, t1, 0.5);
float dt = t1 - t0;
float ri = sqrt(t * t + 2.0 * r * mu * t + r * r);
float hi = ri - ATM_RG;
float muSi = (r * muS + t * nu) / ri;
vec3 scaR = atmScatteringR(hi);
float scaM = atmScatteringM(hi);
vec3 ext = max(atmExtinction(hi), vec3(1e-9));
vec3 Tstep = exp(-ext * dt);
vec3 sunT = atmLightTransmittance(ri, muSi);
vec3 moonT = atmLightTransmittance(ri, -muSi);
vec3 msS = atmMultiScatter(hi, muSi);
vec3 msM = atmMultiScatter(hi, -muSi);
vec3 scaAll = scaR + vec3(scaM);
vec3 SA = (scaR * pR * sunT + scaAll * msS) * eSun
+ (scaR * pR * moonT + scaM * pMm * moonT + scaAll * msM) * eMoon;
vec3 SB = scaM * sunT * eSun;
vec3 w = T * (1.0 - Tstep) / ext;
skyA += SA * w;
skyB += SB * w;
T *= Tstep;
}
if (hitGround) {
float muSg = (r * muS + tMax * nu) / ATM_RG;
vec3 eS = atmLightTransmittance(ATM_RG + 1e-3, muSg) * max(muSg, 0.0) * eSun;
vec3 eM = atmLightTransmittance(ATM_RG + 1e-3, -muSg) * max(-muSg, 0.0) * eMoon;
vec3 amb = (atmMultiScatter(0.0, muSg) * eSun + atmMultiScatter(0.0, -muSg) * eMoon) * PI;
skyA += T * ATM_GROUND_ALBEDO * INV_PI * (eS + eM + amb);
}
}
float atmCameraRadius() {
return ATM_RG + clamp((eyeAltitude - 63.0) * 0.001, 0.0005, 60.0);
}
const int STATE_ZENITH_IX = 6;
vec3 stateFetch(int i);
vec3 overcastSky(vec3 dir) {
float s = saturate(dir.y);
return stateFetch(STATE_ZENITH_IX) * ((1.0 + 2.0 * s) / 2.70);
}
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0
#endif
vec3 sunSide(float c, float up, float sunY) {
float s = (1.0 - smoothstep(0.34, 0.86, sunY)) * smoothstep(0.02, 0.20, sunY) * (1.0 - rainStrength) * up * SUN_SIDE;
vec3 noon = mix(vec3(1.0), vec3(0.88, 0.985, 1.13), smoothstep(0.40, 0.82, sunY) * (1.0 - rainStrength) * up * SUN_SIDE);
return noon * mix(vec3(1.0), mix(vec3(0.92, 0.99, 1.10), vec3(1.62, 1.40, 1.04), smoothstep(-0.15, 0.95, c)), s);
}
vec3 atmSky(vec3 dir, vec3 sunDir) {
vec2 p = atmSkyParam(dir, sunDir, atmCameraRadius());
vec3 a = atlasSample(REGION_SKYA, p).rgb * sunSide(dot(dir, sunDir), 1.0 - smoothstep(0.02, 0.42, dir.y), sunDir.y);
vec3 b = atlasSample(REGION_SKYB, p).rgb;
b *= mix(vec3(1.0), vec3(1.05, 1.00, 0.74), (1.0 - smoothstep(0.26, 0.78, sunDir.y)) * smoothstep(-0.05, 0.06, sunDir.y) * (1.0 - rainStrength));
vec3 sky = a + b * phaseSkyMie(dot(dir, sunDir));
sky *= mix(vec3(1.0), vec3(1.15, 1.00, 0.72), smoothstep(0.80, 0.988, dot(dir, sunDir)) * (1.0 - smoothstep(0.20, 0.66, sunDir.y)) * smoothstep(-0.05, 0.05, sunDir.y) * (1.0 - rainStrength));
{
float dusk = smoothstep(-0.22, -0.06, sunDir.y) * (1.0 - smoothstep(0.03, 0.17, sunDir.y)) * (1.0 - rainStrength);
if (dusk > 0.0) {
float toSun = 0.5 + 0.5 * dot(normalize(dir.xz + vec2(1e-4, 0.0)), normalize(sunDir.xz + vec2(1e-4, 0.0)));
float away = 1.0 - smoothstep(0.22, 0.66, toSun);
sky *= mix(vec3(1.0), mix(vec3(1.52, 1.10, 1.14), vec3(1.16, 1.00, 1.12), (1.0 - smoothstep(0.0, 0.07, dir.y))), dusk * away * (1.0 - smoothstep(0.14, 0.42, dir.y)));
sky *= mix(vec3(1.0), mix(vec3(4.30, 2.45, 1.10), vec3(2.10, 1.35, 0.85), smoothstep(0.86, 1.0, toSun)), dusk * exp(-max(dir.y, 0.0) * 5.0) * smoothstep(0.06, 0.74, toSun));
}
}
#ifndef NO_SKY_WORLD
if (rainStrength > 0.001) {
float covered = mix(mix(0.93, 0.55, smoothstep(0.02, 0.40, dir.y)), 1.0, thunderStrength);
sky = mix(sky, overcastSky(dir), rainStrength * covered * (1.0 - max(dryStorm, snowStorm) * 0.5));
}
#endif
return sky;
}
vec2 envParam(vec3 dir) { return encodeNormal(dir.xzy); }
vec3 envDirFromParam(vec2 p) { return decodeNormal(p).xzy; }
vec3 envSample(vec3 dir) { return atlasSample(REGION_ENV, envParam(dir)).rgb; }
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
SH1 shFromEnv(bool above) {
SH1 sh = SH1(vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
const int SQ = 12;
for (int i = 0; i < SQ; i++) {
for (int j = 0; j < SQ; j++) {
float u = (float(i) + 0.5) / float(SQ);
float v = (float(j) + 0.5) / float(SQ);
float cosT = 1.0 - 2.0 * u;
float sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
float phi = TAU * v;
vec3 d = vec3(sinT * cos(phi), cosT, sinT * sin(phi));
if (above && cosT < 0.0) continue;
shAdd(sh, d, envSample(d), 4.0 * PI / float(SQ * SQ));
}
}
return sh;
}
SH1 shFromEnv() { return shFromEnv(false); }
const int STATE_ENV_SH = 0;
const int STATE_LIGHT = 4;
const int STATE_HORIZON = 5;
const int STATE_ZENITH = 6;
const int STATE_RIDGE = 8;
const int STATE_SURF = 9;
const int STATE_SKY_SH = 12;
const int STATE_LENS = 16;
const int STATE_VOID = 11;
const int STATE_GLARE = 10;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
const int RIM_BINS = 128;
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
uniform sampler3D cloudBaseTex;
uniform sampler3D cloudDetailTex;
uniform sampler3D cloudBillowTex;
const float CLOUD_SEA = 63.0;
const float PLANET_RADIUS = 6371000.0;
const float CLOUD_BASE_ALT = CLOUD_SEA + (CLOUD_ALTITUDE - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_TOP_ALT = CLOUD_BASE_ALT + CLOUD_THICKNESS * CLOUD_SCALE;
const float CLOUD_LOW_BASE_ALT = CLOUD_SEA + (max(CLOUD_ALTITUDE - 75.0, 110.0) - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_LOW_TOP_ALT = CLOUD_SEA + (max(CLOUD_ALTITUDE - 5.0, 150.0) - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_LOW_SIZE = 0.30;
#ifdef CLOUD_LOW_LAYER
#define CLOUD_SHELL_BASE CLOUD_LOW_BASE_ALT
#else
#define CLOUD_SHELL_BASE CLOUD_BASE_ALT
#endif
const float CLOUD_LIFT = 520.0;
const float CLOUD_JITTER = 210.0;
const float VEIL_ALT = 3100.0;
const float CIRRUS_ALT = 7400.0;
const float CLOUD_MAX_DIST = 42000.0;
const float CLOUD_SIGMA = 0.068;
const vec3 CLOUD_WIND = vec3(1.0, 0.0, 0.34) * 3.5 * CLOUD_SPEED;
const vec3 CLOUD_LOW_WIND = vec3(0.80, 0.0, 0.62) * 1.9 * CLOUD_SPEED;
const vec3 CLOUD_ALTO_WIND = vec3(0.62, 0.0, 0.78) * 6.0 * CLOUD_SPEED;
#define CLOUD_CAM vec3(cameraPosition.x * CLOUD_SCALE, CLOUD_SEA + (cameraPosition.y - CLOUD_SEA) * CLOUD_SCALE, cameraPosition.z * CLOUD_SCALE)
struct Weather {
float cumulus;
float tall;
float cirrus;
float upper;
float wet;
float storm;
};
float weatherNoise(int cell, float f, float seed) {
float a = hash11(float(cell % 8192) * 1.3713 + seed);
float b = hash11(float((cell + 1) % 8192) * 1.3713 + seed);
return mix(a, b, f * f * (3.0 - 2.0 * f));
}
float skyKind(float u) {
return u < 0.34 ? mix(0.390, 0.430, u / 0.34) : (u < 0.80 ? mix(0.445, 0.500, (u - 0.34) / 0.46) : mix(0.520, 0.570, (u - 0.80) / 0.20));
}
float upperKind(float u) { return u < 0.26 ? 0.28 : (u < 0.70 ? mix(0.375, 0.430, (u - 0.26) / 0.44) : mix(0.445, 0.500, (u - 0.70) / 0.30)); }
float cloudGlow(Weather w) { return saturate(0.60 * saturate((w.cumulus - 0.40) / 0.16) + 0.55 * saturate((w.upper - 0.36) / 0.13)) * (1.0 - w.wet); }
Weather getWeather() {
Weather w;
float n0 = 0.460, n1 = 0.5, n3 = 0.55, n5 = 0.420;
#ifdef CLOUD_DYNAMIC_WEATHER
float tt = float(worldTime) / 12000.0;
int cell = worldDay * 2 + int(floor(tt));
float f = fract(tt);
n0 = mix(skyKind(hash11(float(cell % 8192) * 1.3713 + 11.0)), skyKind(hash11(float((cell + 1) % 8192) * 1.3713 + 11.0)), f * f * (3.0 - 2.0 * f));
n1 = weatherNoise(cell, f, 47.0);
n3 = weatherNoise(cell, f, 131.0);
n5 = mix(upperKind(hash11(float(cell % 8192) * 1.3713 + 211.0)), upperKind(hash11(float((cell + 1) % 8192) * 1.3713 + 211.0)), f * f * (3.0 - 2.0 * f));
#endif
w.cumulus = n0 + CLOUD_COVERAGE;
w.cumulus -= 0.075 * (1.0 - gDayFactor);
w.tall = 0.30 + n1 * 0.55 + 0.12 * smoothstep(0.42, 0.54, n0);
w.cirrus = 0.22 + 0.78 * smoothstep(0.10, 0.80, n3);
w.upper = n5 - 0.80 * max(n0 - 0.490, 0.0) + CLOUD_COVERAGE;
float late = (1.0 - smoothstep(0.30, 0.78, gSunDir.y)) * smoothstep(-0.32, -0.16, gSunDir.y);
w.upper = mix(w.upper, max(w.upper, 0.400 + 0.045 * n3), late);
w.cirrus = mix(w.cirrus, max(w.cirrus, 0.60 + 0.25 * n3), late);
w.wet = rainStrength;
w.storm = thunderStrength * rainStrength;
w.cumulus = mix(w.cumulus, mix(0.80, 0.90, w.storm), w.wet);
w.tall = mix(w.tall, 1.0, w.wet);
w.cirrus = mix(w.cirrus, 0.5, w.wet);
w.upper = mix(w.upper, 0.30, w.wet);
#ifndef CLOUD_ALTO_LAYER
w.upper = 0.0;
#endif
return w;
}
float cloudAltitude(vec3 p) {
return p.y + CLOUD_CAM.y + dot(p.xz, p.xz) / (2.0 * PLANET_RADIUS);
}
vec2 cloudWeatherMap(vec2 xz) {
vec2 q = xz / 5200.0;
float c = noise2(q) * 0.62 + noise2(q * 2.37 + 31.7) * 0.38;
float t = noise2(q * 0.71 + 113.0);
return vec2(c - 0.5, t);
}
float deckThin(Weather w) { return 0.26 + 0.08 * w.storm; }
float gCloudYoung = 0.0;
float gCloudFloor = 0.0;
float gCloudSag = 0.0;
float gCloudLow = 0.0;
#ifdef CLOUD_LOW_LAYER
float cloudShapeLow(vec3 p, float alt, Weather w, out float h, out vec3 wp, out float mass) {
gCloudLow = 1.0;
gCloudSag = 0.0;
wp = (p + CLOUD_CAM + CLOUD_LOW_WIND * gCloudTime) * (1.0 / CLOUD_LOW_SIZE) + vec3(7300.0, 0.0, -5100.0);
float lift = 42.0 * noise2(wp.xz / 9100.0 + 3.0);
h = (alt - CLOUD_LOW_BASE_ALT - lift) / (CLOUD_LOW_TOP_ALT - CLOUD_LOW_BASE_ALT);
wp.y = (alt - lift) * (1.0 / CLOUD_LOW_SIZE);
if (h <= 0.0 || h >= 1.0) return -1.0;
vec2 wm = cloudWeatherMap(wp.xz * 0.6 + 2900.0);
float coverage = saturate(w.cumulus - 0.11 + wm.x * 0.70 + (smoothstep(-0.12, 0.12, wm.x) - 0.5) * 0.10) * (1.0 - w.wet);
vec4 lumps = textureLod(cloudBaseTex, (wp * (1.0 / 2250.0)).xzy + vec3(0.61, 0.29, 0.0), 0.0);
vec2 q = wp.xz * (1.0 / 3900.0) + h * vec2(0.05, 0.02);
vec2 warp = (noise2v(q * 1.9 + 41.0) - 0.5) * 0.18 + (lumps.gb - vec2(0.44)) * 0.13;
vec4 c = textureLod(cloudBaseTex, vec3(q + warp, 0.57 + gCloudTime * 0.0006 * CLOUD_SPEED), 0.0);
float cells = c.g * 0.62 + c.r * 0.38;
float foot = (cells - 0.95 * (1.0 - coverage)) / 0.30 + 0.12;
gCloudYoung = 1.0 - smoothstep(0.10, 0.62, foot);
gCloudFloor = mix(0.05, 0.20, noise2(wp.xz * (1.0 / 2300.0) + 5.0)) * sqr(saturate(1.0 - foot * 1.1));
float over = max(h - gCloudFloor * 0.85, 0.0);
float swell = smoothstep(0.42, 0.78, noise2(wp.xz * (1.0 / 5200.0) + 77.0) + wm.y * 0.25);
float dome = pow(over, 1.25) * mix(3.4, 1.55, swell);
float turret = (lumps.r - 0.55) * mix(0.5, 1.0, swell) * smoothstep(0.03, 0.30, over) * (1.0 - gCloudYoung)
- gCloudYoung * 0.65 * smoothstep(0.06, 0.30, over);
float d = min(foot - dome + turret, foot + 0.12);
mass = mix(0.40, 1.10, smoothstep(0.10, 1.05, foot + (lumps.r - 0.55) * 0.9));
d -= smoothstep(0.70, 1.0, h) * 1.6;
float under = (h - gCloudFloor) * 6.0, k = max(0.34 - abs(d - under), 0.0);
return min(d, under) - k * k * (0.25 / 0.34);
}
#endif
float cloudShape(vec3 p, Weather w, out float h, out vec3 wp, out float mass) {
mass = 1.0;
gCloudYoung = 0.0;
float alt = cloudAltitude(p);
#ifdef CLOUD_LOW_LAYER
if (alt < CLOUD_LOW_TOP_ALT) return cloudShapeLow(p, alt, w, h, wp, mass);
#endif
gCloudLow = 0.0;
wp = p + CLOUD_CAM + CLOUD_WIND * gCloudTime;
float high = smoothstep(0.56, 0.72, noise2(wp.xz / 7900.0 + 97.0)) * (1.0 - w.wet);
float lift = mix(200.0 * smoothstep(0.30, 0.80, noise2(wp.xz / 6100.0 + 61.0)) * (1.0 - w.wet), CLOUD_LIFT, high);
lift += noise2(wp.xz / 1900.0 + 23.0) * CLOUD_JITTER * (1.0 - w.wet);
h = (alt - CLOUD_BASE_ALT - lift) / (CLOUD_TOP_ALT - CLOUD_BASE_ALT);
wp.y = alt - lift;
if (h <= 0.0 || h >= 1.0) return -1.0;
vec2 wm = cloudWeatherMap(wp.xz);
float coverage = saturate(w.cumulus + wm.x * 0.62 + (smoothstep(-0.16, 0.16, wm.x) - 0.5) * 0.11 - 0.62 * high * (1.0 - high));
coverage = coverage < 0.62 ? mix(coverage, 0.62, 0.08 * gDayFactor * (1.0 - w.wet)) : coverage;
float crowd = smoothstep(0.36, 0.62, coverage);
float tall = saturate(w.tall * 0.55 + wm.y * 0.75) * mix(0.30, 1.0, crowd) * (1.0 - 0.45 * high);
tall = saturate(tall * mix(0.45, 1.45, noise2(wp.xz / 2300.0 + 51.0)));
vec4 lumps = textureLod(cloudBaseTex, (wp * (1.0 / 2250.0)).xzy + vec3(0.37, 0.11, 0.0), 0.0);
vec2 q = wp.xz * (1.0 / 3900.0) + h * vec2(0.036, 0.012);
vec2 warp = (noise2v(q * 1.9 + 3.0) - 0.5) * 0.15 + (lumps.gb - vec2(0.44)) * 0.115 * (1.0 - w.wet);
vec4 c = textureLod(cloudBaseTex, vec3(q + warp, 0.31 + gCloudTime * 0.0004 * CLOUD_SPEED), 0.0);
float cells = c.g * 0.62 + c.r * 0.38;
float foot = (cells - 0.95 * (1.0 - coverage)) / 0.30 + 0.12;
foot -= 0.55 * sqr(max(foot - 0.75, 0.0)) / (0.35 + max(foot - 0.75, 0.0)) * (1.0 - w.wet);
gCloudYoung = 1.0 - smoothstep(0.10, 0.62, foot);
float sag = saturate((textureLod(cloudBaseTex, vec3(wp.xz * (1.0 / 2700.0) + warp * 1.4, 0.83), 0.0).b - 0.20) * 1.9);
sag *= sqr(saturate(foot * 1.5 + 0.1));
gCloudSag = sag;
vec2 kind = noise2v(wp.xz * (1.0 / 3700.0) + 29.0);
gCloudFloor = mix(0.10, 0.27, kind.x) * sqr(saturate(1.0 - foot * 1.15)) + mix(0.05, 0.17, kind.y) * (1.0 - sag)
+ 0.115 * smoothstep(0.15, 0.85, noise2(wp.xz * (1.0 / 1500.0) + warp * 3.0 + 7.0));
float over = max(h - gCloudFloor * 0.85, 0.0);
float dome = pow(over, mix(1.15, 1.6, crowd)) * mix(mix(3.6, 2.3, crowd), 1.05, tall);
float lump = lumps.r;
float turret = (lump - 0.55) * 1.1 * smoothstep(0.03, 0.30, over) * mix(1.0, 0.25, gCloudYoung) - gCloudYoung * 0.75 * smoothstep(0.06, 0.30, over);
float d = min(foot - dome + turret, foot + 0.12);
mass = mix(0.42, 1.25, smoothstep(0.10, 1.05, foot + (lump - 0.55) * 0.9));
d -= smoothstep(0.72, 1.0, h) * 1.6;
float under = (h - gCloudFloor) * 6.0, k = max(0.34 - abs(d - under), 0.0);
d = min(d, under) - k * k * (0.25 / 0.34);
if (w.wet > 0.0) {
float heavy = smoothstep(0.32, 0.70, cells + wm.x * 0.45 + w.storm * 0.16);
vec2 u = vec2(wp.x + 0.34 * wp.z, (wp.z - 0.34 * wp.x) * 1.45) * (1.0 / 2500.0);
u += (noise2v(u * 1.3 + 19.0) - 0.5) * 0.26;
float swell = saturate((textureLod(cloudBaseTex, vec3(u, 0.63), 0.0).g - 0.22) * 2.2);
float lobes = saturate((textureLod(cloudBaseTex, vec3(u * 2.1 + 0.31, 0.17), 0.0).b - 0.22) * 2.2);
float sag = (1.0 - sqr(1.0 - swell)) * 0.120 + (1.0 - sqr(1.0 - lobes)) * 0.055;
float bottom = 0.205 + (1.0 - heavy) * 0.13 - sag * mix(0.85, 1.15, w.storm);
float top = mix(0.50 + 0.12 * w.storm, 0.95, heavy) + (lump - 0.55) * 0.18;
float deck = min((h - bottom) * 7.0, (top - h) * 3.0);
deck = min(deck, 1.0);
float tear = smoothstep(0.40, 0.80, noise2(wp.xz * (1.0 / 8500.0) + 131.0) * 0.75 + wm.y * 0.35) * (1.0 - w.storm);
float open = tear * (1.0 - smoothstep(0.0, 0.30, heavy));
deck = deck * (1.0 - 0.75 * open) - 0.6 * open * open * open;
float deckMass = mix(deckThin(w), 1.0, heavy * heavy);
if (h < 0.15) {
vec3 sp = (wp + CLOUD_WIND * gCloudTime * 1.6) * (1.0 / 1500.0);
float shred = textureLod(cloudBaseTex, sp.xzy + vec3(0.13, 0.57, 0.0), 0.0).r;
float scud = min((shred - mix(0.80, 0.70, w.storm)) * 2.6, 0.42 - abs(h - 0.060) * 7.0);
if (scud > deck) {
deck = scud;
deckMass = 0.34;
}
}
mass = mix(1.0, deckMass, w.wet);
gCloudYoung *= 1.0 - w.wet;
d = mix(d, deck, w.wet);
}
return d;
}
float gCloudMass = 1.0;
float cloudErode(float d, vec3 p, float h, vec3 wp, float mass, Weather w, bool detail) {
float young = gCloudYoung, over = h - gCloudFloor * (1.0 - w.wet);
gCloudMass = mass;
if (d <= 0.0) return 0.0;
float rim = saturate(1.0 - d * 0.9);
if (detail) {
vec3 mp = wp * (1.0 / 1650.0) + vec3(0.0, -gCloudTime * 0.004 * CLOUD_SPEED, 0.0);
vec4 m = textureLod(cloudBaseTex, mp.xzy, 0.0);
float crease = 1.0 - saturate((m.b - 0.17) / 0.56);
d -= crease * crease * 0.62 * rim;
if (d <= 0.0) return 0.0;
vec3 dp = wp * (1.0 / 340.0) + vec3(0.0, -gCloudTime * 0.011 * CLOUD_SPEED, 0.0);
dp += (m.rgr - vec3(0.55, 0.45, 0.55)) * vec3(1.15, 0.45, -1.15) * mix(1.0, 0.45, saturate(over * 4.0));
vec4 e = textureLod(cloudDetailTex, dp.xzy, 0.0);
float fine = saturate((e.g * 0.7 + e.b * 0.3 - 0.16) / 0.56);
float er = mix(fine, 1.0 - fine, saturate(over * 5.0));
d -= er * er * (0.52 + 0.30 * young) * mix(1.0, 0.72, CLOUD_SOFTNESS) * saturate(1.0 - d * 1.25);
if (d <= 0.0) return 0.0;
float near = 1.0 - smoothstep(1200.0, 5200.0, length(p));
if (near > 0.0) {
vec4 u = textureLod(cloudDetailTex, dp.xzy * 3.37 + 0.41, 0.0);
float fluff = saturate((u.g * 0.6 + u.b * 0.4 - 0.14) / 0.60);
fluff = mix(fluff, 1.0 - fluff, saturate(over * 5.0));
d -= fluff * fluff * mix(0.36, 0.20, CLOUD_SOFTNESS) * near * saturate(1.0 - d * 1.8);
if (d <= 0.0) return 0.0;
}
} else {
d -= 0.25 * rim;
if (d <= 0.0) return 0.0;
}
float top = smoothstep(0.05, 0.45, over);
float edge = mix(1.0, 2.2, gCloudLow);
float firm = saturate(d * mix(3.4, 6.0, top) * edge), soft = saturate(d * mix(1.6, 2.3, top) * edge);
float dens = mix(firm, soft * soft * (3.0 - 2.0 * soft), CLOUD_SOFTNESS * mix(0.80, 0.50, top) * mix(1.0, 0.55, gCloudLow));
dens *= smoothstep(0.0, 0.03, h) * mix(0.42, 1.0, smoothstep(0.0, 0.20, over));
dens *= mix(1.0, 0.38, young);
return dens * mass * mix(1.0, 0.8, w.wet);
}
float cloudDensity(vec3 p, Weather w, bool detail) {
float h, mass;
vec3 wp;
float d = cloudShape(p, w, h, wp, mass);
return cloudErode(d, p, h, wp, mass, w, detail);
}
vec2 shellRoots(vec3 rd, float H) {
float a = dot(rd.xz, rd.xz) / (2.0 * PLANET_RADIUS);
float b = rd.y;
float c = CLOUD_CAM.y - H;
if (a < 1e-12) {
if (abs(b) < 1e-9) return vec2(1.0, -1.0);
float t = -c / b;
return b > 0.0 ? vec2(-1e20, t) : vec2(t, 1e20);
}
float disc = b * b - 4.0 * a * c;
if (disc < 0.0) return vec2(1.0, -1.0);
float s = sqrt(disc);
float q = -0.5 * (b + (b >= 0.0 ? s : -s));
float r0 = q / a;
float r1 = abs(q) > 1e-20 ? c / q : r0;
return vec2(min(r0, r1), max(r0, r1));
}
vec2 shellSegment(vec3 rd, float lo, float hi) {
vec2 rHi = shellRoots(rd, hi);
if (rHi.y < rHi.x) return vec2(1.0, -1.0);
vec2 rLo = shellRoots(rd, lo);
float t0 = max(rHi.x, 0.0);
float t1 = rHi.y;
if (rLo.y >= rLo.x) {
if (rLo.x > t0) t1 = min(t1, rLo.x);
else if (rLo.y > t0) t0 = rLo.y;
}
vec2 rG = shellRoots(rd, 62.0);
if (rG.y >= rG.x && rG.x > 0.0 && rG.x < t0) return vec2(1.0, -1.0);
return vec2(t0, t1);
}
struct CloudLight {
vec3 lightDir;
vec3 lightIrr;
float moonAmount;
SH1 skySH;
vec3 groundBounce;
};
float cloudPhase(float c, float k) {
return mix(phaseHG(c, -0.22 * k), phaseHG(c, 0.80 * k), 0.70) * 0.94 + phaseHG(c, 0.955 * k) * 0.06;
}
#if defined CLOUD_LOW_LAYER || defined CLOUD_OLD_CUMULUS
#define CLOUD_FAIR_DECK
#endif
#ifdef CLOUD_FAIR_DECK
float cloudLightDepth(vec3 p, vec3 L, Weather w, float dither, int steps) {
float od = 0.0;
float t = 0.0;
float stepLen = 26.0;
for (int i = 0; i < steps; i++) {
float s = stepLen * (1.0 + float(i) * 0.75);
float tc = t + s * (i == 0 ? 0.35 + 0.45 * dither : 0.5);
od += cloudDensity(p + L * tc, w, i < 2) * s;
t += s;
}
float sFar = stepLen * (4.0 + float(steps));
od += cloudDensity(p + L * (t + sFar * 0.5), w, false) * sFar * 0.75;
return od * CLOUD_SIGMA;
}
float cloudSkyDepth(vec3 p, Weather w) {
float h, mass, od = 0.0;
vec3 wp;
float l0 = cloudShape(p + vec3(0.0, 55.0, 0.0), w, h, wp, mass);
od += saturate(l0 * 1.3) * mass * 120.0;
float l1 = cloudShape(p + vec3(0.0, 235.0, 0.0), w, h, wp, mass);
od += saturate(l1 * 1.3) * mass * 330.0;
return od * CLOUD_SIGMA;
}
#endif
vec2 deckDepths(float h, float mass, Weather w, vec3 L) {
float heavy = sqrt(saturate((mass - deckThin(w)) / (1.0 - deckThin(w))));
float above = max(mix(0.50 + 0.12 * w.storm, 0.95, heavy) - h, 0.0) * (CLOUD_TOP_ALT - CLOUD_BASE_ALT) * mass * 0.8 * CLOUD_SIGMA;
return vec2(above / max(abs(L.y), 0.16), above * 0.85);
}
#ifndef CLOUD_MS_FADE
#define CLOUD_MS_FADE 0.50
#endif
#ifndef CLOUD_MS_KEEP
#define CLOUD_MS_KEEP 0.62
#endif
float cloudOctaves(float od, float cosTheta, float keep) {
float sum = 0.0;
float a = 1.0, b = 1.0, c = 1.0;
for (int i = 0; i < 7; i++) {
sum += b * cloudPhase(cosTheta, c) * exp(-od * a);
a *= CLOUD_MS_FADE;
b *= keep;
c *= 0.60;
}
return sum;
}
float cloudScatterIntegral(float od, float cosTheta) { return cloudOctaves(od, cosTheta, CLOUD_MS_KEEP); }
vec3 cloudAerialTransmittance(vec3 rd, float d) {
float h0 = max(CLOUD_CAM.y - CLOUD_SEA, 0.0) * 0.001;
float h1 = max(h0 + rd.y * d * 0.001, 0.0) + d * d * 1e-6 / (2.0 * ATM_RG);
float dk = d * 0.001;
float dh = h1 - h0;
float fR = abs(dh) < 1e-3 ? exp(-h0 / ATM_HR) : ATM_HR * (exp(-h0 / ATM_HR) - exp(-h1 / ATM_HR)) / dh;
float fM = abs(dh) < 1e-3 ? exp(-h0 / ATM_HM) : ATM_HM * (exp(-h0 / ATM_HM) - exp(-h1 / ATM_HM)) / dh;
return exp(-(ATM_RAYLEIGH * fR + (ATM_MIE_SCA + ATM_MIE_ABS) * fM) * dk);
}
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
const float CU_THICK = CLOUD_TOP_ALT - CLOUD_BASE_ALT;
const float CU_LOW_ALT = CLOUD_BASE_ALT;
const float CU_LOW_DEEP = CU_THICK * 0.38;
const float CU_LOW_ROOF = CU_LOW_ALT + CU_LOW_DEEP;
const float CU_UP_ALT = CLOUD_SEA + (CLOUD_BASE_ALT - CLOUD_SEA) * 1.95;
const float CU_UP_DEEP = CU_THICK * 0.72;
const float CU_UP_ROOF = CU_UP_ALT + CU_UP_DEEP;
const float CU_LOW_SIZE = 0.72, CU_UP_SIZE = 1.45;
#if SUN_WINDOW > 0
float cuLane(vec2 r, float base, float deep, float wide) {
vec3 L = gSunDir;
float high = length(L.xz), flat_ = max(high, 0.05), slope = max(L.y, 0.05) / flat_, late = 1.0 - smoothstep(0.32, 0.72, L.y);
vec2 way = L.xz / max(high, 1e-4);
float u = dot(r, way), v = dot(r, vec2(-way.y, way.x)), from = max((base - CLOUD_CAM.y) / slope, 0.0), to = from + deep / slope;
float lane = exp(-sqr(v / (mix(400.0, 380.0, late) * wide + 0.036 * late * max(u, 0.0)))) * smoothstep(from * 0.55 - 300.0, from * 0.95, u) * (1.0 - smoothstep(to, to * 1.35 + 200.0, u));
return 0.01 * float(SUN_WINDOW) * mix(1.0, 1.7, late) * lane * gDayFactor * smoothstep(0.004, 0.05, high) * smoothstep(60.0, 420.0, base - CLOUD_CAM.y);
}
#endif
vec2 cuDriftLow() { return CLOUD_CAM.xz + CLOUD_WIND.xz * gCloudTime; }
vec2 cuDriftUp() { return CLOUD_CAM.xz + CLOUD_ALTO_WIND.xz * gCloudTime + vec2(41000.0, -27000.0); }
float cuMap(vec2 q, vec2 r, Weather w, bool up) {
float size = up ? CU_UP_SIZE : CU_LOW_SIZE, slow = gCloudTime * CLOUD_SPEED;
vec2 u = q / size;
float mass = noise2(u * (1.0 / 5200.0) + (up ? 3.7 : 61.3)) * 0.60 + noise2(u.yx * (1.0 / 2100.0) + vec2(17.0, -slow * 0.0011)) * 0.40;
vec2 warp = (noise2v(u * (1.0 / 1500.0) + 9.0) - 0.5) * 0.105;
vec4 a = textureLod(cloudBaseTex, vec3(u * (1.0 / 3900.0) + warp, (up ? 0.57 : 0.31) + slow * 0.00040), 0.0);
float f = mass * 0.40 + (a.g * 0.62 + a.r * 0.38) * 0.60;
float bar = up ? 0.510 - (w.upper - 0.375) * 0.80 : 0.492 - (w.cumulus - 0.40) * 0.62;
#if SUN_WINDOW > 0
bar += 0.62 * (up ? cuLane(r, CU_UP_ALT, CU_UP_DEEP, 1.5) : cuLane(r, CU_LOW_ALT, CU_LOW_DEEP, 0.9));
#endif
return (f - bar + CU_FULL) / CU_SLOPE;
}
float cuLoaf(float map, float h, float deep, vec3 q, float size) {
if (h <= 0.0 || h >= 1.0) return -1.0;
float h2 = h * h, top = min(exp(-0.55 * h), 1.0 - h2 * h2 * h), foot = 1.0 - sqr(sqr(1.0 - min(h * deep * (1.0 / 85.0), 1.0)));
float v = min(map, 1.0) - (1.0 - top * foot);
if (v < -0.42) return v;
vec4 l = textureLod(cloudBaseTex, (vec3(q.x, q.y - gCloudTime * CLOUD_SPEED * 0.8, q.z) * (1.0 / (2050.0 * size))).xzy + vec3(0.37, 0.11, 0.0), 0.0);
vec4 k = textureLod(cloudBaseTex, (vec3(q.z, q.y - gCloudTime * CLOUD_SPEED * 1.2, q.x) * (1.0 / (760.0 * size))).xzy + vec3(0.09, 0.53, 0.2), 0.0);
return v + ((l.r - 0.55) * CU_LUMP + (k.r - 0.55) * CU_KNOB) * mix(0.50, 1.0, smoothstep(0.02, 0.30, h));
}
float gCuCrease = 0.0;
float cuEaten(float v, vec3 q, float h, bool up, float px) {
float size = up ? 1.30 : 0.85;
float open = saturate(1.0 - v);
vec3 p = vec3(q.x, q.y - gCloudTime * CLOUD_SPEED * 1.6, q.z) / size;
p.xz -= 60.0 * h * h * normalize(CLOUD_WIND.xz + vec2(1e-4, 0.0));
vec4 n = textureLod(cloudBillowTex, p * (1.0 / 1150.0), 0.0);
vec3 keep = 1.0 - smoothstep(vec3(0.10), vec3(0.45), vec3(px / size) / vec3(230.0, 88.0, 40.0));
vec3 crease = mix(vec3(0.46), 1.0 - n.rgb, keep);
float rag = (1.0 - smoothstep(0.02, 0.30, h));
crease = mix(crease, mix(vec3(0.5), n.aaa, keep.y), 0.70 * rag);
float bite = crease.x * 0.60 * sqrt(open) + crease.y * 0.42 * open + crease.z * 0.24 * open * open;
gCuCrease = saturate(crease.x * 0.42 + crease.y * 0.36 + crease.z * 0.22);
if (keep.z > 0.02 && px < 9.0) {
float crumb = 0.5 - textureLod(cloudDetailTex, p * (1.0 / 95.0) + n.gbr * 0.35, 0.0).g;
bite += crumb * 0.34 * open;
gCuCrease = saturate(gCuCrease + crumb * 0.30);
}
return v - CU_BITE * bite * bite * mix(1.0, 1.25, rag);
}
float cuInward(vec3 q, vec3 r, vec3 D, float alt, Weather w, bool up, float dither, int taps) {
float base = up ? CU_UP_ALT : CU_LOW_ALT, deep = up ? CU_UP_DEEP : CU_LOW_DEEP, od = 0.0, a = 0.0, len = 26.0;
for (int i = 0; i < taps; i++) {
float s = a + len * (0.30 + 0.40 * dither), h = (alt + D.y * s - base) / deep;
if (h >= 1.0) break;
vec3 at = q + D * s;
float v = cuLoaf(cuMap(at.xz, r.xz + D.xz * s, w, up), h, deep, at, up ? CU_UP_SIZE : CU_LOW_SIZE) - 0.16;
od += saturate(v * CU_FIRM) * len;
a += len;
len *= 1.75;
}
return od * CLOUD_SIGMA * CU_REACH;
}
float cuUpperDepth(vec2 r, float alt, vec3 D, Weather w) {
if (w.upper <= 0.30 || alt > CU_UP_ALT) return 0.0;
r += D.xz * ((CU_UP_ALT + CU_UP_DEEP * 0.35 - alt) / max(D.y, 0.07));
vec3 q = vec3(r.x, 0.0, r.y) + vec3(cuDriftUp(), 0.0).xzy;
q.y = CU_UP_ALT + CU_UP_DEEP * 0.35;
return saturate((cuLoaf(cuMap(q.xz, r, w, true), 0.35, CU_UP_DEEP, q, CU_UP_SIZE) - 0.10) * CU_FIRM) * CU_UP_DEEP * 0.55 * CLOUD_SIGMA;
}
float cuGlow(float od, float cosTheta) {
return cloudPhase(cosTheta, 1.0) * exp(-od) + CU_KEEP * cloudPhase(cosTheta, 0.55) * exp(-od * 0.40) + CU_KEEP * CU_KEEP * cloudPhase(cosTheta, 0.25) * exp(-od * 0.14);
}
float gCloudPix = 0.0;
void marchStorey(bool up, vec3 rd, float cosTheta, CloudLight cl, Weather w, float dither, int steps, int lightSteps, float t0, float t1,
inout vec3 scatter, inout float T, inout float tMean, inout float tWeight) {
float base = up ? CU_UP_ALT : CU_LOW_ALT, deep = up ? CU_UP_DEEP : CU_LOW_DEEP, size = up ? CU_UP_SIZE : CU_LOW_SIZE;
float pix = gCloudPix > 0.0 ? gCloudPix : 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
float grow = pow((t1 + 500.0) / (t0 + 500.0), 1.0 / float(steps)) - 1.0, least = deep / float(steps) * (up ? 0.95 : 1.10);
vec2 drift = up ? cuDriftUp() : cuDriftLow();
vec3 cloudTint = mix(gShadeTint, vec3(1.0), 0.55 * gGolden);
vec3 ambUp = shIrradiance(cl.skySH, vec3(0.0, 1.0, 0.0)) * cloudTint;
vec3 ambSide = shIrradiance(cl.skySH, normalize(vec3(-rd.x, 0.25, -rd.z))) * cloudTint;
float noon = gDayFactor * (1.0 - gGolden);
vec3 skyFill = mix(vec3(1.0), CU_SKYFILL * vec3(0.93, 1.0, 1.10), noon);
int taps = clamp(lightSteps - 1, 3, 6);
float within = 1.0 - smoothstep(30.0, 220.0, max(base - CLOUD_CAM.y, CLOUD_CAM.y - base - deep));
float t = t0 + max((t0 + 500.0) * grow, least) * dither, rnd = dither;
vec3 J = vec3(0.0);
bool ask = true;
for (int i = 0; i < steps * 2; i++) {
if (t >= t1) break;
rnd = fract(rnd + 0.61803399);
float px = t * pix, stride = max((t + 500.0) * grow, least);
if (within > 0.0) stride = mix(stride, min(stride, 5.0 + 0.13 * t), within);
vec3 p = rd * t;
float alt = cloudAltitude(p), h = (alt - base) / deep;
vec3 q = vec3(p.x + drift.x, alt, p.z + drift.y);
float map = cuMap(q.xz, p.xz, w, up);
if (map <= -0.30) { t += max(stride, min((-map - 0.30) * 170.0 * size, stride * 2.5)) * (0.85 + 0.30 * rnd); continue; }
float v = cuLoaf(map, h, deep, q, size), d = 0.0;
if (v > 0.0) d = saturate(cuEaten(v, q, h, up, px) * mix(CU_FIRM * 0.7, CU_FIRM * 2.0, smoothstep(0.10, 0.60, h)) * mix(1.60, 0.743, CLOUD_SOFTNESS));
if (within > 0.0 && t < 260.0 && v > -0.12) {
float shred = textureLod(cloudDetailTex, (q + vec3(0.0, -gCloudTime * CLOUD_SPEED * 1.6, 0.0)) * (1.0 / 74.0), 0.0).r + 0.5 * textureLod(cloudDetailTex, q.zxy * (1.0 / 29.0), 0.0).g;
d = mix(d, saturate(max(d, 0.10 * smoothstep(-0.12, 0.05, v)) * (2.6 * shred - 0.85)), within * (1.0 - smoothstep(90.0, 260.0, t)));
}
float crease = gCuCrease;
float dt = stride * (0.62 + 0.76 * (1.0 - T));
if (d > 0.003) {
d *= mix(0.22, 1.0, smoothstep(0.0, 0.30, h)) * (up ? 0.72 : 1.0);
if (ask || T > 0.92) {
float od = cuInward(q, p, cl.lightDir, alt, w, up, rnd, taps);
float muL = cl.lightDir.y + dot(cl.lightDir.xz, p.xz) / PLANET_RADIUS;
vec3 irr = cl.lightIrr * atmLightTransmittance(ATM_RG + alt * 0.001, muL);
irr = mix(irr, vec3(luminance(irr)), 0.70 * noon * (1.0 - cl.moonAmount));
float skin = saturate(d * 0.75 + od * 0.9), front = saturate(0.62 - 0.60 * cosTheta);
vec3 direct = irr * cuGlow(od + d * 0.35, cosTheta) * CU_SUN * mix(1.0, 0.42 + 0.58 * skin, front);
float soak = 1.0 - exp(-od * 0.45);
direct = mix(direct, luminance(direct) * mix(vec3(0.90, 0.98, 1.13), vec3(0.80, 0.88, 1.10) * 0.72, gGolden), soak * 0.85);
direct *= 1.0 / (1.0 + 0.50 * max(luminance(direct) - 0.90, 0.0));
float over = saturate(min(map, 1.0) * (1.0 - h)), skyVis = mix(1.0, 0.34, over * (2.0 - over));
skyVis *= mix(1.0, exp2(-CU_BAGS * saturate(v)), sqr(1.0 - h));
if (!up) {
float shadeSun = cl.lightDir.y > 0.05 ? cuUpperDepth(p.xz, alt, cl.lightDir, w) : 0.0, shadeSky = cuUpperDepth(p.xz, alt, vec3(0.0, 1.0, 0.0), w);
direct *= mix(1.0, 0.26 + 0.74 * exp(-0.45 * shadeSun), smoothstep(0.05, 0.26, cl.lightDir.y));
skyVis *= 0.62 + 0.38 * exp(-0.30 * shadeSky);
}
vec3 ambient = (ambUp * 0.92 * skyVis + ambSide * 0.24 * mix(0.62, 1.0, exp2(-1.6 * saturate(v)))) * skyFill + cl.groundBounce * CU_GROUND * (1.0 - 0.65 * h);
ambient *= mix(1.0, CU_AGAINST, smoothstep(0.10, 0.85, cosTheta) * gDayFactor * (1.0 - 0.5 * gGolden));
float fold = 1.0 - CU_FOLD * smoothstep(0.22, 0.72, crease);
J = direct * fold * mix(1.0, 1.0 + CU_FOLD * 0.35, 1.0 - smoothstep(0.10, 0.34, crease)) + ambient * mix(1.0, fold, 0.7);
}
ask = !ask;
float Ts = exp(-d * CLOUD_SIGMA * dt);
scatter += T * J * (1.0 - Ts);
tMean += t * T * (1.0 - Ts);
tWeight += T * (1.0 - Ts);
T *= Ts;
if (T < 0.012) { T = 0.0; break; }
}
t += dt * (0.85 + 0.30 * rnd);
}
}
void marchCumulus(vec3 rd, float cosTheta, CloudLight cl, Weather w, float dither, int steps, int lightSteps, float t0, float t1,
inout vec3 scatter, inout float T, inout float tMean, inout float tWeight) {
vec2 a = shellSegment(rd, CU_LOW_ALT, CU_LOW_ROOF), b = shellSegment(rd, CU_UP_ALT, CU_UP_ROOF);
a = vec2(max(a.x, t0), min(a.y, t1)); b = vec2(max(b.x, t0), min(b.y, t1));
bool first = b.x < a.x && b.y > b.x;
for (int k = 0; k < 2; k++) {
bool up = (k == 0) == first;
vec2 s = up ? b : a;
if (s.y <= s.x || T <= 0.0 || (up && w.upper <= 0.30)) continue;
marchStorey(up, rd, cosTheta, cl, w, dither, up ? steps * 3 / 4 : steps * 3 / 4, lightSteps, s.x, s.y, scatter, T, tMean, tWeight);
}
}
float cuShadowDepth(vec3 origin, vec3 L, Weather w) {
const int N = 5;
vec2 drift = cuDriftLow();
float od = 0.0;
for (int i = 0; i < N; i++) {
float h = (float(i) + 0.5) / float(N);
vec3 p = origin + L * ((CU_LOW_ALT + h * CU_LOW_DEEP - CLOUD_SEA) / L.y);
vec3 q = vec3(p.x + drift.x, CU_LOW_ALT + h * CU_LOW_DEEP, p.z + drift.y);
od += saturate((cuLoaf(cuMap(q.xz, p.xz, w, false), h, CU_LOW_DEEP, q, CU_LOW_SIZE) - 0.16) * CU_FIRM);
}
return od * (CU_LOW_DEEP / float(N)) / max(L.y, 0.18) * CLOUD_SIGMA;
}
vec2 curlNoise(vec2 x) {
const float e = 0.11;
float n1 = noise2(x + vec2(0.0, e));
float n2 = noise2(x - vec2(0.0, e));
float n3 = noise2(x + vec2(e, 0.0));
float n4 = noise2(x - vec2(e, 0.0));
return vec2(n1 - n2, n4 - n3) / (2.0 * e);
}
float cirrusDensity(vec2 xz, Weather w) {
vec2 q = (xz + CLOUD_WIND.xz * gCloudTime * 2.4) / 21000.0;
float field = noise2(q * 0.9 + 5.0) * 0.50 + noise2(q * 2.1 + 23.0) * 0.32 + noise2(q * 4.7 + 47.0) * 0.18;
float thr = mix(0.80, 0.47, w.cirrus);
float body = smoothstep(thr, thr + 0.24, field);
if (body <= 0.0) return 0.0;
vec2 wd = normalize(CLOUD_WIND.xz + vec2(1e-4, 0.0));
vec2 s = vec2(dot(q, wd), dot(q, vec2(-wd.y, wd.x)));
s += curlNoise(q * 1.3 + 2.0) * 0.055 + curlNoise(q * 5.1 + 9.0) * 0.016;
float tuft = noise2(s * vec2(6.3, 14.0) + 11.0) * 0.40 + noise2(s * vec2(14.0, 35.0) + 37.0) * 0.28 + noise2(s * vec2(31.0, 83.0) + 71.0) * 0.19 + noise2(s * vec2(67.0, 190.0) + 5.0) * 0.13;
float veil = smoothstep(0.30, 0.75, noise2(s * vec2(2.1, 4.6) + 91.0) * 0.6 + noise2(q * 6.0 + 31.0) * 0.4);
return saturate(body * (0.07 * veil + 0.46 * smoothstep(0.40, 0.80, tuft) * (0.30 + 0.70 * veil)));
}
float veilDensity(vec2 xz, Weather w) {
vec2 q = (xz + CLOUD_WIND.xz * gCloudTime * 1.6) / 5200.0;
float n = noise2(q * 0.75 + 41.0) * 0.6 + noise2(q * 1.9 + 9.0) * 0.4;
return w.wet * smoothstep(0.28, 0.80, w.wet) * (0.75 + 0.5 * n) * mix(smoothstep(0.36, 0.60, n), 1.0, w.storm);
}
vec4 renderClouds(vec3 rd, vec3 skyBehind, CloudLight cl, Weather w, float dither, int steps, int lightSteps, float tLimit) {
vec3 scatter = vec3(0.0);
float T = 1.0;
float cosTheta = dot(rd, cl.lightDir);
float tMean = 0.0;
float tWeight = 0.0;
vec2 seg = shellSegment(rd, CLOUD_SHELL_BASE, CLOUD_TOP_ALT + CLOUD_LIFT * 0.85 + CLOUD_JITTER);
float deckShare = smoothstep(0.0, 0.65, w.wet), fairT = 1.0, fairMean = 0.0, fairWeight = 0.0;
vec3 fairScatter = vec3(0.0);
#ifdef CLOUD_FAIR_DECK
deckShare = 1.0;
#endif
if (deckShare < 1.0) {
vec2 fs = shellSegment(rd, CLOUD_BASE_ALT, w.upper > 0.30 ? max(CU_LOW_ROOF, CU_UP_ROOF) : CU_LOW_ROOF);
if (fs.y > fs.x && fs.x < CLOUD_MAX_DIST) marchCumulus(rd, cosTheta, cl, w, dither, steps, lightSteps, fs.x, min(min(fs.y, CLOUD_MAX_DIST), tLimit), fairScatter, fairT, fairMean, fairWeight);
}
if (deckShare > 0.0 && seg.y > seg.x && seg.x < CLOUD_MAX_DIST) {
Weather wd = w;
if (deckShare < 1.0) wd.wet = max(w.wet, 0.62);
float t0 = seg.x;
float t1 = min(min(seg.y, CLOUD_MAX_DIST), tLimit);
float ratio = (t1 + 400.0) / (t0 + 400.0);
float grow = pow(ratio, 1.0 / float(steps)) - 1.0;
vec3 cloudTint = mix(gShadeTint, vec3(1.0), 0.55 * gGolden);
vec3 ambUp = shIrradiance(cl.skySH, vec3(0.0, 1.0, 0.0)) * cloudTint;
vec3 ambSide = shIrradiance(cl.skySH, normalize(vec3(-rd.x, 0.25, -rd.z))) * cloudTint;
float t = t0;
float coarse = (t + 400.0) * grow;
t += coarse * dither;
bool inside = false;
int empty = 0;
int budget = steps * 2;
for (int i = 0; i < budget; i++) {
if (t >= t1) break;
coarse = (t + 400.0) * grow;
vec3 p = rd * t, hp;
float hh, hm, form = cloudShape(p, wd, hh, hp, hm);
if (!inside) {
if (form > 0.0) {
inside = true;
empty = 0;
t = max(t - coarse * 0.75, t0);
continue;
}
t += coarse;
continue;
}
float dt = coarse * 0.34;
float d = cloudErode(form, p, hh, hp, hm, wd, true);
if (d > 0.0) {
empty = 0;
float sag = gCloudSag, lowest = gCloudFloor, massHere = gCloudMass;
float alt = cloudAltitude(p);
float h = saturate((alt - CLOUD_BASE_ALT) / (CLOUD_TOP_ALT - CLOUD_BASE_ALT));
float layerH = CLOUD_TOP_ALT - CLOUD_BASE_ALT;
#ifdef CLOUD_LOW_LAYER
if (gCloudLow > 0.5) {
h = saturate((alt - CLOUD_LOW_BASE_ALT) / (CLOUD_LOW_TOP_ALT - CLOUD_LOW_BASE_ALT));
layerH = CLOUD_LOW_TOP_ALT - CLOUD_LOW_BASE_ALT;
}
#endif
float sigma = d * CLOUD_SIGMA;
float deck = smoothstep(0.35, 0.60, wd.wet);
vec2 dd = deck > 0.0 ? deckDepths(h, massHere, wd, cl.lightDir) : vec2(0.0);
float od = dd.x;
#ifdef CLOUD_FAIR_DECK
od = mix(deck < 1.0 ? cloudLightDepth(p, cl.lightDir, wd, dither, lightSteps) : 0.0, dd.x, deck);
#endif
float muL = cl.lightDir.y + dot(cl.lightDir.xz, p.xz) / PLANET_RADIUS;
vec3 irr = cl.lightIrr * atmLightTransmittance(ATM_RG + alt * 0.001, muL);
float powder = 1.0 - exp(-(od * 2.2 + d * 2.0));
float powderMix = mix(1.0, powder, 0.60 * saturate(0.55 - cosTheta * 0.5));
vec3 direct = irr * cloudScatterIntegral(od, cosTheta) * powderMix * 3.3;
{
float soak = 1.0 - exp(-od * 0.28);
vec3 deep = direct * gShadeTint * gShadeTint * 0.78;
vec3 slate = luminance(direct) * vec3(0.78, 0.86, 1.10) * 0.60;
direct = mix(direct, mix(deep, slate, gGolden), soak);
}
float odUp = dd.y;
#ifdef CLOUD_FAIR_DECK
odUp = mix(deck < 1.0 ? cloudSkyDepth(p, wd) : 0.0, dd.y, deck);
#endif
float skyVis = (exp(-odUp) + 0.5 * exp(-odUp * 0.30) + 0.25 * exp(-odUp * 0.09)) * (1.0 / 1.75);
float below = d * h * layerH * CLOUD_SIGMA;
float relief = 1.0;
if (wd.wet < 0.5) relief = mix(1.0, 0.70 + 0.52 * sag, (1.0 - smoothstep(0.02, 0.16, h - lowest)) * (1.0 - 2.0 * wd.wet));
vec3 rim = normalize(vec3(cl.lightDir.x + 1e-3, -0.30 * length(cl.lightDir.xz) - 0.06, cl.lightDir.z)), toS = gStrikePos * CLOUD_SCALE - p;
float rS = length(toS), sides = 0.0, occ = 0.0;
vec3 sd = toS / max(rS, 1.0);
for (int k = wd.wet > 0.0 ? 0 : 2; k < (gStrike > 0.01 ? 4 : 2); k++) {
float hA, mA;
vec3 wA, pA = p + (k < 2 ? rim * (k == 0 ? -60.0 : 60.0) : sd * (k == 2 ? min(60.0, rS * 0.4) : min(200.0, rS * 0.7)));
float lA = cloudShape(pA, wd, hA, wA, mA);
if (k < 2) sides += k == 0 ? lA : -lA;
else occ += cloudErode(lA, pA, hA, wA, mA, wd, k == 2) * (k == 2 ? 70.0 : 150.0);
}
if (wd.wet > 0.0) {
float face = saturate(0.30 + sides * mix(0.95, 1.15, wd.storm));
relief = mix(relief, mix(0.30, 0.14, wd.storm) + mix(1.15, 1.65, wd.storm) * face * face, wd.wet);
}
vec3 ambient = ambUp * (skyVis + 0.075 * wd.wet) * relief
+ ambSide * 0.30 * exp(-d * 0.5) * (1.0 - 0.65 * wd.wet) * relief
+ cl.groundBounce * 0.55 * exp(-below * 0.3) * (1.0 - 0.88 * wd.wet);
if (gStrike > 0.01) {
occ *= CLOUD_SIGMA;
float through = 0.62 * exp(-occ * 0.30) + 0.30 * exp(-occ * 0.07) + 0.08;
float r2 = sqr(rS / CLOUD_SCALE);
ambient += STRIKE_COLOR * gStrike * through * (5.5 / (1.0 + r2 / 3600.0) + 1.7 / (1.0 + r2 / 70000.0) + 0.06);
}
vec3 S = (direct * mix(1.0, 0.72 - 0.47 * wd.storm, wd.wet) * mix(1.0, relief, 0.6) + ambient * mix(1.0, 0.80 - 0.49 * wd.storm, wd.wet)) * sigma;
S *= mix(vec3(1.0), vec3(0.84, 0.95, 1.0), wd.storm);
if (wd.wet > 0.0) {
float heavyHere = sqrt(saturate((massHere - deckThin(wd)) / (1.0 - deckThin(wd))));
S *= 1.0 - 0.42 * heavyHere * wd.wet * (1.0 - wd.storm) * (1.0 - smoothstep(0.10, 0.45, h));
}
float Tstep = exp(-sigma * dt);
scatter += T * (S - S * Tstep) / sigma;
tMean += t * T * (1.0 - Tstep);
tWeight += T * (1.0 - Tstep);
T *= Tstep;
if (T < 0.010) { T = 0.0; break; }
} else {
empty++;
if (empty > 5) inside = false;
}
t += dt;
}
}
if (deckShare < 1.0) {
scatter = mix(fairScatter, scatter, deckShare); T = mix(fairT, T, deckShare);
tMean = mix(fairMean, tMean, deckShare); tWeight = mix(fairWeight, tWeight, deckShare);
}
if (tWeight > 1e-5) {
float d = tMean / tWeight;
vec3 Tap = cloudAerialTransmittance(rd, d);
float far = smoothstep(CLOUD_MAX_DIST * 0.72, CLOUD_MAX_DIST, d);
Tap *= 1.0 - far;
scatter = scatter * Tap + skyBehind * (1.0 - Tap) * (1.0 - T);
}
if (T > 0.01 && tLimit > 1e8) {
for (int layer = 0; layer < 2; layer++) {
#ifndef CLOUD_HIGH_LAYER
if (layer == 1) break;
#endif
if (layer == 0 && w.wet <= 0.0) continue;
float alt = layer == 0 ? VEIL_ALT : CIRRUS_ALT;
vec2 r = shellRoots(rd, alt);
if (r.y < r.x) continue;
float t = CLOUD_CAM.y < alt ? r.y : r.x;
if (t <= 0.0 || t > 160000.0) continue;
vec2 g = shellRoots(rd, 62.0);
if (g.y >= g.x && g.x > 0.0 && g.x < t) continue;
vec3 p = rd * t;
vec2 xz = p.xz + CLOUD_CAM.xz;
float dens = layer == 0 ? veilDensity(xz, w) : cirrusDensity(xz, w);
if (layer != 0) dens *= 1.0 - 0.96 * smoothstep(0.99700, 0.99930, cosTheta);
if (dens <= 0.0) continue;
float slant = min(1.0 / max(abs(rd.y + t / PLANET_RADIUS * length(rd.xz)), 0.08), 6.0);
float od = dens * (layer == 0 ? 1.20 : 0.30) * slant;
float muL = cl.lightDir.y + dot(cl.lightDir.xz, p.xz) / PLANET_RADIUS;
float sheetLow = 1.0 - smoothstep(0.06, 0.34, muL);
float Ts = exp(-od);
vec3 irr = cl.lightIrr * atmLightTransmittance(ATM_RG + alt * 0.001, muL);
float selfShadow = exp(-dens * (layer == 0 ? 1.6 : 0.5) / max(abs(muL), 0.12) * 0.5);
if (layer != 0) selfShadow = mix(selfShadow, exp(-dens * 0.45), sheetLow);
float phaseSheet = mix(phaseHG(cosTheta, layer == 0 ? 0.55 : 0.42), 1.0 / (4.0 * PI), 0.5);
vec3 direct = irr * phaseSheet * exp(-dens * (layer == 0 ? 0.9 : 0.25)) * selfShadow
* (layer == 0 ? 3.4 : 2.6);
if (layer != 0) direct /= 1.0 + 0.95 * max(luminance(direct) - 0.55, 0.0);
vec3 ambient = shIrradiance(cl.skySH, vec3(0.0, 1.0, 0.0)) * 0.9;
vec3 S = (direct + ambient) * (1.0 - Ts);
vec3 Tap = cloudAerialTransmittance(rd, t);
Tap *= 1.0 - smoothstep(90000.0, 160000.0, t);
scatter += T * (S * Tap + skyBehind * (1.0 - Tap) * (1.0 - Ts));
T *= Ts;
}
}
return vec4(scatter, T);
}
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
float computeCloudShadow(vec2 worldXZ, vec3 L, Weather w) {
L = cloudShadowDir(L);
vec3 cam = CLOUD_CAM;
float t0 = (CLOUD_BASE_ALT - CLOUD_SEA) / L.y;
float t1 = (CLOUD_TOP_ALT + CLOUD_LIFT * 0.5 + CLOUD_JITTER * 0.5 - CLOUD_SEA) / L.y;
const int N = 16;
float dt = (t1 - t0) / float(N);
float od = 0.0;
vec3 origin = vec3(worldXZ.x * CLOUD_SCALE - cam.x, CLOUD_SEA - cam.y, worldXZ.y * CLOUD_SCALE - cam.z);
float deckShare = smoothstep(0.0, 0.65, w.wet);
#if defined CLOUD_LOW_LAYER || defined CLOUD_OLD_CUMULUS
deckShare = 1.0;
#endif
if (deckShare > 0.0) {
Weather wd = w;
if (deckShare < 1.0) wd.wet = max(w.wet, 0.62);
for (int i = 0; i < N; i++) {
vec3 p = origin + L * (t0 + (float(i) + 0.5) * dt);
od += cloudDensity(p, wd, i % 2 == 0);
}
od *= dt * deckShare;
}
if (deckShare < 1.0)
od += (cuShadowDepth(origin, L, w) + cuUpperDepth(origin.xz, CLOUD_SEA, L, w)) / CLOUD_SIGMA * (1.0 - deckShare);
#ifdef CLOUD_LOW_LAYER
{
float l0 = (CLOUD_LOW_BASE_ALT - CLOUD_SEA) / L.y, l1 = (CLOUD_LOW_TOP_ALT + 42.0 - CLOUD_SEA) / L.y;
const int NL = 6;
float dl = (l1 - l0) / float(NL);
float odL = 0.0;
for (int i = 0; i < NL; i++) odL += cloudDensity(origin + L * (l0 + (float(i) + 0.5) * dl), w, i % 2 == 0);
od += odL * dl;
}
#endif
od *= CLOUD_SIGMA;
float T = exp(-max(od - mix(0.35, 0.0, w.wet), 0.0) * 0.80 * mix(1.0, 0.33, w.wet * (1.0 - w.storm)));
if (w.wet > 0.0) T *= exp(-veilDensity((origin + L * ((VEIL_ALT - CLOUD_SEA) / L.y)).xz + cam.xz, w) * 0.9);
#ifdef CLOUD_HIGH_LAYER
T *= exp(-cirrusDensity((origin + L * ((CIRRUS_ALT - CLOUD_SEA) / L.y)).xz + cam.xz, w) * 0.28);
#endif
return mix(cloudShadowFloor(L), 1.0, T);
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
#define ALV_FLAT flat in
ALV_FLAT vec3 vClDir;
ALV_FLAT vec3 vClIrr;
ALV_FLAT float vClMoon;
ALV_FLAT vec3 vClSH0;
ALV_FLAT vec3 vClSH1;
ALV_FLAT vec3 vClSH2;
ALV_FLAT vec3 vClSH3;
ALV_FLAT vec3 vClGround;
CloudLight readCloudLight() {
CloudLight cl;
cl.lightDir = vClDir;
cl.lightIrr = vClIrr;
cl.moonAmount = vClMoon;
cl.skySH = SH1(vClSH0, vClSH1, vClSH2, vClSH3);
cl.groundBounce = vClGround;
return cl;
}
#ifdef NO_SKY_WORLD
const vec3 LAVA_LIGHT = vec3(1.0, 0.27, 0.052);
vec3 hellMix(vec3 wastes, vec3 crimson, vec3 warped, vec3 soul, vec3 basalt) {
float w = max(1.0 - inCrimson - inWarped - inSoul - inBasalt, 0.0);
return wastes * w + crimson * inCrimson + warped * inWarped + soul * inSoul + basalt * inBasalt;
}
vec3 dimFogRadiance() {
vec3 own = hellMix(vec3(0.086, 0.032, 0.021), vec3(0.098, 0.019, 0.018), vec3(0.050, 0.040, 0.098), vec3(0.022, 0.070, 0.082), vec3(0.060, 0.056, 0.067));
vec3 game = srgbToLinear(fogColor);
return mix(own, game * (luminance(own) / max(luminance(game), 1e-4)), 0.30);
}
vec3 dimAmbient() {
return hellMix(vec3(0.060, 0.047, 0.064), vec3(0.068, 0.034, 0.052), vec3(0.034, 0.062, 0.086), vec3(0.030, 0.066, 0.088), vec3(0.060, 0.061, 0.075));
}
vec3 dimLight() { return vec3(0.0); }
vec3 dimSky(vec3 rd) {
return dimFogRadiance() * mix(1.0, 0.45, smoothstep(0.0, 0.6, rd.y)) + LAVA_LIGHT * 0.030 * (1.0 - smoothstep(-0.45, 0.10, rd.y));
}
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
vec2 vogelDisk(int i, int n, float rot) {
float r = sqrt((float(i) + 0.5) / float(n));
float a = float(i) * 2.39996323 + rot;
return vec2(cos(a), sin(a)) * r;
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
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
const int SHORE_N = 192;
const int SHORE_PAGES = 3;
const vec2 SWELL_DIR[3] = vec2[3](vec2(0.967180, 0.254090), vec2(-0.688559, 0.725184), vec2(-0.260522, -0.965466));
#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D shoreTexA;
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
vec2 shoreWorld(vec2 xz) { return eyePlace().xz + xz; }
float surfSize(float open) {
open = max(open, 44.0 * nearSea * smoothstep(13.0, 24.0, open));
return smoothstep(9.0, 40.0, open);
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
#endif
uniform sampler2D colortex5;
/* RENDERTARGETS: 4 */
layout(location = 0) out vec4 atlasOut;
float creep(float from, float to) {
float unit = exp2(floor(log2(max(abs(from), 1e-4))) - 10.0), n = (to - from) / unit, f = floor(n);
return from + unit * (f + step(1.0 - fract(float(frameCounter & 1023) * 0.61803399), n - f));
}
void main() {
initGlobals();
vec2 fc = gl_FragCoord.xy;
ivec2 px = ivec2(fc);
vec4 prev = texelFetch(colortex4, px, 0);
if (any(isnan(prev)) || any(isinf(prev))) prev = vec4(0.0);
vec3 clock = stateFetch(STATE_GLARE);
bool leapt = clock.b > 0.5 && abs(fract(sunAngle - clock.g + 0.5) - 0.5) > 0.004;
float age = leapt ? 0.0 : stateFetch(STATE_EXPOSURE).b;
bool settled = age > 24.0;
#ifdef NO_SKY_WORLD
if (inRegion(fc, REGION_TRANS) || inRegion(fc, REGION_MS) || inRegion(fc, REGION_SKYA) || inRegion(fc, REGION_SKYB)) { atlasOut = prev; return; }
#endif
if (settled && prev.a > 0.5 && (frameCounter & 15) != 0 && (inRegion(fc, REGION_TRANS) || inRegion(fc, REGION_MS))) {
atlasOut = prev;
}
else if (inRegion(fc, REGION_TRANS)) {
float r, mu;
atmTransFromParam(regionParam(fc, REGION_TRANS), r, mu);
atlasOut = vec4(atmComputeTransmittance(r, mu), 1.0);
}
else if (inRegion(fc, REGION_MS)) {
atlasOut = vec4(atmComputeMultiScatter(regionParam(fc, REGION_MS)), 1.0);
}
else if (inRegion(fc, REGION_SKYA) || inRegion(fc, REGION_SKYB)) {
bool isA = inRegion(fc, REGION_SKYA);
vec4 region = isA ? REGION_SKYA : REGION_SKYB;
ivec2 tile = (px - ivec2(region.xy)) >> 3;
if (settled && prev.a > 0.5 && ((tile.x & 1) + (tile.y & 1) * 2) != (frameCounter & 3)) { atlasOut = prev; return; }
float r = atmCameraRadius();
vec3 dir = atmSkyDirFromParam(regionParam(fc, region), r);
vec3 a, b;
atmComputeSkyView(r, dir, gSunDir.y, gMoonPhaseLit, a, b);
a *= mix(vec3(1.0), gShadeTint, 0.75);
a += a.b * mix(vec3(0.090, 0.070, 0.0), vec3(0.165, 0.160, 0.140), smoothstep(0.20, 0.95, dir.y)) * SKY_MILK * mix(0.0, mix(0.62, 1.0, smoothstep(0.10, 0.42, gSunDir.y)), smoothstep(-0.04, 0.08, gSunDir.y));
#ifdef CLOUDS
a *= 1.0 + 0.34 * cloudGlow(getWeather()) * smoothstep(0.02, 0.30, gSunDir.y);
#endif
float low = smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - smoothstep(0.10, 0.34, gSunDir.y));
b *= gLate * mix(vec3(1.0), mix(vec3(1.14, 1.00, 0.76), vec3(1.20, 0.97, 0.56), low), max(low, (1.0 - smoothstep(0.16, 0.72, gSunDir.y)) * smoothstep(-0.05, 0.02, gSunDir.y)));
atlasOut = vec4(isA ? a : b, 1.0);
}
else if (inRegion(fc, REGION_ENV)) {
ivec2 q = (px - ivec2(REGION_ENV.xy)) >> 3;
int phase = ((q.x & 1) + (q.y & 1) * 2) * 4 + ((q.x >> 1) & 1) + ((q.y >> 1) & 1) * 2;
if (settled && phase != (frameCounter & 15) && prev.a > 0.5) {
atlasOut = prev;
} else {
vec3 dir = envDirFromParam(regionParam(fc, REGION_ENV));
#ifdef NO_SKY_WORLD
vec3 sky = dimSky(dir);
#else
vec3 sky = atmSky(dir, gSunDir);
#endif
vec3 col = sky;
#ifdef CLOUDS
if (dir.y > -0.02) {
float dither = fract(texelFetch(bluenoisetex, px & 127, 0).r + float(frameCounter / 16) * 0.61803399);
Weather w = getWeather();
gCloudPix = 0.006;
vec4 c = renderClouds(normalize(vec3(dir.x, max(dir.y, 0.0), dir.z)), sky, readCloudLight(), w, dither, 22, 3, 1e9);
col = sky * c.a + c.rgb;
}
#endif
col = min(col, vec3(64.0));
atlasOut = vec4(settled && prev.a > 0.5 ? mix(prev.rgb, col, 0.45) : col, 1.0);
}
}
else if (inRegion(fc, REGION_CSHAD)) {
#if defined CLOUDS && defined CLOUD_SHADOWS
ivec2 o = ivec2(REGION_CSHAD.xy), size = ivec2(REGION_CSHAD.zw);
ivec2 q = px - o;
ivec2 moved = ivec2(floor(cameraPosition.xz / CSHAD_TEXEL)) - ivec2(floor(previousCameraPosition.xz / CSHAD_TEXEL));
ivec2 was = q + moved;
bool have = all(greaterThanEqual(was, ivec2(0))) && all(lessThan(was, size)) && settled;
vec4 kept = have ? texelFetch(colortex4, o + was, 0) : vec4(0.0);
ivec2 tile = q >> 3;
if (have && kept.a > 0.5 && ((tile.x & 1) + (tile.y & 1) * 2 + ((tile.x >> 1 ^ tile.y >> 1) & 1) * 4) != (frameCounter & 7)) {
atlasOut = kept;
} else {
vec2 p = regionParam(fc, REGION_CSHAD);
vec2 xz = cloudShadowCenter() + (p - 0.5) * 2.0 * CSHAD_RANGE;
Weather w = getWeather();
atlasOut = vec4(vec3(computeCloudShadow(xz, gLightDir, w)), 1.0);
}
#else
atlasOut = vec4(1.0);
#endif
}
else if (inRegion(fc, REGION_STATE)) {
ivec2 q = px - ivec2(REGION_STATE.xy);
vec3 v = vec3(0.0);
#ifndef NO_SKY_WORLD
if (q.y >= 1 && q.y <= 4) {
float a = ((float((q.y - 1) * 32 + q.x) + 0.5) / float(RIM_BINS) - 0.5) * TAU;
vec2 h = vec2(cos(a), sin(a)), size = viewSize();
float skyZ = min(worldFar() * 1.6, 50000.0), e = 0.0016, found = -1.0, rimD = 0.0, nothing = -1.0;
float steep = atan(max(cameraPosition.y - 62.9, 4.0), far * 0.70);
bool open = false, hit = false;
float grow = pow(clamp(steep * 1.3, 0.648, 1.5) / 0.0016, 1.0 / 63.0);
for (int k = 0; k < 64; k++, e *= grow) {
vec4 c = gbufferProjection * (gbufferModelView * vec4(h.x * cos(e), -sin(e), h.y * cos(e), 0.0));
vec2 uv = c.xy / max(c.w, 1e-4) * 0.5 + 0.5;
if (c.w <= 1e-3 || minOf(min(uv, 1.0 - uv)) < 0.004) continue;
ivec2 at = ivec2(uv * size);
float z = texelFetch(colortex5, at, 0).a;
if (e > steep) nothing = z >= skyZ ? 1.0 : max(nothing, 0.0);
if (nothing > 0.5) { found = -1.0; break; }
if (z >= skyZ) { open = true; continue; }
if (hit) continue;
hit = true;
if (!open) continue;
vec2 ndc = (vec2(at) + 0.5) / size * 2.0 - 1.0;
vec3 p = viewDirToWorld(vec3(ndc / vec2(gbufferProjection[0][0], gbufferProjection[1][1]), -1.0) * z);
rimD = length(p.xz);
bool sea = abs(p.y + cameraPosition.y - 62.9) < 1.2 + rimD * 0.0016;
if (rimD > far * 0.55 || (sea && rimD > 80.0)) found = sea ? 1.0 : 0.0;
}
vec4 r = prev.a > 0.5 && settled ? prev : vec4(0.0, 0.0, 0.0, 1.0);
float went = length((cameraPosition - previousCameraPosition).xz);
r.g *= exp(-went / 1200.0);
if (went > 160.0) r.b = 0.0;
if (stateFetch(STATE_VOID).g < 7.0 && nothing > 0.5) nothing = -1.0;
if (nothing < 0.0 && r.b > 0.5) r.b *= exp(-frameTime * 0.035 * (1.0 - smoothstep(0.55, 0.95, stateFetch(STATE_VOID).r)));
if (nothing >= 0.0) r.b = r.b < 0.45 ? 0.5 + 0.5 * nothing : mix(r.b, 0.5 + 0.5 * nothing, 1.0 - exp(-frameTime * 3.0));
if (nothing > 0.5) r.g *= exp(-frameTime * 5.0);
if (found >= 0.0) {
float k = r.g < 0.05 ? 1.0 : 1.0 - exp(-frameTime * 2.5);
r = vec4(mix(r.r, found, k), mix(r.g, 1.0, 1.0 - exp(-frameTime * 4.0)), r.b, mix(max(r.a, 1.0), 1.0 + rimD * 0.001, k));
}
atlasOut = r;
return;
}
#endif
if (q.y == 0) {
if (q.x == STATE_LENS) {
bool in_ = isEyeInWater == 1;
vec3 s = prev.a > 0.5 && settled ? prev.rgb : vec3(60.0, 60.0, in_ ? 3.0 : 0.0);
bool was = s.z >= 1.5;
float soaked = was ? s.z - 2.0 : s.z;
s.xy = min(vec2(creep(s.x, s.x + frameTime), creep(s.y, s.y + frameTime)), vec2(60.0));
if (in_ != was) { if (in_) s.y = 0.0; else s.x = 0.0; }
soaked = in_ ? min(soaked + frameTime * 2.2, 1.0) : max(soaked - frameTime * 0.18, 0.0);
atlasOut = vec4(s.xy, soaked + (in_ ? 2.0 : 0.0), 1.0);
return;
}
#ifdef NO_SKY_WORLD
if (q.x < 4) {
v = q.x == 0 ? dimAmbient() * 3.5449 : vec3(0.0);
} else if (q.x == STATE_LIGHT) {
v = dimLight();
} else if (q.x == STATE_HORIZON || q.x == STATE_ZENITH) {
v = dimFogRadiance();
}
if (q.x != STATE_EXPOSURE) { atlasOut = vec4(v, 1.0); return; }
#else
if (q.x == STATE_RIDGE) {
float skyZ = min(worldFar() * 1.6, 50000.0);
float flatL = max(length(gLightDir.xz), 1e-3), E = atan(gLightDir.y, flatL);
vec2 l = gLightDir.xz / flatL;
float D = 0.0, crest = E, seen = 0.0;
bool known = false;
for (int i = 0; i < 64; i++) {
float e = E + 0.0105 * float(i);
vec4 c = gbufferProjection * (gbufferModelView * vec4(vec3(l.x * cos(e), sin(e), l.y * cos(e)), 0.0));
vec2 uv = c.xy / max(c.w, 1e-4) * 0.5 + 0.5;
if (c.w <= 1e-3 || minOf(min(uv, 1.0 - uv)) < 0.01) break;
float z = textureLod(colortex5, uv, 0.0).a;
float dist = z * length(vec3((uv * 2.0 - 1.0) / vec2(gbufferProjection[0][0], gbufferProjection[1][1]), 1.0));
if (i == 0 && z < skyZ && dist < shadowDistance * 0.7) break;
known = true;
if (z >= skyZ) break;
if (dist > shadowDistance * 0.7) { D = dist * cos(e); crest = e; }
}
float edge = D > 0.0 ? cameraPosition.y + D * (tan(crest) - tan(E)) : -2000.0;
bool had = prev.a > 0.5 && settled;
bool same = had && length((cameraPosition - previousCameraPosition).xz) < 160.0;
float last = prev.r < -1000.0 ? prev.r : prev.r + dot((cameraPosition - previousCameraPosition).xz, l) * gLightDir.y / flatL;
if (!known) edge = same ? last : -2000.0;
else if (same) edge = last < -1000.0 || edge < -1000.0 ? edge : mix(last, edge, 1.0 - exp(-frameTime * 3.0));
float farOn = 1.0;
#ifdef FAR_TERRAIN
{
float found = 0.0;
vec2 size = viewSize();
for (int j = 0; j < 6; j++) for (int i = 0; i < 10; i++) {
vec2 uv = (vec2(float(i), float(j)) + 0.5) / vec2(10.0, 6.0) * vec2(1.0, 0.75);
float z = texelFetch(colortex5, ivec2(uv * size), 0).a;
if (z > far * 1.6 && z < 50000.0) found = 1.0;
}
float was = had ? prev.g : 1.0;
farOn = found > 0.5 ? 1.0 : max(was - frameTime * 0.25, 0.0);
}
#endif
atlasOut = vec4(edge, farOn, 0.0, 1.0);
return;
}
if (q.x == STATE_VOID) {
float sum = 0.0, n = 0.0;
for (int i = 0; i < ROUNDS(RIM_BINS); i += 2) {
float b = texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i & 31, 1 + (i >> 5)), 0).b;
if (b > 0.45) { sum += saturate(b * 2.0 - 1.0); n += 1.0; }
}
float now = n > 0.0 ? smoothstep(0.28, 0.62, sum / n) : 0.0;
bool stayed = settled && prev.a > 0.5 && length((cameraPosition - previousCameraPosition).xz) < 160.0;
atlasOut = vec4(settled && prev.a > 0.5 ? mix(prev.r, now, 1.0 - exp(-frameTime * 0.60)) : now, stayed ? min(prev.g + frameTime, 1000.0) : 0.0, 0.0, 1.0);
return;
}
if (q.x == STATE_GLARE) {
float seen = 0.0;
if (gSunDir.y > -0.02 && gSunVis > 0.0) {
vec4 c = gbufferPreviousProjection * vec4(mat3(gbufferPreviousModelView) * gSunDir, 0.0);
vec2 uv = c.xy / max(c.w, 1e-4) * 0.5 + 0.5;
float inside = c.w > 1e-3 ? smoothstep(0.0, 0.03, minOf(min(uv, 1.0 - uv))) : 0.0;
float eye = 0.0, open = 0.0;
if (inside < 1.0) for (int i = 0; i < ROUNDS(6); i++) eye += sampleShadowSimple(gSunDir * 1.1 + (vec3(hash11(float(i) * 3.1), hash11(float(i) * 5.7), hash11(float(i) * 9.3)) - 0.5) * 0.30).g / 6.0;
if (inside > 0.0) {
vec2 rad = tan(radians(SUN_ANGULAR_RADIUS) * 1.2) * 0.5 * vec2(gbufferPreviousProjection[0][0], gbufferPreviousProjection[1][1]), size = viewSize();
float skyZ = min(worldFar() * 1.6, 50000.0);
for (int i = 0; i < ROUNDS(32); i++) {
vec2 o = vogelDisk(i, 32, 0.0) * rad;
open += texelFetch(colortex5, clamp(ivec2((uv + o) * size), ivec2(0), ivec2(size) - 1), 0).a >= skyZ ? 1.0 / 32.0 : 0.0;
}
}
seen = mix(eye, open, inside) * cloudBeam(cloudShadow(vec3(0.0), gSunDir)) * gSunVis;
}
if (prev.a > 0.5 && settled && !any(isnan(prev))) seen = mix(prev.r, seen, 1.0 - exp(-frameTime * 10.0));
atlasOut = vec4(seen, sunAngle, 1.0, 1.0);
return;
}
#ifdef SHORE_ON
if (q.x == STATE_SURF) {
bool had = prev.a > 0.5 && settled;
if (had && (frameCounter & 7) != 0) { atlasOut = prev; return; }
vec3 sum = vec3(0.0);
float all_ = 1e-4;
for (int i = 0; i < 576; i++) {
vec2 xz = (vec2(float(i % 24), float(i / 24)) - 11.5) * 8.0;
float d0 = shoreDistance(xz) - 0.5;
if (d0 < 0.5 || d0 > 12.0) continue;
Shore s = shoreAt(xz);
if (s.d < 0.5 || s.d > 12.0 || s.size <= 0.0) continue;
float w = exp(-dot(xz, xz) / 3600.0) * s.size;
for (int k = 0; k < 3; k++) sum[k] += w * s.swell[k] * smoothstep(-0.45, 0.70, dot(s.n, SWELL_DIR[k]));
all_ += w;
}
vec3 score = sum / all_ * vec3(1.0, 0.78, 0.60);
v = mix(vec3(0.12), vec3(1.0), pow(score / max(maxOf(score), 1e-4), vec3(5.0)));
if (all_ < 0.02) v = had ? prev.rgb : vec3(1.0, 0.4, 0.14);
else if (had) v = mix(prev.rgb, v, 1.0 - exp(-frameTime * (age < 400.0 ? 32.0 : 2.8)));
atlasOut = vec4(v, all_ > 1.5e-4 ? 1.0 : 0.75);
return;
}
#endif
#endif
if (q.x < 4 || (q.x >= STATE_SKY_SH && q.x < STATE_SKY_SH + 4)) {
SH1 sh = shFromEnv(q.x >= STATE_SKY_SH);
int k = q.x & 3;
v = k == 0 ? sh.c0 : (k == 1 ? sh.c1 : (k == 2 ? sh.c2 : sh.c3));
} else if (q.x == STATE_LIGHT) {
bool sunIsLight = dot(gLightDir, gSunDir) > 0.0;
float r = atmCameraRadius();
float ember = smoothstep(-0.012, 0.022, gSunDir.y) * (1.0 - smoothstep(0.045, 0.17, gSunDir.y)) * (1.0 - rainStrength);
v = sunIsLight ? SUN_IRRADIANCE * gLate * mix(vec3(1.0), vec3(3.0, 2.55, 2.1), ember) * atmLightTransmittance(r, gSunDir.y) * gSunVis
: MOON_IRRADIANCE * gMoonPhaseLit * atmLightTransmittance(r, gMoonDir.y) * gMoonVis;
v *= INV_PI;
} else if (q.x == STATE_HORIZON || q.x == STATE_ZENITH) {
float el = q.x == STATE_HORIZON ? 0.045 : 0.85;
for (int i = 0; i < ROUNDS(16); i++) {
float a = (float(i) + 0.5) / 16.0 * TAU;
v += envSample(normalize(vec3(cos(a) * sqrt(1.0 - el * el), el, sin(a) * sqrt(1.0 - el * el))));
}
v /= 16.0;
}
if (q.x == STATE_EXPOSURE) {
vec3 direct = stateFetch(STATE_LIGHT) * max(gLightDir.y, 0.0) * (1.0 - 0.85 * rainStrength);
vec3 directClear = direct;
#if defined CLOUDS && defined CLOUD_SHADOWS && !defined NO_SKY_WORLD
{
vec3 fwd = -gbufferModelViewInverse[2].xyz;
vec2 f = fwd.xz / max(length(fwd.xz), 1e-3);
float cs = 0.0;
for (int k = 0; k < ROUNDS(6); k++) {
float d = 6.0 + 34.0 * float(k * k);
cs += cloudShadow(vec3(f.x * d, -1.6, f.y * d), gLightDir) * (k == 0 ? 2.0 : 1.0);
}
direct *= mix(1.0, cs / 7.0, 0.90);
}
#endif
vec3 skyUp = shIrradiance(stateEnvSH(), vec3(0.0, 1.0, 0.0));
float W = max(luminance(direct + skyUp), 1e-5);
float cloudEV = max(log2(max(luminance(directClear + skyUp), 1e-5) / W), 0.0);
#ifndef AMID_FROM
#define AMID_FROM 0.030
#define AMID_TO 0.055
#endif
#ifndef AMID_KEEPS
#define AMID_KEEPS 0.60
#endif
#ifndef AMID_METER
#define AMID_METER 0.55
#endif
float meterEV = 0.0, lampLight = 0.0, patchy = 0.0, burnt = 0.0;
#ifndef NO_SKY_WORLD
{
vec2 size = viewSize();
float was = prev.a > 0.5 && settled ? saturate(prev.a * 2.0 - 2.0) : 0.0;
float lsum = 0.0, wsum = 0.0, qsum = 0.0, lid = 2.0 / max(stateFetch(STATE_EXPOSURE).r, 0.25);
for (int j = 0; j < ROUNDS(9); j++) {
for (int i = 0; i < 14; i++) {
vec2 uv = 0.5 + ((vec2(float(i), float(j)) + 0.5) / vec2(14.0, 9.0) - 0.5) * 0.84;
vec4 h = texelFetch(colortex5, ivec2(uv * size), 0);
if (h.a > 0.8) {
float w = 1.0 - 0.6 * length((uv - 0.5) * vec2(1.0, 0.6));
lsum += w * log2(max(luminance(h.rgb), 1e-6));
wsum += w;
qsum += w * sqr(min(luminance(h.rgb), lid));
}
for (int k = 0; k < 3; k++) {
vec2 o = k == 0 ? vec2(0.0) : (k == 1 ? vec2(-0.27, 0.23) : vec2(0.25, -0.26));
vec4 b = texelFetch(colortex5, ivec2((uv + o * 0.84 / vec2(14.0, 9.0)) * size), 0);
if (b.a > 0.8) burnt += smoothstep(0.35, 1.0, maxOf(b.rgb) / (lid * mix(1.0, AMID_KEEPS, was)));
}
}
}
if (wsum > 0.0) {
float rho = lsum / wsum - log2(W);
meterEV = clamp(-2.9 - rho, -1.0, 1.2) * 0.5 * gDayFactor * (1.0 - 0.3 * rainStrength);
meterEV += clamp(-3.6 - rho, 0.0, 1.6) * 0.62 * (1.0 - gDayFactor);
burnt /= 14.0 * 9.0 * 3.0;
lampLight = sqrt(qsum / wsum);
patchy = smoothstep(0.45, 1.25, log2(max(lampLight, 1e-6)) - lsum / wsum);
}
}
#endif
#ifdef NO_SKY_WORLD
float open = 1.0;
#else
float open = saturate(float(eyeBrightnessSmooth.y) / 240.0);
#endif
W *= mix(mix(0.62, 0.32, inCave), 1.0, open * open);
float bl = float(eyeBrightnessSmooth.x) / 240.0;
float bd = (1.0 - bl) * 15.0;
float bc = 1.0 / (1.0 + bd * bd * 0.55);
W += (bc * bc * 2.6 + bc * 0.55 + bl * bl * 0.085) * smoothstep(0.0, 1.0 / 15.0, bl) * 0.62 * BLOCKLIGHT_BRIGHTNESS;
#ifndef EXP_SLOPE
#define EXP_SLOPE 0.30
#endif
#ifndef DAY_METER
#define DAY_METER 0.40
#endif
#ifndef NIGHT_OPEN
#define NIGHT_OPEN 0.95
#endif
#ifndef NIGHT_METER
#define NIGHT_METER 0.20
#endif
#ifndef CLOUD_EYE
#define CLOUD_EYE 0.44
#endif
#ifndef EXP_C
#define EXP_C 1.11
#endif
float amid = 0.0;
#ifndef NO_SKY_WORLD
if (prev.a > 0.5 && settled) {
amid = saturate(prev.a * 2.0 - 2.0) + min(frameTime, 0.05) * (1.6 * smoothstep(AMID_FROM, AMID_TO, burnt) - 0.6 * (1.0 - smoothstep(0.3 * AMID_FROM, 0.7 * AMID_FROM, burnt)));
amid = clamp(amid, 0.0, 1.0 - gDayFactor * max(smoothstep(0.0, 0.35, open), 1.0 - smoothstep(0.30, 0.60, bl)));
}
#endif
const float LW0 = -4.322;
float lw = log2(W);
float le = EXP_C - EXP_SLOPE * max(lw, LW0) - 0.395 * min(lw - LW0, 0.0);
le += meterEV * open * open;
#ifdef NO_SKY_WORLD
le += NIGHT_OPEN * (1.0 + 0.9 * rainSeen) * (1.0 - gDayFactor);
#else
le += (NIGHT_OPEN - 0.55 * moonlitNight() * open) * (1.0 + 0.9 * rainSeen) * (1.0 - gDayFactor);
#endif
#ifndef NO_SKY_WORLD
le += 0.30 * smoothstep(-0.22, -0.08, gSunDir.y) * (1.0 - smoothstep(-0.01, 0.09, gSunDir.y)) * (1.0 - rainStrength);
#endif
{
float s = gSunDir.y;
le -= (0.14 * smoothstep(0.15, 0.45, s) + 0.14 * smoothstep(0.20, 0.50, s) * (1.0 - smoothstep(0.55, 0.90, s)))
* open * open * (1.0 - rainStrength);
}
float target = clamp(exp2(le) * exp2(CLOUD_EYE * cloudEV * (1.0 - rainStrength)), 0.5, 64.0);
#ifndef NO_SKY_WORLD
if (lampLight > 1e-6) {
float hall = (1.0 - open * open) * (1.0 - inCave) * (1.0 - smoothstep(0.15, 0.60, bl));
float byNight = clamp(pow(NIGHT_METER * mix(1.0, AMID_METER, amid) * (1.0 + 0.85 * rainSeen) / (lampLight * target), 0.80), 0.30, 1.0), byDay = clamp(pow(DAY_METER * mix(1.0, 0.74, rainSeen * (1.0 - snowStorm)) * mix(1.0, mix(2.10, 0.74, patchy), hall) / (lampLight * target), mix(0.70, 0.85, hall)), mix(0.66, 0.20, hall), mix(1.0, 1.32, hall));
target *= mix(byNight, byDay, gDayFactor);
}
#endif
target = min(target, 4.6);
target *= mix(1.0, mix(mix(0.54, 0.46, thunderStrength), 0.62, snowStorm), rainSeen * mix(0.12, 1.0, gDayFactor));
if (isEyeInWater == 1) target *= 1.12;
#ifndef AUTO_EXPOSURE
target = 2.0;
#endif
float speed = target < prev.r ? 2.2 : 1.1;
bool warm = prev.a > 0.5 && prev.r > 0.0 && settled;
float e = warm ? creep(prev.r, mix(prev.r, target, 1.0 - exp(-frameTime * speed))) : target;
atlasOut = vec4(e, W, prev.a > 0.5 ? min(age + 1.0, 1000.0) : 0.0, 1.0 + 0.5 * amid);
return;
}
v = settled && prev.a > 0.5 ? mix(prev.rgb, v, 0.25) : v;
}
atlasOut = vec4(v, 1.0);
}
else {
atlasOut = prev;
}
}

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_COMPOSITE1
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
uniform vec3 fogColor;
uniform float viewWidth;
uniform float viewHeight;
uniform float near;
uniform float far;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform float eyeAltitude;
uniform int frameCounter;
uniform int worldTime;
uniform int worldDay;
uniform int moonPhase;
uniform int isEyeInWater;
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
uniform float inDarkForest;
uniform float inPaleGarden;
uniform float inCrimson;
uniform float inWarped;
uniform float inSoul;
uniform float inBasalt;
#ifdef NO_SKY_WORLD
const float inCave = 0.0;
#else
uniform float inCave;
#endif
const float PI = 3.14159265358979;
const float TAU = 6.28318530717959;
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
vec3 hash33(vec3 p3) {
p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
p3 += dot(p3, p3.yxz + 33.33);
return fract((p3.xxy + p3.yxx) * p3.zyx);
}
vec2 unpack2x8(float p) {
float v = floor(p * 65535.0 + 0.5);
float hi = floor(v / 256.0);
return vec2(hi, v - hi * 256.0) / 255.0;
}
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
float airTropic() { return inJungle * AIR_BODY * M_AIR * (1.0 - rainStrength); }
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
#define gameDepth0(p) min(texelFetch(depthtex0, p, 0).r, texelFetch(depthtex1, p, 0).r)
#define gameDepth0uv(u) min(textureLod(depthtex0, u, 0.0).r, textureLod(depthtex1, u, 0.0).r)
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
const float SKY_DEPTH = 1.9;
#if defined VOXY
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProj;
uniform int vxRenderDistance;
#define farDepthTex0 vxDepthTexTrans
#define farProject vxProj
float worldFar() { return max(float(vxRenderDistance) * 16.0, far); }
#else
uniform sampler2D dhDepthTex0;
uniform mat4 dhProjection;
uniform int dhRenderDistance;
#define farDepthTex0 dhDepthTex0
#define farProject dhProjection
float worldFar() { return max(float(dhRenderDistance), far); }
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
float worldFar() { return far; }
#define sceneDepth0(p) gameDepth0(p)
#define sceneDepth0uv(u) gameDepth0uv(u)
#endif
float worldEdgeFade(vec3 p, bool water) {
float d = length(p.xz), r = d / worldFar();
#ifdef FAR_TERRAIN
return smoothstep(0.90, 0.99, r);
#else
float down = smoothstep(0.05, 0.30, -p.y / max(d, 1.0));
float sea = 0.0;
#ifndef NO_SKY_WORLD
if (water) sea = (1.0 - smoothstep(0.7, 2.6, abs(p.y + cameraPosition.y - 62.9))) * smoothstep(0.012, 0.045, -p.y / max(d, 1.0));
#endif
return smoothstep(mix(mix(1.03, 0.90, down), 0.62, sea), mix(1.08, 0.99, max(down, sea)), r);
#endif
}
float worldEdgeFade(vec3 p) { return worldEdgeFade(p, false); }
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
vec3 viewDirToWorld(vec3 d) { return mat3(gbufferModelViewInverse) * d; }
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
const vec3 STRIKE_COLOR = vec3(0.66, 0.77, 1.0);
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
const vec4 REGION_MS = vec4(256.0, 512.0, 32.0, 32.0);
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
const vec4 REGION_SKYA = vec4( 0.0, 576.0, 256.0, 192.0);
const vec4 REGION_SKYB = vec4(256.0, 576.0, 256.0, 192.0);
vec4 atlasSample(vec4 region, vec2 p) {
vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
const float ATM_RG = 6371.0;
const float ATM_RT = 6471.0;
const vec3 ATM_RAYLEIGH = vec3(5.802e-3, 13.558e-3, 33.1e-3);
const vec3 SUN_IRRADIANCE = vec3(1.0, 0.985, 0.965) * PI;
const vec3 MOON_IRRADIANCE = vec3(0.62, 0.76, 1.0) * PI * 0.012;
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
float phaseAirMie(float c) {
float p = mix(phaseCS(c, 0.74), phaseHG(c, 0.93), 0.06);
return p / (1.0 + p * (1.0 / 2.6));
}
float atmHorizonCos(float r) {
float s = ATM_RG / r;
return -sqrt(max(1.0 - s * s, 0.0));
}
vec3 atmMultiScatter(float h, float muS) {
vec2 p = vec2(muS * 0.5 + 0.5, saturate(h / (ATM_RT - ATM_RG)));
return atlasSample(REGION_MS, p).rgb;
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
vec3 atmSkyGain(float muS) {
float dip = clamp(-muS, 0.0, 0.15);
vec3 blueHour = mix(vec3(1.0), vec3(0.58, 0.92, 1.22), smoothstep(0.015, 0.10, dip));
return SKY_BRIGHTNESS * exp(30.0 * dip) * blueHour;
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
struct SH1 { vec3 c0; vec3 c1; vec3 c2; vec3 c3; };
const int STATE_ENV_SH = 0;
const int STATE_LIGHT = 4;
const int STATE_RIDGE = 8;
const int STATE_VOID = 11;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
float amidLamps() { return saturate(texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(STATE_EXPOSURE, 0), 0).a * 2.0 - 2.0); }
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
uniform sampler3D cloudBaseTex;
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
const float WATER_CAUSTIC_MAX = 6.000000;
#ifndef VOXY_PATCH
uniform sampler3D waterTex;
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
#ifndef AIR_DAY_SCALE
#define AIR_DAY_SCALE 2.0
#endif
const float AIR_SCALE = 3.5;
float hazeScale() {
float day = smoothstep(0.10, 0.42, gSunDir.y), up = smoothstep(-0.12, 0.02, gSunDir.y);
return mix(mix(2.0, mix(6.0, AIR_DAY_SCALE, day), up), 7.5, rainStrength);
}
#ifndef AIR_ALPHA
#define AIR_ALPHA 0.55
#endif
#ifndef AIR_CLEAR_NEAR
#define AIR_CLEAR_NEAR 0.50
#endif
const vec3 AIR_RAYLEIGH = ATM_RAYLEIGH * (1e-3 * AIR_SCALE);
const float AIR_HR = 8000.0 / 30.0;
const float AIR_DAMP_H = 32.0;
#define HAZE_MIX gHazeLayer.x
#define HAZE_H gHazeLayer.y
const float FOG_SEA_LEVEL = 62.0;
float rainAirMean() { return rainStrength * mix(0.0008, 0.0020, thunderStrength) * (1.0 - max(dryStorm, snowStorm)); }
const float RAIN_H = 110.0;
const float STORM_MIST_H = 32.0;
float stormMist() { return rainStrength * thunderStrength * 0.0055 * (1.0 - max(dryStorm, snowStorm)); }
const vec3 AIR_LAMBDA = vec3(680.0, 550.0, 440.0) / 550.0;
const float AIR_NEAR = 1200.0;
float airStretch(float t, float near_) { return mix(near_, 1.0, smoothstep(12.0, 140.0, t)) * AIR_NEAR / (AIR_NEAR + max(t, 0.0)); }
#ifndef AIR_NEAR_SUN
#define AIR_NEAR_SUN 0.75
#endif
float airNear(float cosSun) { return mix(AIR_CLEAR_NEAR, mix(AIR_NEAR_SUN, 0.52, smoothstep(0.30, 0.65, gLightDir.y)), smoothstep(0.30, 0.88, cosSun) * smoothstep(-0.04, 0.03, gLightDir.y)); }
float airDepth(float t0, float t1) { return AIR_NEAR * log((AIR_NEAR + max(t1, 0.0)) / (AIR_NEAR + max(t0, 0.0))); }
vec2 airProfile(float h) {
return vec2(exp(-max(h, -8.0) / AIR_HR), exp(-max(h - HAZE_MIX, 0.0) / HAZE_H));
}
float layerPath(float y, float mu, float t, float h0, float H) {
if (abs(mu) < 1e-4) return t * exp(-max(y - h0, 0.0) / H);
float sc = (h0 - y) / mu;
float below, a = 0.0, b = t;
if (mu > 0.0) { below = clamp(sc, 0.0, t); a = below; }
else { below = t - clamp(sc, 0.0, t); b = t - below; }
float above = b > a ? H / mu * (exp(-(y + mu * a - h0) / H) - exp(-(y + mu * b - h0) / H)) : 0.0;
return below + max(above, 0.0);
}
vec3 airVisibility() { return gAirVis; }
#ifndef AIR_GLOW
#define AIR_GLOW 0.95
#endif
vec3 airSunTint() {
float s = (1.0 - smoothstep(0.16, 0.72, gSunDir.y)) * smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - rainStrength);
float low = (1.0 - smoothstep(0.10, 0.45, gSunDir.y)) * s;
float gold = (1.0 - smoothstep(0.30, 0.98, gSunDir.y)) * smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - rainStrength);
return mix(vec3(1.0), vec3(1.20, 1.0, 0.66), max(gold, s)) * mix(1.0, AIR_GLOW, s) * mix(1.0, 1.10, low);
}
struct Haze {
vec3 ext;
vec3 sca;
vec3 tint;
float humid;
};
Haze hazeNow() {
vec3 a = airVisibility();
float ext550 = max(3.912 / a.x - ATM_RAYLEIGH.g, 0.004) * 1e-3 * hazeScale() * (FOG_DENSITY * M_HAZE);
Haze h;
h.ext = ext550 * pow(AIR_LAMBDA, vec3(-a.y * mix(AIR_ALPHA, 1.15, smoothstep(0.38, 0.85, gSunDir.y) * (1.0 - rainStrength))));
h.tint = mix(vec3(1.0), vec3(1.0, 0.88, 0.70), inDesert * 0.8);
h.sca = h.ext * a.z * h.tint;
h.humid = saturate(14.0 / a.x);
return h;
}
float dampNow(Haze hz) { return mix(0.00045, 0.00130, hz.humid) * mix(0.55, 0.03, smoothstep(0.10, 0.42, gSunDir.y)) * gDayFactor * (1.0 - rainStrength); }
struct FogMedium {
vec3 scaR;
vec3 scaH;
vec3 extH;
float scaM;
float extM;
vec3 tint;
};
#ifdef FAR_TERRAIN
float farAir(float t) { return smoothstep(1400.0, 4200.0, t); }
#else
float farAir(float t) { return 1.0; }
#endif
float fogMistAmount() {
float t = float(worldTime);
float dawn = smoothstep(21500.0, 23600.0, t) + (1.0 - smoothstep(100.0, 1400.0, t)) * step(t, 12000.0);
float dusk = smoothstep(11400.0, 12800.0, t) * (1.0 - smoothstep(13600.0, 16000.0, t)) * 0.25;
float night = smoothstep(13000.0, 15000.0, t) * (1.0 - smoothstep(21500.0, 23000.0, t)) * 0.20;
return saturate(max(dawn, max(dusk, night))) * (MORNING_MIST * M_MIST) * (1.0 - rainStrength);
}
#ifndef VALLEY_AIR
#define VALLEY_AIR 1.0
#endif
const float VALLEY_H = 11.0;
float rainRoof(vec3 p) { return 0.0; }
float valleyFloor() {
return min(clamp(cameraPosition.y - 14.0, 63.0, 84.0), cameraPosition.y - 2.0);
}
float valleyAir(Haze hz) {
float t = float(worldTime);
float dawn = smoothstep(22200.0, 23500.0, t) + (1.0 - smoothstep(800.0, 3300.0, t)) * step(t, 12000.0);
float gold = smoothstep(9300.0, 11700.0, t) * (1.0 - smoothstep(12600.0, 13900.0, t)), night = smoothstep(12900.0, 14500.0, t) * (1.0 - smoothstep(21500.0, 23000.0, t));
float a = max(max(0.0044 * dawn, 0.0030 * gold), max(0.0016 * night, 0.00055));
return a * VALLEY_AIR * mix(0.75, 1.25, hz.humid) * (1.0 - rainStrength) * (1.0 - 0.85 * inDesert) * (FOG_DENSITY * M_HAZE);
}
float valleyNear(float t) { return smoothstep(18.0, 175.0, t); }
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
vec3 skylitAir(float t, vec3 amb, float cosSun, float sunny) {
float day = smoothstep(-0.10, 0.08, gSunDir.y), high = smoothstep(0.35, 0.85, gSunDir.y);
t = t * t / (t + 18.0);
vec3 own = amb / max(luminance(amb), 1e-6);
vec3 hue = mix(own, SKYLIT_HUE / luminance(SKYLIT_HUE), smoothstep(0.0, 0.16, gSunDir.y));
hue = mix(hue, SKYLIT_SUN / luminance(SKYLIT_SUN), 0.66 * (1.0 - max(litAgainst(cosSun), 0.85 * inJungle)) * sunny * smoothstep(0.02, 0.20, gSunDir.y) * (1.0 - smoothstep(220.0, 700.0, t)));
return hue * (mix(1.0, SKYLIT_AHEAD, smoothstep(-0.10, 0.85, cosSun)) / max(stateFetch(STATE_EXPOSURE).r, 0.25)) * (SKYLIT * (1.0 + 1.1 * inJungle) * SKYLIT_REACH * (1.0 - exp(-t / SKYLIT_REACH)) * day * mix(0.55, 1.0, smoothstep(0.15, 0.50, gSunDir.y)) * mix(1.0, 0.72, high) * AIR_BODY * M_AIR * (1.0 - 0.75 * rainStrength));
}
#ifndef AIR_SEA
#define AIR_SEA 1.0
#endif
vec3 airHue(float cosSun) {
float w = AIR_SEA * saturate(inJungle) * gDayFactor * (1.0 - rainStrength) * smoothstep(0.26, 0.50, gSunDir.y);
return mix(vec3(1.0), mix(vec3(0.66, 0.99, 1.16), vec3(0.64, 1.07, 0.84), smoothstep(-0.20, 0.70, cosSun)), w);
}
float bodyAir() {
float low = smoothstep(-0.12, 0.03, gSunDir.y) * (1.0 - smoothstep(0.38, 0.72, gSunDir.y));
return mix(BODY_NOON * gDayFactor, BODY_LOW, low) * AIR_BODY * M_AIR * (1.0 - rainStrength) * (1.0 - 0.6 * inDesert) + BODY_TROPIC * airTropic() * mix(0.25, 1.0, gDayFactor);
}
float bodyAt(vec3 q, float t, float floorY) {
float n = noise2(q.xz * 0.019 + vec2(q.y * 0.031, 0.0) + vec2(gTime * 0.011, -gTime * 0.007)) * 0.60
+ noise2(q.xz * 0.053 + vec2(0.0, q.y * 0.083) - vec2(gTime * 0.017, gTime * 0.012)) * 0.40;
return smoothstep(0.5, 10.0, t) * exp(-t / BODY_REACH) * exp2(-max(q.y - floorY, 0.0) / BODY_HIGH) * (0.10 + 4.2 * n * n * n);
}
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
float litAt(vec3 q, float t, float floorY) {
float h = max(q.y - floorY, 0.0), n = noise2(q.xz * 0.021 + vec2(gTime * 0.009, q.y * 0.045 - gTime * 0.006));
return (0.76 * exp2(-max(h - 1.5, 0.0) / LIT_HIGH) + 0.24 * exp2(-h / 46.0)) * smoothstep(LIT_FROM, LIT_FULL, t) * exp(-t / LIT_REACH) * (0.62 + 0.76 * n);
}
vec4 biomeAir() {
#ifdef BIOME_AIR
vec4 a = vec4(0.58, 0.70, 0.46, 1.0) * (inSwamp * 0.0062)
+ vec4(0.80, 0.94, 0.80, 1.0) * (inJungle * (0.0016 + 0.0026 * soak))
+ vec4(0.60, 0.70, 0.86, 1.0) * (inDarkForest * 0.0034)
+ vec4(0.86, 0.87, 0.90, 1.0) * (inPaleGarden * 0.0075);
return vec4(a.rgb / max(a.a, 1e-7), a.a);
#else
return vec4(0.0);
#endif
}
FogMedium fogMedium(vec3 worldPos, float mist, Haze hz, float rainHere, float roofed) {
float h = worldPos.y - FOG_SEA_LEVEL;
vec2 pr = airProfile(h);
FogMedium m;
m.scaR = AIR_RAYLEIGH * pr.x;
m.scaH = hz.sca * pr.y;
m.extH = hz.ext * pr.y;
m.scaM = 0.0;
m.extM = 0.0;
m.tint = vec3(1.0);
float outside = 1.0 - eyeIndoors() * (1.0 - smoothstep(5.0, 16.0, length(worldPos - cameraPosition))), falls = outside;
#ifdef RAIN_ROOF_MAP
falls *= 1.0 - roofed;
outside *= 1.0 - roofed * eyeIndoors();
#else
outside *= 1.0 - inCave * eyeIndoors();
falls = outside;
#endif
if (mist > 0.001) {
vec3 q = worldPos * 0.011 + vec3(gTime * 0.012, 0.0, gTime * 0.007);
float n = noise2(q.xz + q.y * 0.6) * 0.6 + noise2(q.xz * 2.3 + 7.1 - q.y) * 0.4;
float d = mist * 0.0062 * exp(-max(h, 0.0) / 12.0) * (0.12 + 2.6 * n * n * n) * outside;
float top = 15.0 + 17.0 * noise2(worldPos.xz * 0.0046 + vec2(gTime * 0.004, 11.0));
d += mist * 0.0032 * (1.0 - smoothstep(top - 12.0, top + 9.0, h)) * (0.45 + 0.9 * n) * gGolden * outside;
m.scaM += d;
m.extM += d;
}
#ifdef VOLUMETRIC_AIR
float damp = dampNow(hz);
if (damp > 0.0) {
vec3 q = worldPos * vec3(0.0085, 0.020, 0.0085) + vec3(gTime * 0.008, -gTime * 0.002, gTime * 0.005);
float n = noise2(q.xz + q.y) * 0.62 + noise2(q.xz * 2.7 - q.y * 1.6 + 9.0) * 0.38;
float d = AIR_BODY * M_AIR * damp * exp(-max(h - 2.0, 0.0) / AIR_DAMP_H) * (0.15 + 2.6 * n * n * n);
m.scaM += d * 0.97;
m.extM += d;
}
#endif
vec4 air = biomeAir();
if (air.a > 1e-5) {
vec3 q = worldPos * 0.017 + vec3(gTime * 0.010, 0.0, gTime * 0.016);
float n = noise2(q.xz + q.y * 0.8) * 0.6 + noise2(q.xz * 2.6 + 3.1 - q.y * 1.3) * 0.4;
float d = air.a * exp(-max(h - 4.0, 0.0) / 22.0) * (0.25 + 1.9 * n * n);
m.tint = mix(m.tint, air.rgb, d / max(d + m.scaM, 1e-7));
m.scaM += d * 0.93;
m.extM += d;
}
if (rainStrength > 0.001) {
vec2 q = worldPos.xz * 0.0042 + vec2(gTime * 0.020, gTime * 0.011);
float n = noise2(q) * 0.65 + noise2(q * 2.7 + 13.0) * 0.35;
float curtain = smoothstep(0.32, 0.72, n);
float under = (1.0 - smoothstep(CLOUD_ALTITUDE - 30.0, CLOUD_ALTITUDE + 20.0, worldPos.y)) * exp(-max(worldPos.y - FOG_SEA_LEVEL, 0.0) / RAIN_H);
float d = rainStrength * mix(mix(0.00030, 0.0009, thunderStrength), mix(0.0034, 0.0050, thunderStrength), curtain * curtain) * under * rainHere;
d += stormMist() * mix(0.55, 1.55, curtain) * exp(-max(worldPos.y - FOG_SEA_LEVEL, 0.0) / STORM_MIST_H);
d += rainStrength * 0.0007 * (0.4 + 1.2 * n * n) * exp(-max(worldPos.y - FOG_SEA_LEVEL, 0.0) / 12.0);
d *= (1.0 - max(dryStorm, snowStorm)) * falls;
m.scaM += d * 0.93;
m.extM += d;
}
#if defined SANDSTORMS || defined BLIZZARDS
float gale = 0.0;
#ifdef SANDSTORMS
gale = max(gale, dryStorm);
#endif
#ifdef BLIZZARDS
gale = max(gale, snowStorm);
#endif
if (gale > 0.005) {
vec3 q = worldPos * vec3(0.013, 0.030, 0.013) - vec3(gTime * 0.62, gTime * 0.03, gTime * 0.21);
float n = noise2(q.xz + q.y) * 0.60 + noise2(q.xz * 2.9 - q.y * 1.7 + 5.0) * 0.40;
float wall = noise2(worldPos.xz * 0.0031 - vec2(gTime * 0.14, gTime * 0.05));
bool sand = dryStorm > snowStorm;
float d = gale * (0.2 + 2.2 * n * n) * mix(0.55, 1.6, wall) * mix(0.0025, 0.0150, sand ? 1.0 : 0.0);
d *= exp(-max(h - 8.0, 0.0) / (sand ? 62.0 : 48.0)) * outside;
vec3 c = sand ? vec3(1.0, 0.66, 0.34) : vec3(0.74, 0.84, 1.0);
m.tint = mix(m.tint, c, d / max(d + m.scaM, 1e-6));
m.scaM += d * (sand ? 0.93 : 0.98);
m.extM += d;
}
#endif
return m;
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
#if defined VOXEL_LIGHT && !defined VOXEL_WRITER && !defined VOXEL_FLOOD
uniform sampler3D floodTexA;
vec3 voxelLight(vec3 p) {
vec3 c = voxelCoord(p);
float f = voxelFade(c);
return f > 0.0 ? textureLod(floodTexA, c / vec3(VOX_SIZE), 0.0).rgb * f : vec3(0.0);
}
#endif
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
const int SHORE_N = 192;
const int SHORE_PAGES = 3;
#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D shoreTexA;
vec4 shoreTexel(vec2 xz) { return texelFetch(shoreTexA, clamp(ivec2(floor(xz + cameraPositionFract.xz)) + SHORE_N / 2, ivec2(0), ivec2(SHORE_N - 1)), 0); }
vec4 shorePage(vec2 xz, int page) {
vec2 p = clamp((xz + cameraPositionFract.xz) / float(SHORE_N) + 0.5, 0.5 / float(SHORE_N), 1.0 - 0.5 / float(SHORE_N));
return textureLod(shoreTexA, vec2(p.x, (p.y + float(page)) / float(SHORE_PAGES)), 0.0);
}
float broadWater(vec2 xz) { return smoothstep(23.0, 34.0, shorePage(xz, 0).g); }
#ifdef SPRAY_SHADOW
vec4 fogShadow(vec3 p, out float waterDepth);
#endif
#endif
#ifdef NO_SKY_WORLD
const float LAVA_LEVEL = 31.9;
const vec3 LAVA_LIGHT = vec3(1.0, 0.27, 0.052);
vec3 hellMix(vec3 wastes, vec3 crimson, vec3 warped, vec3 soul, vec3 basalt) {
float w = max(1.0 - inCrimson - inWarped - inSoul - inBasalt, 0.0);
return wastes * w + crimson * inCrimson + warped * inWarped + soul * inSoul + basalt * inBasalt;
}
float hellMix1(float wastes, float crimson, float warped, float soul, float basalt) {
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
float dimFogDensity() { return 0.0026; }
vec3 lavaGlow(float worldY) {
float h = max(worldY - LAVA_LEVEL, 0.0);
return LAVA_LIGHT * (0.150 * exp(-h / 24.0) + 0.040 * exp(-h / 80.0));
}
float smokeBelly(vec2 xz) {
vec2 q = xz + gTime * vec2(1.3, 0.5);
return mix(122.0, 64.0, smoothstep(0.24, 0.72, noise2(q * 0.0074 + 3.0) * 0.64 + noise2(q * 0.0190 + 9.0) * 0.36));
}
float hellSmoke(vec3 w, bool fine) {
float t = gTime, h = w.y - LAVA_LEVEL;
if (h < -1.0 || w.y > 128.0) return 0.0;
float d = 0.0;
float belly = smokeBelly(w.xz);
float roof = smoothstep(belly - 13.0, belly + 17.0, w.y);
if (roof > 0.0) {
vec4 b = textureLod(cloudBaseTex, vec3(w.x + t * 1.3, w.z + t * 0.5, w.y * 1.25 - t * 0.45) / 120.0, 0.0);
float lump = b.r * 0.42 + b.g * 0.58;
d = saturate((lump - mix(0.80, 0.30, roof)) * 4.6);
if (fine && d > 0.0 && d < 0.98) {
vec4 f = textureLod(cloudBaseTex, vec3(w.x + t * 2.1, w.z + t * 0.9, w.y - t * 1.4) / 37.0 + lump * 0.30, 0.0);
float curl = 1.0 - saturate((f.b * 0.6 + f.r * 0.4 - 0.18) / 0.58);
d = saturate(d - curl * curl * 1.25 * (1.0 - d));
}
}
vec2 foot = w.xz - vec2(0.88, 0.47) * h * h * 0.0046;
const float CELL = 104.0;
vec2 cell = floor(foot / CELL);
vec3 r = hash33(vec3(cell, 11.0));
if (r.z < 0.62) {
vec2 axis = foot - (cell + 0.5 + (r.xy - 0.5) * 0.44) * CELL;
axis += (noise2v(vec2(h * 0.045 - t * 0.12, r.x * 50.0)) - 0.5) * (3.0 + h * 0.16);
float R = mix(5.0, 8.5, r.y) + h * 0.17;
float q = length(axis) / R;
if (q < 1.75) {
vec4 b = textureLod(cloudBaseTex, vec3(foot.x, foot.y, h * 0.80 - t * 3.4) / 46.0, 0.0);
float lump = b.g * 0.60 + b.r * 0.40;
float c = saturate((1.05 - q + (lump - 0.5) * 2.3) * 2.2);
if (fine && c > 0.0 && c < 0.98) {
vec4 f = textureLod(cloudBaseTex, vec3(foot.x, foot.y, h - t * 6.0) / 19.0 + lump * 0.25, 0.0);
float curl = 1.0 - saturate((f.b * 0.55 + f.r * 0.45 - 0.18) / 0.58);
c = saturate(c - curl * curl * 1.05 * (1.0 - c));
}
d = max(d, c * smoothstep(0.0, 6.0, h) * (0.55 + 0.45 * exp(-h / 40.0)));
}
}
return d * 0.135 * hellMix1(1.0, 0.80, 0.65, 0.70, 1.15) * NETHER_SMOKE;
}
vec3 smokeLight(vec3 w, vec3 p, float own) {
float below = hellSmoke(w - vec3(0.5, 3.0, 0.2), true) * 5.0 + hellSmoke(w - vec3(1.2, 9.0, 0.6), false) * 8.0 + hellSmoke(w - vec3(2.0, 22.0, 1.0), false) * 16.0;
float h = max(w.y - LAVA_LEVEL, 0.0);
float fire = (0.88 * exp(-below * 1.05) + 0.12 * exp(-below * 0.25)) * (0.10 + 0.95 * exp(-h / 30.0) + 1.0 * exp(-h / 9.0));
fire *= 0.25 + 1.5 * smoothstep(0.30, 0.74, noise2(w.xz * 0.0105 + 57.0));
vec3 J = LAVA_LIGHT * fire * hellMix1(0.340, 0.260, 0.110, 0.100, 0.200) + dimAmbient() * 0.070 + dimFogRadiance() * 0.050;
float vein = noise2(w.xz * 0.034 + vec2(w.y * 0.045, gTime * 0.020)) * 0.6 + noise2(w.zx * 0.079 - vec2(gTime * 0.035, w.y * 0.06)) * 0.4;
J += LAVA_LIGHT * 0.10 * pow(saturate(1.0 - abs(vein - 0.50) * 9.0), 2.0) * smoothstep(0.060, 0.130, own) * smoothstep(60.0, 80.0, w.y) * (1.0 - 0.85 * (inSoul + inWarped + 0.7 * inBasalt));
if (gStrike > 0.01) {
vec3 s = p - gStrikePos;
float r2 = dot(s, s);
J += HELL_STRIKE * gStrike * (2.2 / (1.0 + r2 / 420.0) + 0.36 / (1.0 + r2 / 5200.0));
}
return J;
}
float hellHaze(vec3 w) {
float h = max(w.y - LAVA_LEVEL, 0.0);
float n = noise2(w.xz * 0.021 + vec2(gTime * 0.020, w.y * 0.017)) * 0.6 + noise2(w.xz * 0.057 - vec2(w.y * 0.030, gTime * 0.041)) * 0.4;
float d = dimFogDensity() * (0.45 + 1.5 * n * n) * hellMix1(1.0, 1.35, 1.10, 1.10, 1.45);
return d * (0.85 + 0.30 * exp(-h / 9.0));
}
#endif
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex1;
#if defined CLOUDS && defined SUN_SHAFTS
uniform sampler2D colortex6;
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
/* RENDERTARGETS: 7,11 */
layout(location = 0) out vec4 fogScatter;
layout(location = 1) out vec4 fogTrans;
const float FOG_SCALE = 0.5;
#ifndef AIR_SHINE
#define AIR_SHINE 2.0
#endif
#ifndef BEAM_CONTRAST
#define BEAM_CONTRAST 0.62
#endif
#ifndef EMBER_AIR
#define EMBER_AIR 0.0082
#endif
float emberAir(vec3 w, float t) {
float h = max(w.y - LAVA_LEVEL, 0.0);
float n = noise2(w.xz * 0.024 + vec2(w.y * 0.041 - gTime * 0.029, gTime * 0.015)) * 0.62 + noise2(w.xz * 0.071 - vec2(gTime * 0.043, w.y * 0.093)) * 0.38;
return EMBER_AIR * (0.12 + 3.0 * n * n * n) * (0.48 + 0.75 * exp(-h / 18.0)) * smoothstep(10.0, 48.0, t) * hellMix1(1.0, 0.85, 0.36, 0.28, 0.70) * AIR_BODY * M_AIR;
}
vec3 emberLight(vec3 w, float sight) {
float h = max(w.y - LAVA_LEVEL, 0.0);
return dimFogRadiance() * hellMix1(1.05, 1.15, 1.20, 1.10, 1.15)
+ lavaGlow(w.y) * (0.18 + 1.00 * exp(-h / 14.0)) * mix(0.18, 1.50, sight) * hellMix1(1.0, 0.60, 0.18, 0.12, 0.45) * vec3(1.0, 1.02, 1.04);
}
void main() {
fogScatter = vec4(0.0);
fogTrans = vec4(1.0);
#ifdef VOLUMETRIC_FOG
vec2 region = ceil(viewSize() * FOG_SCALE);
if (any(greaterThanEqual(gl_FragCoord.xy, region))) return;
initGlobals();
vec2 uv = gl_FragCoord.xy / region;
#ifdef FAR_TERRAIN
ivec2 p0 = clamp(ivec2(floor(uv * viewSize() - 0.5)), ivec2(0), ivec2(viewSize()) - 2);
float depth = min(min(sceneDepth0(p0), sceneDepth0(p0 + ivec2(1, 0))), min(sceneDepth0(p0 + ivec2(0, 1)), sceneDepth0(p0 + ivec2(1, 1))));
#else
vec4 dg = textureGather(depthtex0, uv, 0);
float depth = min(min(dg.x, dg.y), min(dg.z, dg.w));
#endif
bool sky = depth >= SKY_DEPTH;
vec3 viewPos = screenToView(uv, depth);
vec3 rd = viewDirToWorld(normalize(viewPos));
float dist = sky ? 1e6 : length(viewPos);
if (depth < 0.56) dist = 0.0;
vec3 L = gLightDir;
vec3 lightIrr = stateFetch(STATE_LIGHT) * PI * mix(2.4, 1.0, gDayFactor);
SH1 envSH = stateEnvSH();
vec3 ambMean = envSH.c0 * 0.282095;
vec3 ambShade = ambMean * gShadeTint;
float cosT = dot(rd, L);
vec4 noise = blueNoise(gl_FragCoord.xy);
float open = sky ? 1.0 : 0.0;
float depthOut = sky ? 60000.0 : dist;
#if defined FAR_TERRAIN && !defined NO_SKY_WORLD
if (sky && rd.y < -1e-4 && isEyeInWater == 0) {
float ts = max(cameraPosition.y - 62.9, 1.2) / -rd.y, o = farAir(ts);
if (o < 1.0) { dist = ts; sky = false; open = o; depth = 0.99; }
}
else
#endif
#ifndef NO_SKY_WORLD
if (!sky && depth >= 0.56 && isEyeInWater == 0) open = worldEdgeFade(rd * dist, textureLod(depthtex0, uv, 0.0).r < textureLod(depthtex1, uv, 0.0).r - 1e-7);
#endif
vec3 S = vec3(0.0);
vec3 T = vec3(1.0);
float airLit = 0.0, airAll = 1e-3;
float lampAir = 0.0;
if (isEyeInWater == 1) {
float maxD = min(dist, 72.0);
float skyOver = float(eyeBrightnessSmooth.y) / 240.0;
#ifdef SHORE_ON
gBroad = broadWater(vec2(0.0));
float over = shoreTexel(vec2(0.0)).b - 999.1 - cameraPosition.y;
float ground = texelFetch(shoreTexA, ivec2(SHORE_N / 2, SHORE_N / 2 + 2 * SHORE_N), 0).r;
if (over > 0.0 && (over < ground + 1.0 || ground > 23.5)) skyOver = saturate(skyOver + over / 15.0) * (1.0 - smoothstep(22.0, 46.0, over));
#endif
const int N = VL_STEPS;
float phase = waterPhase(cosT);
vec3 scat = WATER_SCATTER * 1.35;
float prev = 0.0;
for (int i = 0; i < N; i++) {
float a1 = float(i + 1) / float(N);
float t1 = maxD * a1 * a1;
float t = mix(prev, t1, noise.x);
float dt = t1 - prev;
prev = t1;
vec3 p = rd * t;
float wd;
vec3 sun = sunInWater(p, L, lightIrr, 1.0, wd);
vec3 amb = ambShade * exp(-WATER_EXT * max(wd, 0.0) * max(L.y, 0.25) * 1.4) * skyOver;
vec3 Sin = scat * (sun * phase + amb);
vec3 Tstep = exp(-WATER_EXT * dt);
S += T * Sin * (1.0 - Tstep) / WATER_EXT;
T *= Tstep;
}
T = exp(-WATER_EXT * dist);
if (sky) T = vec3(0.0);
}
#ifdef NO_SKY_WORLD
else {
float maxN = min(dist, 300.0);
const int NN = 3 * VL_STEPS + 16;
vec3 air = dimFogRadiance();
float inside = mix(1.0, 0.30, smoothstep(66.0, 92.0, cameraPosition.y));
float t = 0.0, stride = 3.0;
bool dense = false;
for (int i = 0; i < NN && t < maxN; i++) {
stride = (dense ? 2.6 : 6.5) * (1.0 + t * 0.011) * (44.0 / float(NN) + 0.20);
float dt = min(stride, maxN - t);
vec3 p = rd * (t + dt * noise.x), w = p + cameraPosition;
t += dt;
float smoke = hellSmoke(w, true) * inside * smoothstep(0.5, 9.0, t);
dense = smoke > 1e-4;
float haze = hellHaze(w), ember = emberAir(w, t);
float ext = smoke + haze + ember;
float sight = lavaSight(p, 1.6);
vec3 J = (air * mix(0.45, 0.85, sight) + lavaGlow(w.y) * (0.045 + 0.32 * exp(-max(w.y - 32.0, 0.0) / 9.0)) * mix(0.04, 2.3, sight)) * haze;
if (dense) J += smokeLight(w, p, smoke) * smoke * mix(0.30, 1.0, sight);
J += emberLight(w, sight) * ember;
float Ts = exp(-ext * dt);
S += T * J / max(ext, 1e-7) * (1.0 - Ts);
T *= Ts;
if (T.x < 0.012) break;
}
#ifdef FAR_TERRAIN
if (!sky && dist > maxN + 1.0) {
float left = dist - maxN;
vec3 mid = rd * (maxN + left * 0.5) + cameraPosition;
float ext = (hellHaze(mid) + hellHaze(mid - rd * (left * 0.3)) + hellHaze(mid + rd * (left * 0.3))) / 3.0 + emberAir(mid, 100.0) * 0.35, Ts = exp(-ext * left);
S += T * air * (0.65 * (1.0 - Ts));
T *= Ts;
}
#endif
}
#else
else {
Haze hz = hazeNow();
float mist = fogMistAmount();
float far2 = max(far, 96.0);
float skyD = mist > 0.01 || rainStrength > 0.01 || biomeAir().a > 1e-5 ? 700.0 : 0.0;
#ifdef VOLUMETRIC_AIR
skyD = max(skyD, mix(700.0, 220.0, smoothstep(0.05, 0.30, rd.y)));
if (rd.y >= 0.28 && eyeIndoors() > 0.02) skyD = max(skyD, 90.0);
#endif
if (rd.y < -1e-4) skyD = mix(min(skyD, max(cameraPosition.y - 62.9, 1.2) / -rd.y), skyD, smoothstep(0.15, 0.60, stateFetch(STATE_VOID).r));
float landD = min(dist, max(far2 * 3.0, worldFar()));
float maxD = sky ? skyD : mix(landD, max(landD, skyD), open);
if (maxD > 0.5) {
const int N = VL_STEPS;
float pR = phaseRayleigh(cosT);
vec3 pH = phaseAirMie(cosT) * airSunTint();
float pM = mix(phaseHG(cosT, 0.86), phaseHG(cosT, -0.30), 0.10);
float pM2 = 0.5 * phaseHG(cosT, 0.43) + 0.25 * phaseHG(cosT, 0.21);
vec3 Lv = worldDirToView(L);
float litHere = ridgeShadow(vec3(0.0), L), litThere = sky ? 1.0 : (dist > shadowDistance * 0.8 ? farShadow(viewPos, Lv, noise.z, 0.0) : ridgeShadow(rd * dist, L));
bool sunIsLight = dot(L, gSunDir) > 0.0;
vec3 gain = sunIsLight ? atmSkyGain(gSunDir.y) : vec3(1.0);
vec3 Ed = lightIrr * gain;
vec3 Etop = sunIsLight ? SUN_IRRADIANCE * atmSkyGain(gSunDir.y) : MOON_IRRADIANCE * gMoonPhaseLit;
vec3 ms = atmMultiScatter(max(cameraPosition.y - 63.0, 0.0) * 0.001, L.y) * Etop * (1.0 - rainStrength * mix(0.65, 1.0, thunderStrength));
vec3 aside = sunIsLight ? sunSide(cosT, 1.0, gSunDir.y) : vec3(1.0);
ms *= aside;
float nearD = min(maxD, max(shadowDistance * 1.15, 260.0));
if (sky && rd.y < -1e-4) nearD = min(nearD, max(cameraPosition.y - 62.9, 1.2) / -rd.y);
float thinHere = airNear(cosT);
int NS = clamp(int(float(N) * sqrt(nearD / 128.0) + 0.5), min(16, N), N);
float airBase = max(cameraPosition.y - 82.0, 0.0) * smoothstep(0.15, 0.60, stateFetch(STATE_VOID).r);
float dusty = eyeIndoors() * (1.0 - inCave) * gDayFactor * (DUST_STRENGTH * M_DUST);
if (dusty > 0.01) dusty *= mix(1.0, 0.24, saturate(luminance(sampleShadowSimple(vec3(0.0, 0.3, 0.0)).rgb)));
float pDust = mix(phaseHG(cosT, 0.72), phaseHG(cosT, 0.08), 0.46);
vec3 gold = airSunTint();
gold = mix(vec3(1.0), gold / luminance(gold), 0.70 * (1.0 - rainStrength));
float vale = valleyAir(hz) * (1.0 - eyeIndoors()) * (1.0 - 0.80 * open * smoothstep(0.0, 0.035, -rd.y)), valeY = valleyFloor();
#ifdef VOLUMETRIC_AIR
float body = bodyAir() * (1.0 - eyeIndoors()) * (1.0 - inCave) * (sky ? mix(1.0, 0.30, smoothstep(-0.005, 0.085, rd.y)) : 1.0);
float pB = mix(phaseHG(cosT, 0.76), phaseHG(cosT, 0.30), 0.42);
pB = pB / (1.0 + BODY_KNEE * pB);
vec3 bodySun = Ed * mix(vec3(1.0), gold, BODY_GOLD) * pB;
vec3 bodySky = BODY_SKY * (luminance(ambMean) * mix(0.6, 1.5, smoothstep(-0.45, 0.35, rd.y)));
float lit = litAir() * (1.0 - litAgainst(cosT)) * (1.0 - eyeIndoors()) * (1.0 - inCave) * (sky ? mix(1.0, 0.26, smoothstep(-0.005, 0.07, rd.y)) * (1.0 - smoothstep(0.08, 0.36, rd.y)) : 1.0);
vec3 litSun = litSunlight(Ed, cosT), litSky = litSkylight(ambMean);
#else
const float body = 0.0, lit = 0.0;
#endif
vec3 ambMist = ambMean;
{
float dusk = smoothstep(-0.22, -0.07, gSunDir.y) * (1.0 - smoothstep(0.05, 0.20, gSunDir.y)) * (1.0 - rainStrength);
if (dusk > 0.01) {
vec3 rim = atmSky(normalize(vec3(rd.x, 0.05 + 0.5 * max(rd.y, 0.0), rd.z)), gSunDir);
rim *= min(1.0, 3.0 * luminance(ambMean) / max(luminance(rim), 1e-6));
ambMist = mix(ambMean, rim, 0.72 * dusk);
}
}
{
vec3 cool = BODY_SKY / luminance(BODY_SKY) * luminance(ambMist) * 0.20;
ambMist = mix(ambMist, cool, 0.70 * gDayFactor * smoothstep(0.02, 0.16, gSunDir.y) * (1.0 - rainStrength));
}
float prev = 0.0, dustLit = 0.0, dustAll = 1e-4;
vec3 dustS = vec3(0.0);
for (int i = 0; i < NS; i++) {
float a1 = float(i + 1) / float(NS);
float t1 = nearD * a1 * a1;
float t = mix(prev, t1, noise.x);
float dt = t1 - prev;
prev = t1;
vec3 p = rd * t;
float rainHere = 1.0;
if (rainStrength > 0.01 && thunderStrength < 0.99)
rainHere = mix(1.0, 0.22, smoothstep(0.30, 0.85, cloudShadow(vec3(p.x, CLOUD_ALTITUDE - cameraPosition.y, p.z), L)) * (1.0 - thunderStrength));
FogMedium m = fogMedium(p + cameraPosition - vec3(0.0, airBase, 0.0), mist, hz, rainHere, mist > 0.001 || rainStrength > 0.001 ? rainRoof(p) : 0.0);
float clearAir = (1.0 - open) * airStretch(t, thinHere);
m.scaR *= clearAir;
m.scaH *= clearAir;
m.extH *= clearAir;
#ifdef VOLUMETRIC_AIR
{
float keep = mix(1.0, mix(thinHere, 1.0, smoothstep(12.0, 140.0, t)), gDayFactor * (1.0 - rainStrength) * (1.0 - mist));
m.scaM *= keep;
m.extM *= keep;
}
#endif
if (vale > 0.0 && t > 18.0) {
vec3 q = p + cameraPosition;
float n = noise2(q.xz * 0.0125 + vec2(gTime * 0.007, -gTime * 0.004)) * 0.62 + noise2(q.xz * 0.041 - vec2(gTime * 0.011, q.y * 0.05)) * 0.38;
float d = vale * valleyNear(t) * exp(-max(q.y - valeY - 7.0 * n, 0.0) / VALLEY_H) * (0.35 + 1.35 * n);
m.scaM += d * 0.98;
m.extM += d;
}
float here = 0.0;
if (body > 1e-5) {
here = body * bodyAt(p + cameraPosition, t, valeY);
m.extM += here * BODY_TAKES;
}
float shine = lit > 1e-6 ? lit * litAt(p + cameraPosition, t, valeY) : 0.0;
float wd;
vec4 sh = fogShadow(p, wd);
if (wd > 0.0) sh.rgb *= waterTransmittance(min(wd, 5.0));
float csh = cloudShadow(p, L);
{ float wa = dt * exp(-t / 110.0); airLit += sh.a * mix(csh, 1.0, 0.35) * wa; airAll += wa; }
#ifdef VOLUMETRIC_AIR
float through = mix(mix(cloudBeam(csh), csh, smoothstep(150.0, 450.0, t)), 1.0, 0.10 + 0.55 * smoothstep(300.0, 1400.0, t));
through = mix(through, csh * csh, rainStrength);
#else
float through = csh;
#endif
float ridge = mix(litHere, litThere, saturate(t / max(dist, 1.0)));
vec3 sun = Ed * sh.rgb * (through * ridge * (1.0 - 0.6 * rainStrength));
float beside = mix(1.0, sh.a, BEAM_CONTRAST * smoothstep(0.10, 0.85, cosT) * (1.0 - rainStrength));
vec3 Sin = sun * (m.scaR * pR + m.scaH * pH) + sun * gold * (m.scaM * pM) * m.tint;
Sin += (m.scaR + m.scaH) * (ms * mix(csh, 1.0, 0.45) * beside + ambMean * rainStrength);
Sin += sun * (m.scaH * pH) * (AIR_SHINE * smoothstep(0.72, 0.98, cosT) * (1.0 - rainStrength) * exp(-t / 260.0));
if (dusty > 0.01 && t < 230.0) {
vec3 q = (p + cameraPosition) * vec3(0.36, 0.30, 0.36) + vec3(gTime * 0.030, -gTime * 0.018, gTime * 0.021);
float swirl = noise2(q.xz + q.y * 0.83) * 0.55 + noise2(q.xz * 2.3 - q.y * 1.7 + 11.0) * 0.45, dust = dusty * 0.0215 * (0.25 + 1.6 * swirl * swirl) * exp(-t / 90.0) * (1.0 - exp(-t / 26.0));
float near = exp(-t / 60.0) * dt;
dustS += T * sun * (dust * pDust * dt) * vec3(1.00, 1.0, 0.99);
dustLit += sh.g * near;
dustAll += near;
m.extM += dust * 0.12;
}
float thick = 1.0 - exp(-m.extM * 60.0);
Sin += m.scaM * m.tint * (Ed * gold * (through * ridge * (1.0 - 0.6 * rainStrength) * thick * pM2) + ambMist * aside * beside);
#ifdef VOLUMETRIC_AIR
if (here > 0.0) Sin += here * (bodySun * sh.rgb * (through * ridge) + bodySky * mix(1.0, beside, 0.55));
if (shine > 0.0) Sin += shine * litTone(t) * (litSun * sh.rgb * (through * ridge) + litSky * (mix(0.38, 1.0, sh.a) * mix(1.0, beside, 0.40)));
#endif
if (gStrike > 0.01) {
vec3 sq = p - gStrikePos;
Sin += (m.scaM + m.scaH) * STRIKE_COLOR * gStrikeLand * (0.05 + 1.1 / (1.0 + dot(sq, sq) / 60000.0));
}
vec3 ext = max(m.scaR + m.extH + vec3(m.extM + shine * LIT_TAKES), vec3(1e-9));
vec3 Tstep = exp(-ext * dt);
S += T * Sin * (1.0 - Tstep) / ext;
T *= Tstep;
}
if (dusty > 0.01) S += dustS * mix(1.80, 0.12, smoothstep(0.26, 0.80, dustLit / dustAll));
if (maxD > nearD + 1.0) {
float len = maxD - nearD;
float y0 = cameraPosition.y - airBase + rd.y * nearD - FOG_SEA_LEVEL;
float stretch = airDepth(nearD, maxD) / max(len, 1.0);
float pathR = layerPath(y0, rd.y, len, 0.0, AIR_HR) * (1.0 - open) * stretch;
float pathH = layerPath(y0, rd.y, len, HAZE_MIX, HAZE_H) * (1.0 - open) * stretch;
float pathM = layerPath(y0, rd.y, len, 0.0, 12.0);
float pathV = layerPath(y0, rd.y, len, 2.0, AIR_DAMP_H) * stretch;
float cs = (cloudShadow(rd * (nearD + len * 0.2), L) + cloudShadow(rd * (nearD + len * 0.5), L) + cloudShadow(rd * (nearD + len * 0.85), L)) / 3.0;
float rainFar = mix(1.0, 0.22, smoothstep(0.30, 0.85, cs) * (1.0 - thunderStrength));
float tauM = pathM * mist * 0.0062 * 0.45
+ pathV * AIR_BODY * M_AIR * dampNow(hz) * 0.50
+ layerPath(cameraPosition.y + rd.y * nearD - valeY, rd.y, len, 3.5, VALLEY_H) * vale * 1.02
+ layerPath(y0, rd.y, len, 0.0, RAIN_H) * rainAirMean() * rainFar
+ layerPath(y0, rd.y, len, 0.0, STORM_MIST_H) * stormMist();
vec3 tauR = AIR_RAYLEIGH * pathR;
vec3 tauH = hz.ext * pathH;
vec3 scaH = hz.sca * pathH;
float through = mix(mix(cs, 1.0, 0.10 + 0.55 * smoothstep(300.0, 1400.0, nearD + len * 0.5)), cs * cs, rainStrength);
vec3 sunF = Ed * (through * litThere * (1.0 - 0.6 * rainStrength));
float msVis = mix(cs, 1.0, 0.45);
vec3 deckF = ambMean * rainStrength;
vec3 inF = tauR * (sunF * pR + ms * msVis + deckF) + scaH * (sunF * pH + ms * msVis + deckF)
+ tauM * 0.97 * (sunF * (pM + (1.0 - exp(-tauM / max(len, 1.0) * 60.0)) * pM2) + ambMist * aside);
vec3 tau = max(tauR + tauH + vec3(tauM), vec3(1e-7));
vec3 Tf = exp(-tau);
S += T * inF / tau * (1.0 - Tf);
T *= Tf;
}
}
}
#endif
#if defined VOLUMETRIC_AIR && !defined NO_SKY_WORLD
if (isEyeInWater == 0) {
float outside = sqr(saturate(float(eyeBrightnessSmooth.y) / 240.0)) * (1.0 - eyeIndoors()) * (1.0 - inCave);
if (outside > 0.002) {
float lit = mix(mix(SKYLIT_SHADE, 0.85, smoothstep(0.30, 0.70, gSunDir.y)), 1.0, max(saturate(airLit / airAll), open));
S += skylitAir(mix(min(dist, 4000.0), 90.0, open), ambMean, dot(rd, gSunDir), saturate(airLit / airAll) * (1.0 - open)) * (outside * lit);
}
}
#endif
#ifndef NO_SKY_WORLD
if (isEyeInWater == 0) S *= airHue(dot(rd, gSunDir));
#endif
#if defined CAVE_FOG && !defined NO_SKY_WORLD
if (inCave > 0.003 && isEyeInWater == 0) {
ivec2 at = ivec2(uv * viewSize());
float skySees = unpack2x8(texelFetch(colortex1, at, 0).a).y, depthBehind = texelFetch(depthtex1, at, 0).r;
if (!sky && depthBehind > depth) skySees += max(-rd.y * (length(screenToView(uv, depthBehind)) - dist), 0.0) / 15.0;
float beyond = max(open, smoothstep(0.30, 0.80, skySees));
float Tc = exp(-0.016 * min(dist, mix(400.0, 12.0, beyond)) * inCave * eyeIndoors());
S = S * Tc + vec3(0.42, 0.66, 1.0) * 0.0016 * MIN_LIGHT * (1.0 - Tc);
T *= Tc;
}
#endif
#if defined SUNBEAMS && !defined NO_SKY_WORLD && defined CLOUDS && defined CLOUD_SHADOWS
if (isEyeInWater == 0 && open > 0.0 && rd.y > 0.0 && cameraPosition.y < CLOUD_ALTITUDE - 8.0) {
float tb = min((CLOUD_ALTITUDE - cameraPosition.y) / max(rd.y, 0.012), 2800.0);
const int M = VL_STEPS;
float lit = 0.0;
for (int i = 0; i < M; i++) {
float tm = tb * (float(i) + noise.y) / float(M);
lit += cloudBeam(cloudShadow(rd * tm, L)) * exp(-tm * 0.00035);
}
lit /= float(M);
float low = 1.0 - smoothstep(0.10, 0.75, L.y);
float haze = 1.0 - exp(-tb * 0.00017 * mix(0.55, 1.7, low) * (1.0 + 1.2 * soak) * (SUNBEAM_STRENGTH * M_RAYS));
float pB = mix(phaseHG(cosT, 0.62), phaseHG(cosT, 0.88), 0.30);
S += T * lightIrr * (lit * pB * haze * open * (1.0 - 0.5 * rainStrength));
T *= 1.0 - 0.45 * haze * open;
}
#endif
#if defined SUN_SHAFTS && !defined NO_SKY_WORLD
if (isEyeInWater == 0) {
vec3 Lv = worldDirToView(L);
float toward = smoothstep(0.34, 0.86, cosT) * smoothstep(-0.02, 0.06, L.y) * (1.0 - rainStrength);
if (Lv.z < -0.08 && toward > 0.002) {
vec4 cl = gbufferProjection * vec4(Lv, 0.0);
vec2 at = cl.xy / cl.w * 0.5 + 0.5, out2 = max(abs(at - 0.5) - 0.5, vec2(0.0));
const int SN = 24;
float got = 0.0, all = 1e-4;
for (int i = 0; i < SN; i++) {
float u = (float(i) + noise.w) / float(SN);
vec2 q = mix(uv, at, u);
if (any(lessThan(q, vec2(0.002))) || any(greaterThan(q, vec2(0.998)))) break;
float wq = 0.10 + u * u * u, v = 0.0;
if (sceneDepth0uv(q) >= SKY_DEPTH) {
v = 1.0;
#ifdef CLOUDS
float c = texelFetch(colortex6, ivec2(q * viewSize()), 0).a;
if (c >= 0.0) v = c;
#endif
}
got += v * wq;
all += wq;
}
float past = got / all;
float air = sky ? mix(1.0 - exp(-max(cameraPosition.y - 62.9, 1.2) / max(-rd.y, 1e-3) / 210.0), SHAFT_SKY, smoothstep(-0.03, 0.05, rd.y)) : 1.0 - exp(-dist / 210.0);
float ph = mix(phaseHG(cosT, 0.62), phaseHG(cosT, 0.86), 0.42);
ph = ph / (1.0 + 1.3 * ph) * mix(0.25, 1.0, smoothstep(0.002, 0.045, 1.0 - cosT));
float hour = mix(1.25, 0.60, smoothstep(0.12, 0.85, L.y)) * mix(0.55, 1.0, gDayFactor);
float here = toward * (1.0 - smoothstep(0.05, 0.55, length(out2)));
S *= mix(1.0, mix(0.80, 1.0, smoothstep(0.02, 0.60, past)), here * min(SHAFT_STRENGTH, 1.0));
S += lightIrr * (SHAFT_STRENGTH * M_RAYS * 0.170 * past * past * (3.0 - 2.0 * past) * here * air * ph * hour);
}
}
#endif
#if defined VOXEL_LIGHT && defined LIGHT_GLOW
if (isEyeInWater == 0 || isEyeInWater == 1) {
float maxG = min(dist, 92.0);
const int G = 28;
vec3 glow = vec3(0.0);
float dtG = maxG / float(G);
for (int i = 0; i < G && maxG > 0.0; i++) {
float tg = (float(i) + noise.z) * dtG;
vec3 Lg = voxelLight(rd * tg);
float mg = maxOf(Lg);
glow += Lg * mg / (1.0 + 9.0 * mg) * exp(-tg * 0.012) * (tg / (tg + 5.0));
}
#ifdef NO_SKY_WORLD
float damp = 0.10;
#else
float damp = (0.62 + 1.2 * rainStrength + 1.4 * fogMistAmount()) * mix(1.0, 1.6 + 3.4 * rainStrength, gDayFactor);
damp *= 1.0 - 0.97 * smoothstep(0.04, 0.32, gSunDir.y) * (1.0 - rainStrength) * sqr(saturate(float(eyeBrightnessSmooth.y) / 240.0));
#endif
#ifndef AMID_AIR
#define AMID_AIR 12.0
#endif
glow *= dtG * damp * (isEyeInWater == 1 ? 0.5 : 1.0) * 0.52 * LIGHT_GLOW_STRENGTH * (1.0 - 0.35 * rainStrength * gDayFactor);
glow /= 1.0 + mix(2.3, AMID_AIR, amidLamps()) * stateFetch(STATE_EXPOSURE).r * maxOf(glow);
S += glow;
lampAir = luminance(glow);
}
#endif
fogScatter = vec4(S, depthOut);
fogTrans = vec4(T, lampAir);
#endif
}

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_DEFERRED3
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
uniform float nightVision;
uniform float eyeAltitude;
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
uniform float coldSky;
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
vec3 blackbody(float k) {
float t = k / 100.0;
vec3 c;
c.r = t <= 66.0 ? 1.0 : saturate(1.29293618606 * pow(t - 60.0, -0.1332047592));
c.g = t <= 66.0 ? saturate(0.39008157876 * log(t) - 0.63184144378)
: saturate(1.12989086089 * pow(t - 60.0, -0.0755148492));
c.b = t >= 66.0 ? 1.0 : (t <= 19.0 ? 0.0 : saturate(0.54320678911 * log(t - 10.0) - 1.19625408914));
return srgbToLinear(c);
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
#define gameDepth0(p) texelFetch(depthtex0, p, 0).r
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
#define sceneDepth0(p) mergeDepth(gameDepth0(p), texelFetch(farDepthTex0, p, 0).r)
#else
const float SKY_DEPTH = 1.0;
float worldFar() { return far; }
#define sceneDepth0(p) gameDepth0(p)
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
vec3 viewToPlayer(vec3 viewPos) { return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz; }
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
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
const vec4 REGION_SKYA = vec4( 0.0, 576.0, 256.0, 192.0);
const vec4 REGION_SKYB = vec4(256.0, 576.0, 256.0, 192.0);
vec4 atlasSample(vec4 region, vec2 p) {
vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
const float ATM_RG = 6371.0;
const float ATM_RT = 6471.0;
const vec3 SUN_IRRADIANCE = vec3(1.0, 0.985, 0.965) * PI;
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
vec3 atmSkyVisible(vec3 dir, vec3 sunDir) {
if (dir.y >= 0.0) return atmSky(dir, sunDir);
vec2 h = dir.xz / max(length(dir.xz), 1e-4);
vec3 horizon = atmSky(normalize(vec3(h.x, 0.004, h.y)), sunDir);
float down = saturate(-dir.y);
return horizon * mix(1.0, 0.62, smoothstep(0.0, 0.55, down));
}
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
const int STATE_HORIZON = 5;
const int STATE_ZENITH = 6;
const int STATE_RIDGE = 8;
const int STATE_SKY_SH = 12;
const int STATE_VOID = 11;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
float amidLamps() { return saturate(texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(STATE_EXPOSURE, 0), 0).a * 2.0 - 2.0); }
vec3 nightAir(vec3 rd) {
float night = (1.0 - smoothstep(-0.26, -0.08, gSunDir.y));
if (night <= 0.001) return vec3(0.0);
float low = 1.0 - saturate(rd.y);
low *= low * low;
vec3 navy = mix(vec3(0.23, 0.46, 1.10), vec3(0.42, 0.62, 1.00), low) * (0.62 + 1.75 * low);
return navy * (night * NIGHT_BLUE * 0.0150 / pow(max(stateFetch(STATE_EXPOSURE).r, 1.0), 0.80)) * (1.0 - rainStrength);
}
float edgeFadeNow(vec3 p) { return worldEdgeFade(p); }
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
const float CIRRUS_ALT = 7400.0;
const vec3 CLOUD_WIND = vec3(1.0, 0.0, 0.34) * 3.5 * CLOUD_SPEED;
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
vec2 cloudWeatherMap(vec2 xz) {
vec2 q = xz / 5200.0;
float c = noise2(q) * 0.62 + noise2(q * 2.37 + 31.7) * 0.38;
float t = noise2(q * 0.71 + 113.0);
return vec2(c - 0.5, t);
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
#ifdef NO_SKY_WORLD
const float LAVA_LEVEL = 31.9;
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
vec3 lavaGlow(float worldY) {
float h = max(worldY - LAVA_LEVEL, 0.0);
return LAVA_LIGHT * (0.150 * exp(-h / 24.0) + 0.040 * exp(-h / 80.0));
}
vec3 dimSky(vec3 rd) {
return dimFogRadiance() * mix(1.0, 0.45, smoothstep(0.0, 0.6, rd.y)) + LAVA_LIGHT * 0.030 * (1.0 - smoothstep(-0.45, 0.10, rd.y));
}
#endif
vec3 renderHalo(vec3 rd, vec3 L, vec3 irr, float ice) {
float c = dot(rd, L);
if (c < 0.64 || ice <= 0.002) return vec3(0.0);
const float DEG = 57.29578;
float th = acos(min(c, 1.0)) * DEG;
vec3 e = th - vec3(21.4, 21.9, 22.5);
vec3 ring = smoothstep(vec3(-0.5), vec3(0.45), e) * exp(-max(e, vec3(0.0)) / vec3(2.2, 2.7, 3.4));
vec3 outer = th - vec3(45.2, 46.0, 47.0);
ring += 0.16 * smoothstep(vec3(-0.8), vec3(0.8), outer) * exp(-max(outer, vec3(0.0)) / 3.5);
float alt = asin(clamp(L.y, -1.0, 1.0)) * DEG;
float el = asin(clamp(rd.y, -1.0, 1.0)) * DEG - alt;
vec2 a = normalize(rd.xz + vec2(1e-5, 0.0)), b = normalize(L.xz + vec2(0.0, 1e-5));
float az = acos(clamp(dot(a, b), -1.0, 1.0)) * DEG * max(cos(alt / DEG), 0.05);
float low = 1.0 - smoothstep(18.0, 42.0, alt);
vec3 d = az - vec3(21.5, 22.2, 23.2);
vec3 dogs = smoothstep(vec3(-0.6), vec3(0.6), d) * exp(-max(d, vec3(0.0)) / vec3(1.3, 1.9, 3.6)) * exp(-sqr(el / 1.5)) * low;
float pillar = exp(-sqr(az / 1.1)) * exp(-abs(el) / 6.5) * (1.0 - smoothstep(1.5, 9.0, alt)) * smoothstep(-1.0, 1.0, rd.y * DEG);
float moon = mix(2.0, 1.0, gDayFactor);
return irr * ice * moon * (ring * 0.045 + dogs * 0.40 + vec3(1.0, 0.72, 0.46) * pillar * 0.45);
}
float noise1(float x) {
float i = floor(x);
float f = x - i;
return mix(hash11(i), hash11(i + 1.0), f * f * (3.0 - 2.0 * f));
}
float boltPath(float s, float seed) {
float x = 0.0, a = 0.16, f = 2.6;
for (int i = 0; i < 6; i++) {
x += (noise1(s * f + seed * 91.7 + float(i) * 37.0) - 0.5) * a;
f *= 2.17;
a *= 0.55;
}
return x;
}
float boltShape(vec3 rd, float pixelAngle, float top, float bottom, float scale) {
if (gStrike <= 0.01 || gStrikeSeed.y < 0.5) return 0.0;
float D = length(gStrikePos.xz);
vec2 dir = gStrikePos.xz / max(D, 1.0);
float fw = dot(rd.xz, dir);
if (fw < 0.08) return 0.0;
float y = cameraPosition.y + rd.y / fw * D;
float u = (rd.z * dir.x - rd.x * dir.y) / fw * D;
float H = top - bottom;
float s = (top - y) / H;
if (s < 0.0 || s > 1.0 || abs(u) > H) return 0.0;
float seed = gStrikeSeed.x;
float px = D * pixelAngle;
const float e = 0.003;
float x0 = boltPath(s, seed);
float dx = (boltPath(s + e, seed) - x0) / e;
float d = abs(u - x0 * H) / sqrt(1.0 + dx * dx);
float w = max(0.45 * scale, 0.85 * px);
float v = exp(-sqr(d / w)) + 0.10 * w / (d + w) * exp(-d / (H * 0.10));
for (int i = 0; i < 7; i++) {
float h1 = hash11(seed * 53.0 + float(i) * 1.37);
float h2 = hash11(seed * 31.0 + float(i) * 2.91 + 5.0);
float sb = 0.06 + 0.72 * h1;
float len = 0.10 + 0.30 * h2;
float q = (s - sb) / len;
if (q < 0.0 || q > 1.0) continue;
float side = hash11(seed * 17.0 + float(i) * 4.1) < 0.5 ? -1.0 : 1.0;
float own = float(i) * 0.31 + seed;
float xb = boltPath(sb, seed) + side * (s - sb) * (0.35 + 0.75 * h2) + (boltPath(s, own) - boltPath(sb, own)) * 0.9;
float xb2 = boltPath(sb, seed) + side * (s + e - sb) * (0.35 + 0.75 * h2) + (boltPath(s + e, own) - boltPath(sb, own)) * 0.9;
float db = abs(u - xb * H) / sqrt(1.0 + sqr((xb2 - xb) / e));
float wb = max(0.25 * scale, 0.75 * px);
v += (exp(-sqr(db / wb)) + 0.05 * wb / (db + wb) * exp(-db / (H * 0.06))) * 0.55 * (1.0 - q);
}
return v;
}
vec3 renderBolt(vec3 rd, float pixelAngle) {
if (gStrike <= 0.01) return vec3(0.0);
return vec3(0.72, 0.80, 1.0) * boltShape(rd, pixelAngle, CLOUD_ALTITUDE + 50.0, 62.0, 1.0) * gStrike * 26.0 * exp(-length(gStrikePos.xz) / 3800.0);
}
float auroraAmount() {
#ifdef AURORA
float night = (1.0 - smoothstep(-0.24, -0.10, gSunDir.y));
if (night <= 0.0) return 0.0;
float lucky = step(hash11(float(worldDay) * 1.618 + 3.0), 0.17);
return night * max(coldSky, lucky * 0.75) * (1.0 - rainStrength) * AURORA_BRIGHTNESS;
#else
return 0.0;
#endif
}
float auroraField(vec2 q, float t) {
q += (noise2v(q * 0.55 + t * 0.020) - 0.5) * 2.4;
q += (noise2v(q * 1.60 - t * 0.035 + 9.0) - 0.5) * 0.75;
float n = noise2(q * vec2(0.55, 1.25) + 3.0);
float ridge = 1.0 - abs(n * 2.0 - 1.0);
return pow(ridge, 11.0);
}
vec3 renderAurora(vec3 rd, float dither) {
float amount = auroraAmount();
if (amount <= 0.003 || rd.y < 0.035) return vec3(0.0);
const int N = 34;
vec3 acc = vec3(0.0);
float fade = smoothstep(0.035, 0.20, rd.y);
for (int i = 0; i < N; i++) {
float h = (float(i) + dither) / float(N);
float alt = 1.0 + h * 1.15;
vec2 q = rd.xz / (rd.y + 0.10) * alt * 2.1;
float f = auroraField(q, gTime);
if (f < 0.004) continue;
float rays = 0.45 + 1.1 * noise2(q * 9.0 + vec2(gTime * 0.35, -gTime * 0.21));
float prof = smoothstep(0.0, 0.07, h) * exp(-h * 3.4);
vec3 c = mix(vec3(0.10, 1.00, 0.42), vec3(0.16, 0.62, 0.95), smoothstep(0.10, 0.42, h));
c = mix(c, vec3(0.78, 0.22, 0.85), smoothstep(0.30, 0.80, h));
acc += c * (f * rays * prof);
}
float breath = 0.55 + 0.65 * noise2(vec2(gTime * 0.06, 4.0));
return acc * (3.0 / float(N)) * amount * fade * breath * 0.095;
}
vec3 renderMeteors(vec3 rd, float pixelAngle) {
#ifdef SHOOTING_STARS
const float PERIOD = 5.5;
float k = floor(gTime / PERIOD);
float f = gTime - k * PERIOD;
float h = hash11(k * 0.917 + 2.0);
if (h > 0.15) return vec3(0.0);
float life = (f - hash11(k * 3.3) * (PERIOD - 1.2)) / mix(0.45, 0.95, hash11(k * 7.7));
if (life < 0.0 || life > 1.0) return vec3(0.0);
float az = TAU * hash11(k * 1.73 + 0.5);
float el = mix(0.35, 1.15, hash11(k * 2.91 + 0.2));
vec3 a = vec3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
vec3 side = normalize(cross(a, vec3(0.0, 1.0, 0.0)));
float tilt = mix(-0.9, 0.9, hash11(k * 4.7));
vec3 dir = normalize(side * cos(tilt) - cross(side, a) * sin(tilt) * sign(hash11(k * 5.1) - 0.35));
vec3 rel = rd - a * dot(rd, a);
if (dot(rd, a) < 0.5) return vec3(0.0);
float along = dot(rel, dir);
float across = length(rel - dir * along);
float head = mix(-0.16, 0.16, life);
float tail = 0.13 * smoothstep(0.0, 0.25, life);
float q = (head - along) / max(tail, 1e-3);
if (q < -0.02 || q > 1.0) return vec3(0.0);
float w = pixelAngle * mix(0.9, 0.6, saturate(q));
float b = exp(-sqr(across / w)) * pow(1.0 - saturate(q), 2.2) * sin(PI * life);
return vec3(0.85, 0.95, 1.0) * b * 0.55 * (1.0 - smoothstep(-0.22, -0.08, gSunDir.y));
#else
return vec3(0.0);
#endif
}
vec3 renderRainShafts(vec3 rd, vec3 color, float dither, float wall) {
float amount = rainStrength * (1.0 - max(dryStorm, snowStorm));
float hl = length(rd.xz);
if (amount < 0.01 || rd.y < 0.0 || hl < 0.2) return color;
vec2 dir = rd.xz / hl;
vec2 side = vec2(-dir.y, dir.x);
float slope = rd.y / hl;
vec3 glow = stateFetch(STATE_HORIZON);
float base = CLOUD_ALTITUDE + 34.0;
for (int i = 0; i < 5; i++) {
float D = 5600.0 * pow(0.66, float(i) + dither);
float y = cameraPosition.y + slope * D;
float k = (y - 62.0) / (base - 62.0);
if (k > 1.0 || D > wall * hl) continue;
vec2 P = cameraPosition.xz + dir * D;
vec2 wxz = P * CLOUD_SCALE + CLOUD_WIND.xz * (gCloudTime - (1.0 - k) * 14.0);
vec2 wm = cloudWeatherMap(wxz);
float n = noise2(wxz * (1.0 / 1300.0) + float(i) * 7.0) * 0.7 + noise2(wxz * (1.0 / 520.0) + 3.0) * 0.3;
float heavy = smoothstep(0.52, 0.80, n + wm.x * 0.35 + 0.06 * thunderStrength);
if (heavy <= 0.0) continue;
float u = dot(P, side) + (1.0 - k) * 46.0;
float streak = noise2(vec2(u * 0.030, y * 0.004 + gTime * 0.55 + float(i) * 9.0)) * 0.6
+ noise2(vec2(u * 0.105, y * 0.011 + gTime * 1.30)) * 0.4;
float o = amount * heavy * (0.35 + 0.95 * streak) * mix(0.62, 1.0, k) * (1.0 - smoothstep(0.45, 1.0, k)) * 0.62 * smoothstep(0.0, 0.05, rd.y);
vec3 c = glow * mix(0.46, 0.34, thunderStrength);
if (gStrike > 0.01) {
vec2 q = dir * D - gStrikePos.xz;
c += STRIKE_COLOR * gStrike * 0.55 / (1.0 + dot(q, q) / 250000.0);
}
color = mix(color, c, saturate(o));
}
return color;
}
uniform sampler2D moonTex;
uniform sampler2D milkyWayTex;
const float SUN_DISC_MAX = 260.0;
vec3 celestialNorth(vec3 sunDir) {
vec2 yz = sunDir.y < 0.0 ? -sunDir.yz : sunDir.yz;
float k = length(yz);
float rho = radians(SUN_PATH_ROTATION);
vec2 u = k > 0.02 ? yz / k : vec2(cos(rho), -sin(rho));
return vec3(0.0, u.y, -u.x);
}
mat3 celestialBasis(vec3 sunDir) {
vec3 pole = -celestialNorth(sunDir);
vec3 x = normalize(sunDir - pole * dot(sunDir, pole));
vec3 y = cross(pole, x);
return mat3(x, y, pole);
}
vec3 renderSun(vec3 rd, vec3 sunDir, vec3 viewTrans, float pixelAngle) {
float rad = radians(SUN_ANGULAR_RADIUS);
float ang = acos(clamp(dot(rd, sunDir), -1.0, 1.0));
float edge = 1.0 - smoothstep(rad - pixelAngle, rad + pixelAngle, ang);
if (edge <= 0.0) return vec3(0.0);
float x = saturate(ang / rad);
float mu = sqrt(max(1.0 - x * x, 0.0));
vec3 limb = pow(vec3(max(mu, 0.02)), vec3(0.32, 0.44, 0.60));
float solid = TAU * (1.0 - cos(rad));
vec3 L = SUN_IRRADIANCE / solid * limb;
L = L * SUN_DISC_MAX / (SUN_DISC_MAX + luminance(L));
return L * viewTrans * edge;
}
vec3 renderMoon(vec3 rd, vec3 moonDir, vec3 sunDir, vec3 viewTrans, float pixelAngle) {
float rad = radians(MOON_ANGULAR_RADIUS);
float cosA = dot(rd, moonDir);
float ang = acos(clamp(cosA, -1.0, 1.0));
float ph = float(moonPhase) * (TAU / 8.0);
float full = 0.5 + 0.5 * cos(ph);
vec3 col = vec3(0.62, 0.76, 1.0) * full * (0.0075 * exp(-ang / rad * 0.80) + 0.0022 * exp(-ang / rad * 0.20)) * step(0.0, cosA);
if (cosA > cos(rad + pixelAngle * 2.0)) {
vec3 north = celestialNorth(sunDir);
vec3 ty = normalize(north - moonDir * dot(north, moonDir));
vec3 tx = cross(moonDir, ty);
vec2 d = vec2(dot(rd, tx), dot(rd, ty)) / sin(rad);
float r2 = dot(d, d);
float edge = 1.0 - smoothstep(1.0 - 2.0 * pixelAngle / rad, 1.0, sqrt(r2));
if (edge > 0.0) {
vec4 t = texture(moonTex, vec2(d.x, -d.y) * 0.985 * 0.5 + 0.5);
vec3 n = vec3(t.rg * 2.0 - 1.0, 0.0);
n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
vec3 b = vec3(d, sqrt(max(1.0 - r2, 0.0)));
vec3 l = vec3(-sin(ph), 0.0, cos(ph));
float ci = saturate(dot(n, l)) * smoothstep(-0.04, 0.10, dot(b, l));
float f = 2.0 * ci / (ci + b.z + 0.06);
float albedo = pow(t.b * 1.15, 1.70) * 1.32;
vec3 lit = mix(vec3(1.0, 0.985, 0.96), vec3(0.96, 0.98, 1.0), smoothstep(0.4, 0.8, albedo)) * albedo * f;
vec3 earthshine = vec3(0.50, 0.68, 1.0) * albedo * 0.011 * (1.15 - full);
col = mix(col, lit * 0.115 + earthshine, edge);
}
}
return col * gMoonVis * viewTrans;
}
vec3 starLayer(vec3 d, float scale, float density, float seed, float pixelAngle) {
vec3 cell = floor(d * scale);
vec3 h = hash33(cell + seed);
if (h.x > density) return vec3(0.0);
vec3 sp = normalize(cell + 0.25 + 0.5 * hash33(cell + seed + 7.7));
float ang = acos(clamp(dot(d, sp), -1.0, 1.0));
float size = pixelAngle * 0.75;
float core = exp(-sqr(ang / size));
if (core < 0.003) return vec3(0.0);
float mag = pow(h.y, 9.0) * 0.9 + pow(h.y, 3.0) * 0.07 + 0.012;
vec3 tint = mix(vec3(1.0), blackbody(mix(3800.0, 12000.0, h.z)), 0.55);
float tw = 0.86 + 0.14 * sin(gTime * (1.5 + 5.0 * h.z) + h.x * 100.0);
return tint * (core * mag * tw);
}
vec3 renderStars(vec3 rd, vec3 sunDir, float pixelAngle) {
if (STARS_AMOUNT <= 0.0) return vec3(0.0);
vec3 d = rd * celestialBasis(sunDir);
vec3 col = vec3(0.0);
col += starLayer(d, 46.0, 0.034, 3.0, pixelAngle);
col += starLayer(d, 83.0, 0.030, 11.0, pixelAngle) * 0.55;
#ifdef MILKY_WAY
vec3 gn = normalize(vec3(0.42, 0.33, 0.85));
vec3 gx = normalize(cross(gn, vec3(0.0, 1.0, 0.0)));
vec3 gy = cross(gn, gx);
vec2 guv = vec2(atan(dot(d, gy), dot(d, gx)) / TAU + 0.5, asin(clamp(dot(d, gn), -1.0, 1.0)) / PI + 0.5);
vec3 mw = textureLod(milkyWayTex, guv, 0.0).rgb;
mw *= mw;
col += mw * 0.019;
col += starLayer(d, 170.0, 0.13 * saturate(luminance(mw) * 3.5), 23.0, pixelAngle) * 0.24;
col += starLayer(d, 290.0, 0.16 * saturate(luminance(mw) * 3.0), 61.0, pixelAngle) * 0.12;
#endif
return col * STARS_AMOUNT * 0.16;
}
vec3 renderSkyBackground(vec3 rd, float pixelAngle) {
#if defined NO_SKY_WORLD
return dimSky(rd);
#else
vec3 sky = atmSkyVisible(rd, gSunDir);
vec3 viewTrans = atmLightTransmittance(atmCameraRadius(), rd.y);
vec3 col = sky;
col += renderSun(rd, gSunDir, viewTrans, pixelAngle);
col += renderMoon(rd, gMoonDir, gSunDir, viewTrans, pixelAngle);
float night = (1.0 - smoothstep(-0.26, -0.08, gSunDir.y));
if (night > 0.001 && rd.y > -0.05) {
float behind = 1.0 - smoothstep(cos(radians(MOON_ANGULAR_RADIUS) * 1.02), cos(radians(MOON_ANGULAR_RADIUS) * 0.98), dot(rd, gMoonDir));
col += renderStars(rd, gSunDir, pixelAngle) * viewTrans * night * behind;
col += nightAir(rd);
col += renderMeteors(rd, pixelAngle) * viewTrans;
}
return col;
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
float fresnelDielectric(float cosI, float eta) {
float sin2T = (1.0 - cosI * cosI) / (eta * eta);
if (sin2T >= 1.0) return 1.0;
float cosT = sqrt(1.0 - sin2T);
float rs = (cosI - eta * cosT) / (cosI + eta * cosT);
float rp = (eta * cosI - cosT) / (eta * cosI + cosT);
return 0.5 * (rs * rs + rp * rp);
}
#define MAT_LAVA 2
#define MAT_LEAVES 3
#define MAT_PLANT 4
#define MAT_PLANT_UPPER 6
#define MAT_VINE 7
#define MAT_WATER_PLANT 8
#define MAT_LILY 9
#define MAT_STEM 10
#define MAT_GLOW_FULL 23
#define MAT_GLOW_PARTIAL 27
#define MAT_ICE 31
#define MAT_SLIME 32
#define MAT_METAL 40
#define MAT_SNOW 43
#define MAT_SAND 44
float matSubsurface(int m) {
if (m == MAT_LEAVES) return 0.85;
if (m == MAT_WATER_PLANT) return 0.22;
if (m >= MAT_PLANT && m <= MAT_LILY) return 1.0;
if (m == MAT_STEM) return 0.45;
if (m == MAT_SNOW) return 0.14;
if (m == MAT_ICE || m == MAT_SLIME) return 0.5;
return 0.0;
}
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
bool insideVoxels(vec3 c) { return all(greaterThanEqual(c, vec3(1.0))) && all(lessThan(c, vec3(VOX_SIZE - 1))); }
float voxelFade(vec3 c) {
vec3 d = min(c, vec3(VOX_SIZE) - c);
return saturate((minOf(d) - 2.0) / 10.0);
}
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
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
#if defined TRACED_LIGHT && defined INDIRECT_LIGHT && AO_QUALITY > 0 && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define TRACED
#endif
#if defined TRACED && defined TRACER
uniform usampler3D voxelTex;
#endif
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
#ifndef AIR_GLOW
#define AIR_GLOW 0.95
#endif
#ifndef VALLEY_AIR
#define VALLEY_AIR 1.0
#endif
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
vec3 skyFilter(vec3 rd) {
float f = (1.0 - smoothstep(0.10, 0.90, dot(rd, gSunDir))) * gDayFactor * (1.0 - rainStrength);
return mix(vec3(1.0), SKY_FILTER * vec3(0.92, 0.99, 1.05), f * mix(1.0, 0.42, smoothstep(0.35, 0.80, gSunDir.y)));
}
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
vec3 voidMist(vec3 rd, vec3 horizon, vec3 skyUp) {
float down = saturate(-rd.y);
vec3 L = gLightDir;
vec4 bn = blueNoise(gl_FragCoord.xy);
const int N = 10;
float lit = 0.0, open = 0.0;
for (int i = 0; i < N; i++) {
float u = (float(i) + bn.x) / float(N);
vec3 p = rd * (-210.0 * log(1.0 - 0.94 * u) + 6.0);
lit += sampleShadowSimple(p).g;
if (i % 3 == 1) open += cloudShadow(p, L) / 3.0;
}
lit = mix(0.42, 1.0, lit / float(N)) * mix(0.62, 1.0, open);
float ahead = min(phaseHG(dot(rd, L), 0.55) * 4.0 * PI, 3.2);
vec3 sun = stateFetch(STATE_LIGHT), hue = skyUp / max(luminance(skyUp), 1e-6);
vec3 body = mix(sun, luminance(sun) * hue, 0.62 * gDayFactor * (1.0 - gGolden)) * (MIST_SUN * (0.62 + 0.38 * ahead) * mix(0.62, 1.0, max(L.y, 0.0)) * lit) + skyUp * MIST_SKY;
body *= mix(vec3(1.0), vec3(0.62, 0.72, 0.88), smoothstep(0.10, 0.85, down));
body = mix(body, horizon * mix(vec3(1.0), vec3(0.62, 0.68, 0.76), smoothstep(0.0, 0.5, down)), 0.85 * rainStrength);
return mix(body, horizon, exp(-down * 8.0));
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
vec3 lowland(vec3 rd, vec3 horizon, vec3 skyUp) {
float t = max(cameraPosition.y - 64.0, 1.5) / max(-rd.y, 1e-4), wide = t / max(-rd.y, 1e-3) * 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
vec2 w = cameraPosition.xz + rd.xz * t;
float wood = (noise2(w * 0.0019 + 3.0) - 0.5) * saturate(900.0 / wide - 0.6) + (noise2(w * 0.0071 + 8.0) - 0.5) * saturate(240.0 / wide - 0.6) * 0.8 + (noise2(w * 0.031) - 0.5) * saturate(55.0 / wide - 0.6) * 0.6;
vec3 skin = mix(vec3(0.033, 0.046, 0.025), vec3(0.066, 0.080, 0.040), smoothstep(-0.25, 0.35, wood));
skin = mix(skin, vec3(0.200, 0.145, 0.088) * (0.85 + 0.5 * wood), inDesert);
skin = mix(skin, vec3(0.55, 0.58, 0.62), 0.85 * max(winterSnow, coldSky));
vec3 col = skin * (stateFetch(STATE_LIGHT) * 1.24 * max(gLightDir.y, 0.0) * cloudShadow(rd * min(t, 2600.0), gLightDir) + skyUp);
vec3 T = exp(-t * vec3(0.78, 1.0, 1.30) / LOWLAND_CLEAR);
return col * T + horizon * (1.0 - T);
}
vec3 farHaze(vec2 h, float y) {
vec3 horizon = atmSky(normalize(vec3(h.x, max(y, 0.004), h.y)), gSunDir);
#ifdef CLOUDS
vec3 over = vec3(0.0);
float shake = blueNoise(gl_FragCoord.xy).z;
for (int k = 0; k < 8; k++) { float a = (float(k) + shake - 4.0) * 0.17; over += envSample(normalize(vec3(h.x - h.y * a, FAR_OVER, h.y + h.x * a))); }
horizon = mix(horizon, over * 0.125, 0.85);
#endif
return horizon;
}
vec3 farWorld(vec3 rd) {
vec2 h = rd.xz / max(length(rd.xz), 1e-4);
if (rd.y >= 0.0) return atmSky(normalize(vec3(h.x, 0.004, h.y)), gSunDir);
vec3 horizon = farHaze(h, 0.004);
vec3 skyUp = shIrradiance(stateSkySH(), vec3(0.0, 1.0, 0.0));
vec3 beyond = voidMist(rd, horizon, skyUp);
#ifdef FAR_HILLS
#endif
#if defined FAR_HILLS && !defined FAR_TERRAIN
float land = LOWLAND * smoothstep(0.12, 0.50, gSunDir.y) * (1.0 - smoothstep(0.15, 0.60, stateFetch(STATE_VOID).r)) * (1.0 - rainStrength);
if (land > 0.0) beyond = mix(beyond, lowland(rd, horizon, skyUp), land);
#endif
{
float by = 0.90 * gDayFactor * (1.0 - gGolden) * (1.0 - rainStrength) * (1.0 - 0.7 * inDesert) * (1.0 - 0.6 * max(winterSnow, coldSky)) * smoothstep(0.0, 0.10, -rd.y);
beyond = mix(beyond, luminance(beyond) * skyUp / max(luminance(skyUp), 1e-6) * vec3(0.88, 0.97, 1.06), by) * (1.0 - 0.14 * by);
}
#ifndef FAR_TERRAIN
float sea = seaBeyond(h);
if (sea > 0.004) {
float ts = max(cameraPosition.y - 62.9, 1.2) / max(-rd.y, 1e-4);
vec3 sunC = stateFetch(STATE_LIGHT) * 1.24 * cloudShadow(rd * min(ts, 2500.0), gLightDir);
vec3 water = mix(farSea(rd, sunC, skyUp), horizon, 1.0 - exp(-ts / 2200.0));
beyond = mix(beyond, water, sea);
}
#endif
return beyond;
}
const float HILLS_NEAR = 1500.0, HILLS_FAR = 12000.0;
#ifndef HILLS_CLEAR
#define HILLS_CLEAR 5200.0
#endif
#ifndef HILLS_HEIGHT
#define HILLS_HEIGHT 1.55
#endif
float hillSeen(float size, float pixel) { return saturate((size / max(pixel, 1e-3) - 2.0) * 0.5); }
float hillCuts(vec2 q, float fine) {
float a = 1.0 - abs(noise2(q * 0.0078 + 5.0) * 2.0 - 1.0), b = 1.0 - abs(noise2(q * 0.0185 + 9.0) * 2.0 - 1.0);
return a * 28.0 + b * 12.0 * fine;
}
float hillHeight(vec2 q) {
const mat2 R = mat2(0.8, 0.6, -0.6, 0.8);
float place = noise2(q * 0.000170 + 3.7) * 0.62 + noise2(R * q * 0.00041 + 9.1) * 0.38;
float chain = smoothstep(0.33, 0.62, place);
q += 260.0 * (noise2v(q * 0.00061 + 40.0) - 0.5);
float a = 1.0 - abs(noise2(R * q * 0.00049 + 21.3) * 2.0 - 1.0), b = 1.0 - abs(noise2(q * 0.00121 + 5.9) * 2.0 - 1.0), c = 1.0 - abs(noise2(R * q * 0.0032 + 17.1) * 2.0 - 1.0);
float d = noise2(q * 0.0083 + 2.2), e = noise2(R * q * 0.0210 + 7.7);
float mount = a * a * 330.0 + a * b * 190.0 + b * c * 70.0 + (c - 0.5) * 22.0;
return (mix(12.0 + 40.0 * b, mount, chain) + d * 15.0 + e * 6.0) * HILLS_HEIGHT;
}
const float HILLS_TOP = 634.0 * HILLS_HEIGHT;
const float HILLS_STEEP = HILLS_TOP / (HILLS_NEAR * 2.1);
float hillsThere() { return (1.0 - smoothstep(0.15, 0.60, stateFetch(STATE_VOID).r)) * (1.0 - smoothstep(0.55, 1.0, rainStrength)); }
float hillDistance(vec3 rd) {
#if !defined FAR_HILLS || defined FAR_TERRAIN || defined NO_SKY_WORLD
return 1e9;
#else
float flat_ = length(rd.xz), s = rd.y / max(flat_, 1e-3);
if (s > HILLS_STEEP || s < 0.0 || isEyeInWater == 1 || hillsThere() < 0.5) return 1e9;
vec2 u = rd.xz / flat_;
float eye = max(cameraPosition.y - 63.0, 2.0), low = mix(1.0, 0.74, inOcean);
const int N = 30;
float grow = exp2(log2(HILLS_FAR / HILLS_NEAR) / float(N)), t = HILLS_NEAR, was = -1.0, tWas = t;
for (int i = 0; i <= N; i++) {
float most = HILLS_TOP * low * smoothstep(HILLS_NEAR, HILLS_NEAR * 2.3, t), drop = eye + t * t / 12742000.0, h = 0.0;
if (most - drop > s * t && -drop < s * t) h = hillHeight(cameraPosition.xz + u * t) * (most / HILLS_TOP);
float up = (h - drop) / t - s;
if (up >= 0.0) return (i == 0 ? t : mix(tWas, t, saturate(was / min(was - up, -1e-7)))) / max(flat_, 1e-3);
was = up; tWas = t;
t *= grow;
}
return 1e9;
#endif
}
#ifndef HILLS_DISTANCE_ONLY
vec4 farHills(vec3 rd, vec3 behind) {
#if defined FAR_TERRAIN || defined NO_SKY_WORLD
return vec4(0.0);
#else
float flat_ = length(rd.xz), px = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
float there = hillsThere();
float s = rd.y / max(flat_, 1e-3);
if (s > HILLS_STEEP || s < -0.16 || there <= 0.0 || isEyeInWater == 1) return vec4(0.0);
vec2 u = rd.xz / flat_;
s += (blueNoise(gl_FragCoord.xy).y - 0.5) * px;
float eye = max(cameraPosition.y - 63.0, 2.0), low = mix(1.0, 0.74, inOcean);
const int N = 30;
float grow = exp2(log2(HILLS_FAR / HILLS_NEAR) / float(N)), t = HILLS_NEAR, was = -1.0, tWas = t, hit = -1.0;
for (int i = 0; i <= N; i++) {
float most = HILLS_TOP * low * smoothstep(HILLS_NEAR, HILLS_NEAR * 2.3, t), drop = eye + t * t / 12742000.0, h = 0.0;
if (most - drop > s * t && -drop < s * t) h = hillHeight(cameraPosition.xz + u * t) * (most / HILLS_TOP);
float up = (h - drop) / t - s;
if (up >= 0.0) { hit = i == 0 ? t : mix(tWas, t, saturate(was / min(was - up, -1e-7))); break; }
was = up; tWas = t;
t *= grow;
}
if (hit < 0.0) return vec4(0.0);
vec2 w = cameraPosition.xz + u * hit;
float e = 14.0 + hit * 0.0035, rise = smoothstep(HILLS_NEAR, HILLS_NEAR * 2.3, hit) * low;
vec3 at = vec3(0.0);
for (int k = 0; k < 3 && rise > 0.0; k++) {
at[k] = hillHeight(w + (k == 0 ? vec2(0.0) : (k == 1 ? vec2(e, 0.0) : vec2(0.0, e)))) * rise;
if (at.x <= 5.0 && s < 0.0) break;
}
float h0 = at.x;
if (h0 <= 5.0 && s < 0.0) return vec4(0.0);
vec3 haze = farHaze(u, rd.y);
vec3 n = normalize(vec3(h0 - at.y, e, h0 - at.z));
float wide = hit * px;
float cut = 0.0, fine = hillSeen(70.0, wide);
if (hillSeen(130.0, wide) > 0.0) {
float d_ = max(wide * 1.5, 9.0);
vec3 er = vec3(hillCuts(w, fine), hillCuts(w + vec2(d_, 0.0), fine), hillCuts(w + vec2(0.0, d_), fine));
n = normalize(n + vec3(er.x - er.y, 0.0, er.x - er.z) * (hillSeen(130.0, wide) * 0.9 / d_));
cut = saturate((er.x - 14.0) / 18.0);
}
float patch_ = noise2(w * 0.0047 + 11.0), grain = noise2(w * 0.021 + 3.0);
float line = 300.0 + 150.0 * (patch_ - 0.5) + 70.0 * (grain - 0.5) * hillSeen(48.0, wide);
float wood = (1.0 - smoothstep(line - 50.0, line + 30.0, h0)) * smoothstep(0.66, 0.84, n.y + 0.16 * (patch_ - 0.5)) * (1.0 - inDesert);
float rocky = 1.0 - smoothstep(0.72, 0.90, n.y + 0.14 * (grain - 0.5));
float layer = noise2(vec2(h0 * 0.085 + patch_ * 2.5, 7.3)) - 0.5;
vec3 pasture = mix(vec3(0.092, 0.082, 0.050), vec3(0.165, 0.118, 0.072), inDesert);
vec3 stone = mix(vec3(0.125, 0.112, 0.100), vec3(0.170, 0.104, 0.062), inDesert) * (1.0 + (0.55 + 0.5 * inDesert) * layer * hillSeen(30.0, wide));
vec3 trees = vec3(0.030, 0.047, 0.027) * (1.0 + 0.9 * (grain - 0.5) * hillSeen(48.0, wide) + 0.5 * (patch_ - 0.5));
vec3 skin = mix(pasture * (0.85 + 0.30 * patch_), trees, wood);
skin = mix(skin, stone, rocky * (1.0 - 0.55 * wood));
float white = smoothstep(420.0, 545.0, h0 + 90.0 * (noise2(w * 0.0051) - 0.5) + 55.0 * (1.0 - cut) * hillSeen(70.0, wide)) * smoothstep(0.52, 0.80, n.y + 0.22 * cut * hillSeen(70.0, wide) - 0.10) * (1.0 - inDesert);
white = max(white, 0.8 * max(winterSnow, coldSky) * smoothstep(0.55, 0.80, n.y));
skin = mix(skin, vec3(0.70, 0.74, 0.80), white);
float sunlit = 1.0;
#ifdef CLOUD_SHADOWS
{
float near_ = min(hit, 3800.0);
sunlit = mix(cloudBeam(cloudShadow(vec3(u.x * near_, h0 - cameraPosition.y, u.y * near_), gLightDir)), 1.0, smoothstep(3000.0, 4200.0, hit));
}
#endif
{
float flat2 = max(length(gLightDir.xz), 1e-3), climb = gLightDir.y / flat2, st = 45.0;
vec2 to = gLightDir.xz / flat2;
for (int k = 0; k < 6 && climb < 1.2; k++) {
float over = hillHeight(w + to * st) * rise - (h0 + climb * st + 6.0);
sunlit *= 1.0 - smoothstep(-8.0, 26.0, over);
if (sunlit < 0.02) break;
st *= 1.75;
}
}
vec3 E = stateFetch(STATE_LIGHT) * (1.24 * mix(1.9, 1.0, gDayFactor));
vec3 skyLight_ = max(shIrradiance(stateSkySH(), n), vec3(0.0)) * (0.80 * gShadeTint) * (0.62 + 0.38 * n.y);
vec3 ground = E * max(gLightDir.y, 0.0) * 0.045 * (0.5 - 0.5 * n.y);
float turned = 1.0 - 0.34 * smoothstep(0.30, -0.35, dot(n, gSunDir)) * gDayFactor;
vec3 col = skin * (E * max(dot(n, gLightDir), 0.0) * 0.86 * sunlit + (skyLight_ + ground) * turned);
float lowSun = 1.0 - smoothstep(0.10, 0.50, abs(gSunDir.y));
vec3 T = exp(-hit * vec3(0.78, 1.0, 1.30) * (1.0 + 6.0 * rainStrength) / mix(HILLS_CLEAR, HILLS_CLEAR * 0.62, lowSun));
vec3 foot = s < 0.0 ? behind : haze;
return vec4(mix(foot, col * T + haze * (1.0 - T), 1.0 - exp(-max(h0 - 5.0, 0.0) / 30.0)), there);
#endif
}
#endif
vec3 withHills(vec3 color, vec3 rd, vec3 undo) {
#if defined FAR_HILLS && !defined FAR_TERRAIN && !defined NO_SKY_WORLD
if (rd.y > HILLS_STEEP || rd.y < -0.16) return color;
vec4 hills = farHills(rd, color);
return mix(color, hills.rgb / max(undo, vec3(0.2)), hills.a);
#else
return color;
#endif
}
uniform sampler2D depthtex0;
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
#if defined WATER_LIGHT && defined WATER_RIPPLES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define LIGHT_OFF_WATER
#endif
#ifdef LIGHT_OFF_WATER
uniform sampler2D waterLevelTex;
#ifdef VOXEL_LIGHT
uniform usampler3D voxelTex;
#endif
float waterLevelAt(vec2 xz) {
if (max(abs(xz.x), abs(xz.y)) > 60.0) return -1e4;
vec2 v = texelFetch(waterLevelTex, (cameraPositionInt.xz * 8 + ivec2(floor((cameraPositionFract.xz + xz) * 8.0))) & 1023, 0).rg;
return v.g < 0.5 || abs(float(frameCounter) - v.g) > 600.0 ? -1e4 : v.r - cameraPosition.y;
}
vec3 lightOffWater(vec3 p, vec3 n, vec3 L, vec3 sun) {
vec3 D = vec3(L.x, -L.y, L.z);
float nd = dot(n, D);
if (nd < 0.02 || L.y < 0.03 || dot(p, p) > 70.0 * 70.0) return vec3(0.0);
const float RISE[5] = float[5](0.7, 2.4, 5.5, 11.0, 20.0);
float h = -1.0;
vec3 W = vec3(0.0);
for (int k = 0; k < 5; k++) {
vec3 q = p + D * (RISE[k] / L.y);
float y = waterLevelAt(q.xz);
if (y < -9e3) continue;
float up = p.y - y;
if (up < 0.04 || up > 28.0) continue;
W = p + D * (up / L.y);
if (abs(waterLevelAt(W.xz) - y) < 0.3) { h = up; break; }
}
if (h < 0.0) return vec3(0.0);
vec3 lit = sampleShadowSimple(W + vec3(0.0, 0.10, 0.0) + L * 0.12).rgb;
if (maxOf(lit) < 0.01) return vec3(0.0);
#ifdef VOXEL_LIGHT
vec3 way = p + n * 0.35 - W;
if (dot(way, way) > 60.0 * 60.0) return vec3(0.0);
int steps = int(clamp(length(way) * 1.3, 2.0, 78.0));
for (int i = 0; i < steps; i++) {
vec3 c = voxelCoord(W + way * ((float(i) + 0.75) / (float(steps) + 0.5)));
if (insideVoxels(c) && voxelKind(texelFetch(voxelTex, ivec3(c), 0).r) == VOX_SOLID) return vec3(0.0);
}
#endif
float net = waterCaustics(waterCoord(W), gTime, 1.3), sharp = exp(-h * 0.055);
net = mix(1.0, net * net * 0.9 + 0.1, sharp);
return sun * lit * (cloudBeam(cloudShadow(W, L)) * fresnelDielectric(max(L.y, 0.03), WATER_IOR) * net * nd * 1.7);
}
#endif
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
const int SHORE_N = 192;
const int SHORE_PAGES = 3;
#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D shoreTexA;
vec4 shorePage(vec2 xz, int page) {
vec2 p = clamp((xz + cameraPositionFract.xz) / float(SHORE_N) + 0.5, 0.5 / float(SHORE_N), 1.0 - 0.5 / float(SHORE_N));
return textureLod(shoreTexA, vec2(p.x, (p.y + float(page)) / float(SHORE_PAGES)), 0.0);
}
float broadWater(vec2 xz) { return smoothstep(23.0, 34.0, shorePage(xz, 0).g); }
#endif
in vec2 vUv;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex6;
uniform sampler2D colortex10;
/* RENDERTARGETS: 0,12 */
layout(location = 0) out vec4 sceneOut;
layout(location = 1) out vec4 solidOut;
vec4 sampleClouds(vec2 uv) {
#ifdef CLOUDS
vec4 c = texelFetch(colortex6, ivec2(uv * viewSize()), 0);
return c.a < 0.0 ? vec4(0.0, 0.0, 0.0, 1.0) : c;
#else
return vec4(0.0, 0.0, 0.0, 1.0);
#endif
}
vec4 filteredAO(ivec2 px, float centerLin, vec3 N) {
#if AO_QUALITY > 0
float acc = 0.0;
float wsum = 0.0;
for (int y = -1; y <= 1; y++) {
for (int x = -1; x <= 1; x++) {
ivec2 q = px + ivec2(x, y);
float d = linearDepth(sceneDepth0(q));
float w = exp(-abs(d - centerLin) / (0.03 * centerLin + 0.02)) * (x == 0 && y == 0 ? 1.5 : 1.0);
acc += texelFetch(colortex10, q, 0).r * w;
wsum += w;
}
}
vec4 r = vec4(acc / max(wsum, 1e-4), vec3(0.0));
#ifdef INDIRECT_LIGHT
vec3 gi = vec3(0.0);
float gw = 0.0;
for (int y = -3; y <= 3; y++) {
for (int x = -3; x <= 3; x++) {
ivec2 q = px + ivec2(x, y) * 2;
float d = linearDepth(sceneDepth0(q));
float w = exp(-abs(d - centerLin) / (0.02 * centerLin + 0.03)) * exp(-float(x * x + y * y) * 0.16);
w *= pow4(saturate(dot(decodeNormal(texelFetch(colortex1, q, 0).rg), N))) + 1e-5;
gi += texelFetch(colortex10, q, 0).gba * w;
gw += w;
}
}
r.gba = gi / max(gw, 1e-6);
#endif
return r;
#else
return vec4(1.0, 0.0, 0.0, 0.0);
#endif
}
#ifdef CONTACT_SHADOWS
float contactShadow(vec3 viewPos, vec3 Lv, float noise, bool plant) {
float z = -viewPos.z;
if (z > 48.0) return 1.0;
float len = min(0.14 + 0.040 * z, 1.0);
float bias = 0.004 + 0.0035 * z;
float thick = 0.12 + 0.035 * z;
const int N = 16;
float through = 1.0;
for (int i = 0; i < N; i++) {
float t = (float(i) + noise) / float(N);
vec3 p = viewPos + Lv * len * (t * t + 0.004);
if (p.z > -0.05) break;
vec3 sp = viewToScreen(p);
if (minOf(min(sp.xy, 1.0 - sp.xy)) < 0.0) break;
ivec2 q = ivec2(sp.xy * viewSize());
float d = sceneDepth0(q);
if (d < 0.56) continue;
float behind = -p.z - linearDepth(d);
if (behind > bias && behind < thick) {
int m = int(texelFetch(colortex3, q, 0).a * 255.0 + 0.5) & 63;
if (m >= MAT_PLANT && m <= MAT_PLANT_UPPER) { if (!plant) through = 0.5; continue; }
return smoothstep(30.0, 48.0, z);
}
}
return mix(through, 1.0, smoothstep(30.0, 48.0, z));
}
#endif
void main() {
initGlobals();
ivec2 px = ivec2(gl_FragCoord.xy);
float depth = sceneDepth0(px);
vec3 viewPos = screenToView(vUv, depth);
vec3 rd = viewDirToWorld(normalize(viewPos));
float pixelAngle = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
vec3 color;
if (depth >= SKY_DEPTH) {
#ifndef NO_SKY_WORLD
if (rd.y < 0.0) color = farWorld(rd);
else
#endif
color = renderSkyBackground(rd, pixelAngle);
#ifndef NO_SKY_WORLD
color += renderAurora(rd, blueNoise(gl_FragCoord.xy).b);
#endif
#if defined HALOS && !defined NO_SKY_WORLD
if (rd.y > -0.03 && rainStrength < 0.6 && gLightDir.y > -0.02) {
float tc = (CIRRUS_ALT - CLOUD_CAM.y) / max(rd.y, 0.05);
Weather w = getWeather();
vec2 xz = rd.xz * tc + CLOUD_CAM.xz;
float ice = 0.0;
if (dot(rd, gLightDir) > 0.64) {
#ifdef CLOUD_HIGH_LAYER
ice = saturate(cirrusDensity(xz, w) * 2.2) * 0.75 + 0.25 * smoothstep(0.45, 0.95, w.cirrus);
#endif
ice = max(ice, coldSky * (0.35 + 0.40 * noise2(rd.xz * 3.0 + gTime * 0.02)));
ice *= 1.0 - smoothstep(0.0, 0.6, rainStrength);
}
color += renderHalo(rd, gLightDir, stateFetch(STATE_LIGHT), ice) * smoothstep(-0.03, 0.03, rd.y);
}
#endif
vec4 c = sampleClouds(vUv);
color = color * c.a + c.rgb;
#ifndef NO_SKY_WORLD
color = withHills(color, rd, isEyeInWater == 0 ? skyFilter(rd) : vec3(1.0));
#endif
#ifndef NO_SKY_WORLD
float hillAt = hillDistance(rd);
color = renderRainShafts(rd, color, blueNoise(gl_FragCoord.xy).a, hillAt);
if (length(gStrikePos.xz) < hillAt) color += renderBolt(rd, pixelAngle) * mix(0.45, 1.0, c.a);
#endif
} else {
bool hand = depth < 0.56;
GBufferData g = decodeGBuffer(texelFetch(colortex1, px, 0), texelFetch(colortex2, px, 0), texelFetch(colortex3, px, 0));
vec3 playerPos = viewToPlayer(viewPos);
if (hand) playerPos = rd * 0.5;
float dist = length(playerPos);
Surface s;
s.albedo = g.albedo;
s.normal = g.normal;
s.flatNormal = g.flatNormal;
s.pos = playerPos;
s.view = -rd;
s.blockLight = g.blockLight;
s.skyLight = g.skyLight;
vec4 occ = hand ? vec4(1.0, 0.0, 0.0, 0.0) : filteredAO(px, linearDepth(depth), g.normal);
s.ao = g.ao * occ.r;
s.indirect = occ.gba;
#ifdef TRACED
s.traced = !hand;
#else
s.traced = false;
#endif
s.smoothness = g.smoothness;
s.f0 = g.f0;
s.emission = g.emission;
s.sss = matSubsurface(g.material);
s.material = g.material;
LightEnv env = getLightEnv();
vec4 noise = blueNoise(gl_FragCoord.xy);
vec3 biasN = g.flatNormal;
if (s.sss > 0.0 && dot(biasN, env.lightDir) < 0.0) biasN = -biasN;
ShadowInfo sh = sampleShadow(playerPos, biasN, env.lightDir, noise.xy, SHADOW_BLOCKER_SAMPLES, SHADOW_FILTER_SAMPLES);
sh.light *= 1.0 - float(g.shade) * (1.0 / 3.0);
#ifdef CONTACT_SHADOWS
if (!hand && maxOf(sh.light) > 0.01 && dot(g.flatNormal, env.lightDir) > 0.0)
sh.light *= contactShadow(viewPos, worldDirToView(env.lightDir), noise.z, g.material >= MAT_PLANT && g.material <= MAT_PLANT_UPPER);
#endif
if (!hand && s.skyLight > 0.5) {
vec3 Lv = worldDirToView(env.lightDir);
if (sh.fade < 0.995) sh.beyond = farShadow(viewPos, Lv, noise.z, 0.0);
if (sh.fade > 0.005 && (maxOf(sh.light) > 0.005 || s.sss > 0.0)) {
float land = distantShadow(viewPos, playerPos, env.lightDir, Lv, noise.z);
sh.light *= land;
if (land < 0.5) sh.blockerDepth = max(sh.blockerDepth, 30.0 * (1.0 - land));
}
}
float cs = cloudShadow(playerPos, env.lightDir);
#ifdef SHORE_ON
if (sh.waterDepth > 0.0) gBroad = broadWater(playerPos.xz);
#endif
color = shadeSurface(s, env, sh, cs);
#ifdef LIGHT_OFF_WATER
if (!hand && s.f0 < 0.9) color += s.albedo * lightOffWater(playerPos, s.normal, env.lightDir, env.lightColor * (SUN_STRENGTH * mix(1.9, 1.0, gDayFactor)));
#endif
#if DEBUG_VIEW == 1
color = gDbgDirect;
#elif DEBUG_VIEW == 2
color = gDbgIndirect;
#elif DEBUG_VIEW == 3
color = mix(vec3(gDbgShadow.x * gDbgShadow.y), vec3(0.10, 0.25, 0.85), (1.0 - gDbgShadow.y) * gDbgShadow.x * 0.7);
#elif DEBUG_VIEW == 6
color = vec3(gDbgShadow.z);
#elif DEBUG_VIEW == 7
color = s.normal * 0.5 + 0.5;
#endif
#ifdef CLOUDS
if (!hand && (rd.y <= 0.0 || edgeFadeNow(playerPos) <= 0.0)) {
vec4 c = sampleClouds(vUv);
color = color * c.a + c.rgb;
}
#endif
}
sceneOut = vec4(max(color, vec3(0.0)), 1.0 - gLampShare);
solidOut = sceneOut;
}

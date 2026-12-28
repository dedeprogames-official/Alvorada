#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_COMPOSITE2
#define WORLD_END
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
vec3 eyePlace() { return vec3(((cameraPositionInt + 8192) & 16383) - 8192) + cameraPositionFract; }
vec3 hourly(inout vec3 v, float cell) {
vec3 k = round(v * 3600.0 / cell);
v = k * cell / 3600.0;
return mix(abs(k), vec3(4096.0), equal(k, vec3(0.0)));
}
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
uniform float blindness;
uniform float darknessFactor;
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
uniform float bowFade;
uniform float snowStorm;
uniform float dryStorm;
uniform float coldSky;
uniform float cloudClock;
uniform float yearNow;
uniform float winterSnow;
uniform float inSwamp;
uniform float inDesert;
uniform float inOcean;
uniform float inJungle;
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
#define gameDepth0(p) min(texelFetch(depthtex0, p, 0).r, texelFetch(depthtex1, p, 0).r)
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
const float SKY_DEPTH = 1.9;
#if defined VOXY
uniform sampler2D vxDepthTexOpaque;
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProj;
uniform int vxRenderDistance;
#define farDepthTex0 vxDepthTexTrans
#define farDepth1(p) texelFetch(vxDepthTexOpaque, p, 0).r
#define farProject vxProj
float worldFar() { return max(float(vxRenderDistance) * 16.0, far); }
#else
uniform sampler2D dhDepthTex0;
uniform sampler2D dhDepthTex1;
uniform mat4 dhProjection;
uniform int dhRenderDistance;
#define farDepthTex0 dhDepthTex0
float farDepth1(ivec2 p) { float b = texelFetch(dhDepthTex1, p, 0).r; return b > 0.0 ? b : texelFetch(dhDepthTex0, p, 0).r; }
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
#define sceneDepth1(p) mergeDepth(texelFetch(depthtex1, p, 0).r, farDepth1(p))
#else
const float SKY_DEPTH = 1.0;
float worldFar() { return far; }
#define sceneDepth0(p) gameDepth0(p)
#define sceneDepth1(p) texelFetch(depthtex1, p, 0).r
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
vec3 viewToPlayer(vec3 viewPos) { return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz; }
vec3 viewDirToWorld(vec3 d) { return mat3(gbufferModelViewInverse) * d; }
#define ROUNDS(n) ((n) + min(frameCounter, 0))
const vec3 HOLE_DIR = vec3(-0.88242, 0.40674, 0.23644);
vec3 endTurn(vec3 v) { return vec3(v.x * 0.258819 - v.z * 0.965926, v.y, v.x * 0.965926 + v.z * 0.258819); }
vec3 endUnturn(vec3 v) { return vec3(v.x * 0.258819 + v.z * 0.965926, v.y, v.z * 0.258819 - v.x * 0.965926); }
#ifndef VOXY_PATCH
vec3 toShadowFrame(vec3 p) {
vec3 t = shadowModelView[3].xyz;
t.z -= 100.0 * floor(t.z / 100.0 + 0.5);
vec3 o = t * mat3(shadowModelView);
return endUnturn(p + o) - o;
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
gLightDir = endTurn(gLightDir);
gUpView = normalize(upPosition);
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
const vec4 REGION_SKYA = vec4( 0.0, 576.0, 256.0, 192.0);
const vec4 REGION_SKYB = vec4(256.0, 576.0, 256.0, 192.0);
vec4 atlasSample(vec4 region, vec2 p) {
vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
const float ATM_RG = 6371.0;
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
vec2 envParam(vec3 dir) { return encodeNormal(dir.xzy); }
vec3 envSample(vec3 dir) { return atlasSample(REGION_ENV, envParam(dir)).rgb; }
struct SH1 { vec3 c0; vec3 c1; vec3 c2; vec3 c3; };
vec3 shIrradiance(SH1 sh, vec3 n) {
vec3 e = sh.c0 * 0.282095 + (sh.c1 * n.y + sh.c2 * n.z + sh.c3 * n.x) * (0.488603 * 2.0 / 3.0);
return max(e, vec3(0.0));
}
const int STATE_ENV_SH = 0;
const int STATE_LIGHT = 4;
const int STATE_SKY_SH = 12;
const int STATE_VOID = 11;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
vec3 nightAir(vec3 rd) {
float night = (1.0 - smoothstep(-0.26, -0.08, gSunDir.y));
if (night <= 0.001) return vec3(0.0);
float low = 1.0 - saturate(rd.y);
low *= low * low;
vec3 navy = mix(vec3(0.23, 0.46, 1.10), vec3(0.42, 0.62, 1.00), low) * (0.62 + 1.75 * low);
return navy * (night * NIGHT_BLUE * 0.0150 / pow(max(stateFetch(STATE_EXPOSURE).r, 1.0), 0.80)) * (1.0 - rainStrength);
}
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
uniform sampler3D cloudBillowTex;
const float CLOUD_SEA = 63.0;
const float CLOUD_BASE_ALT = CLOUD_SEA + (CLOUD_ALTITUDE - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_LOW_BASE_ALT = CLOUD_SEA + (max(CLOUD_ALTITUDE - 75.0, 110.0) - CLOUD_SEA) * CLOUD_SCALE;
#ifdef CLOUD_LOW_LAYER
#define CLOUD_SHELL_BASE CLOUD_LOW_BASE_ALT
#else
#define CLOUD_SHELL_BASE CLOUD_BASE_ALT
#endif
float cloudShellBaseBlocks() { return CLOUD_SEA + (CLOUD_SHELL_BASE - CLOUD_SEA) / CLOUD_SCALE; }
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
#ifdef NO_SKY_WORLD
uniform sampler2D endNebulaTex;
uniform sampler2D endGalaxyTex;
uniform sampler2D endPlanetTex;
uniform float endFlashIntensity;
const float NEB_PEAK = 3.0, GAL_PEAK = 4.0;
const float HOLE_D = 27.0;
const vec3 DISC_N = vec3(0.44871, 0.78973, -0.41832);
const float DISC_IN = 2.55, DISC_OUT = 10.8;
float gas3(vec3 p) {
float i = floor(p.z), f = fract(p.z);
f = f * f * (3.0 - 2.0 * f);
return mix(noise2(p.xy + i * vec2(37.0, 17.0)), noise2(p.xy + (i + 1.0) * vec2(37.0, 17.0)), f);
}
float pixelRad() { return 2.0 * gbufferProjectionInverse[1][1] / viewHeight; }
vec2 skyPlane(vec3 d, vec3 dir, vec3 up, float size) {
vec3 ex = normalize(cross(dir, up)), ey = cross(ex, dir);
return vec2(dot(d, ex), dot(d, ey)) / (size * max(dot(d, dir), 0.05));
}
vec4 endNebula(vec3 d) {
vec2 uv = vec2(atan(d.z, d.x) / TAU + 0.5, clamp(asin(clamp(d.y, -1.0, 1.0)) / PI + 0.5, 0.001, 0.999));
vec4 t = textureLod(endNebulaTex, uv, 0.0);
return vec4(t.rgb * t.rgb * NEB_PEAK, t.a);
}
vec3 starHue(float h) {
return h < 0.30 ? vec3(0.62, 0.76, 1.00) : (h < 0.62 ? vec3(1.00, 0.97, 0.92) : (h < 0.84 ? vec3(1.00, 0.82, 0.58) : vec3(1.00, 0.58, 0.40)));
}
vec3 endStars(vec3 d, float scale, float density, float size, float seed, float boost) {
vec3 cell = floor(d * scale);
vec3 h = hash33(cell + seed);
if (h.x > density) return vec3(0.0);
vec3 h2 = hash33(cell + seed + 7.7);
vec3 sp = normalize(cell + 0.25 + 0.5 * h2);
float a = acos(clamp(dot(d, sp), -1.0, 1.0));
float px = 0.7 * pixelRad();
float w = max(size, px);
float m = pow(h.y, 9.0) * boost + 0.05;
return starHue(h.z) * exp(-sqr(a / w)) * m * sqr(size / w) * (0.85 + 0.15 * sin(gTime * (1.0 + 3.0 * h.z) + h.x * 900.0));
}
vec3 endBeacons(vec3 d) {
vec3 sum = vec3(0.0);
const float S = 5.0;
vec3 cell = floor(d * S);
vec3 h = hash33(cell + 61.0);
if (h.x < 0.20) {
vec3 sp = normalize(cell + 0.3 + 0.4 * hash33(cell + 13.0));
float c = dot(d, sp);
if (c > 0.996) {
vec3 ex = normalize(cross(sp, vec3(0.31, 0.95, 0.05))), ey = cross(ex, sp);
vec2 q = vec2(dot(d, ex), dot(d, ey)) / mix(0.6, 1.35, h.y);
float r = length(q);
float core = exp(-sqr(r / 0.0016)) * 5.0 + 0.0000045 / (r * r + 0.0000035) * 0.35;
float cross4 = exp(-abs(q.x) * 1500.0) * exp(-abs(q.y) * 95.0) + exp(-abs(q.y) * 1500.0) * exp(-abs(q.x) * 95.0);
sum = starHue(h.z) * (core + cross4 * 0.9) * smoothstep(0.996, 0.9985, c);
}
}
return sum;
}
vec4 galaxyAt(vec2 q, float kind, float foot) {
if (max(abs(q.x), abs(q.y)) > 0.985) return vec4(0.0, 0.0, 0.0, 1.0);
vec2 u = q / 1.04 * 0.5 + 0.5;
float lod = clamp(log2(max(foot * 512.0, 1.0)), 0.0, 4.0), l0 = min(floor(lod), 3.0);
vec4 s = vec4(0.0);
for (int i = 0; i < 2; i++) {
float l = l0 + float(i), n = exp2(-l), y0 = l < 0.5 ? 0.0 : 1.0 - exp2(1.0 - l);
vec2 p = l < 0.5 ? u : vec2(1.0, y0) + u * n;
float w = i == 0 ? 1.0 - (lod - l0) : lod - l0;
if (w > 0.0) s += textureLod(endGalaxyTex, vec2(p.x / 1.5, (p.y + kind) * 0.5), 0.0) * w;
}
return vec4(s.rgb * s.rgb * GAL_PEAK, s.a);
}
void galaxy(inout vec3 sky, vec3 d, vec3 dir, vec3 up, float size, float flat_, float kind, float turn_, float shine) {
float c = dot(d, dir);
if (c < cos(min(size * 1.45, 1.5))) return;
vec2 q = skyPlane(d, dir, up, size);
q.x /= flat_;
if (dot(q, q) > 1.0) return;
float a = turn_ + gTime * (6.2831853 / 3600.0), ca = cos(a), sa = sin(a);
vec4 g = galaxyAt(vec2(ca * q.x - sa * q.y, sa * q.x + ca * q.y), kind, pixelRad() / (size * sqrt(flat_)));
sky = sky * g.a + g.rgb * shine;
}
void galaxyEdge(inout vec3 sky, vec3 d, vec3 dir, vec3 up, float size, float shine) {
if (dot(d, dir) < cos(size * 1.3)) return;
vec2 q = skyPlane(d, dir, up, size);
float x = abs(q.y), y = q.x;
if (x > 1.15) return;
float n = noise2(q * vec2(46.0, 13.0) + 5.0) * 0.6 + noise2(q * vec2(95.0, 31.0) + 19.0) * 0.4, m = noise2(q.yx * vec2(90.0, 260.0) + 3.0);
float warp = y - 0.016 * x * x * sign(q.y);
float disc = exp(-abs(warp) / (0.013 + 0.020 * x)) * exp(-x * 3.0) * (1.0 - smoothstep(0.6, 1.12, x));
float bulge = exp(-pow(length(vec2(q.y, y * 1.25)) * 15.0, 0.85));
vec3 col = mix(vec3(1.0, 0.80, 0.54), vec3(0.52, 0.66, 1.15), smoothstep(0.08, 0.60, x)) * disc * (0.65 + 0.8 * m) * 1.5 + vec3(1.0, 0.80, 0.54) * bulge * 2.2;
float lane = exp(-sqr((warp + 0.006 * (n - 0.5)) / (0.0075 + 0.006 * n))) * (1.0 - smoothstep(0.25, 0.95, x));
col *= mix(vec3(1.0), vec3(0.20, 0.10, 0.055), lane * 0.92);
sky = sky * (1.0 - 0.8 * lane * disc) + col * shine;
}
vec3 farGalaxies(vec3 d) {
const float S = 11.0;
vec3 cell = floor(d * S);
vec3 h = hash33(cell + 211.0);
if (h.x > 0.20) return vec3(0.0);
vec3 h2 = hash33(cell + 97.0);
vec3 sp = normalize(cell + 0.3 + 0.4 * h2);
float c = dot(d, sp);
if (c < 0.9985) return vec3(0.0);
vec3 ex = normalize(cross(sp, h2 - 0.5)), ey = cross(ex, sp);
vec2 q = vec2(dot(d, ex), dot(d, ey) / mix(0.22, 0.85, h.y)) / mix(0.0035, 0.0115, h.z * h.z);
float r = length(q);
return mix(vec3(1.0, 0.78, 0.55), vec3(0.60, 0.74, 1.0), smoothstep(0.2, 1.6, r) * h2.x) * (exp(-r * 1.8) * 0.34 + exp(-r * r * 12.0) * 0.45);
}
vec3 deadStar(vec3 d, vec3 dir, vec3 up, float size, float lobes, float seed) {
if (dot(d, dir) < cos(size * 2.1)) return vec3(0.0);
vec2 q = skyPlane(d, dir, up, size);
float r = length(q), a = atan(q.y, q.x);
if (r > 2.0) return vec3(0.0);
vec2 e = q / max(r, 1e-3);
float n = noise2(q * 4.5 + seed) * 0.55 + noise2(q * 11.0 + seed + 7.0) * 0.30 + noise2(q * 26.0 + seed + 3.0) * 0.15;
float ray = noise2(e * 9.0 + r * 0.9 + seed) * 0.6 + noise2(e * 21.0 + r * 1.3 + seed + 5.0) * 0.4;
float rr = r * mix(1.0, 0.62 + 0.90 * abs(e.y), lobes) + (n - 0.5) * 0.28;
float shell = exp(-sqr((rr - 0.66) / 0.15)), inner = (1.0 - smoothstep(0.15, 0.75, rr)), outer = exp(-sqr((rr - 0.98) / 0.24));
vec3 col = vec3(0.06, 0.62, 0.72) * inner * (0.30 + 0.7 * n) * 0.65 + mix(vec3(0.22, 0.85, 0.62), vec3(1.0, 0.62, 0.16), smoothstep(0.50, 0.76, rr)) * shell * (0.35 + 1.0 * ray);
col += vec3(1.0, 0.16, 0.13) * outer * (0.15 + 1.2 * ray * ray) * 0.62 + vec3(0.36, 0.10, 0.42) * exp(-r * 2.2) * 0.12;
col += vec3(0.70, 0.85, 1.0) * exp(-sqr(r * size / max(0.0016, pixelRad() * 0.8))) * 3.0;
return col * (1.0 - smoothstep(1.2, 2.0, r));
}
vec3 supernova(vec3 d, vec3 dir, float size) {
if (dot(d, dir) < cos(size * 1.6)) return vec3(0.0);
vec2 q = skyPlane(d, dir, vec3(0.2, 1.0, 0.1), size);
q.y *= 1.18;
float r = length(q);
if (r > 1.5) return vec3(0.0);
vec2 w = vec2(noise2(q * 2.6 + 3.0), noise2(q * 2.6 + 19.0)) - 0.5;
float z = sqrt(max(1.0 - r * r, 0.0));
vec3 b = vec3(q + w * 0.5, z);
float t1 = 1.0 - abs(2.0 * gas3(b * 5.2 + 5.0) - 1.0), t2 = 1.0 - abs(2.0 * gas3(vec3(b.xy, -z) * 6.1 + 23.0) - 1.0), t3 = 1.0 - abs(2.0 * gas3(b * 13.0 + 41.0) - 1.0);
float web = pow(t1, 7.0) + pow(t2, 7.0) * 0.8 + pow(t3, 6.0) * 0.45 * t1;
float rim = smoothstep(1.06 + w.x * 0.22, 0.80 + w.x * 0.22, r);
vec3 hot = mix(vec3(1.0, 0.30, 0.10), vec3(0.98, 0.72, 0.30), (1.0 - smoothstep(0.35, 0.95, r))), green = vec3(0.20, 0.80, 0.62);
vec3 col = mix(hot, green, smoothstep(0.55, 0.8, noise2(q * 3.0 + 51.0))) * web * rim * (0.65 + 0.6 * smoothstep(0.3, 1.0, r));
col += vec3(0.28, 0.46, 1.0) * exp(-r * r * 3.2) * (0.35 + 0.65 * noise2(q * 7.0 + w * 3.0)) * 0.62;
return col * 0.85 + vec3(0.75, 0.85, 1.0) * exp(-sqr(r * size / max(0.0013, pixelRad() * 0.7))) * 2.2;
}
vec3 pulsar(vec3 d, vec3 dir) {
if (dot(d, dir) < 0.975) return vec3(0.0);
vec2 q = skyPlane(d, dir, vec3(0.5, 1.0, 0.0), 1.0);
float r = length(q), th = gTime * (6.2831853 * 1089.0 / 3600.0), px = max(0.0011, pixelRad() * 0.7);
vec2 ax = normalize(vec2(sin(0.45 * sin(th)) + 0.35, cos(0.45 * sin(th))));
float along = dot(q, ax), across = abs(dot(q, vec2(-ax.y, ax.x)));
float near_ = 0.5 + 0.5 * cos(th), beam = exp(-across / (0.0012 + 0.030 * abs(along))) * exp(-abs(along) / 0.065);
float flash = pow(near_, 14.0);
float rings = exp(-sqr((length(vec2(dot(q, vec2(-ax.y, ax.x)) * 0.42, along)) - 0.020) / 0.0035)) + 0.6 * exp(-sqr((length(vec2(dot(q, vec2(-ax.y, ax.x)) * 0.42, along)) - 0.035) / 0.005));
return vec3(0.55, 0.70, 1.0) * (exp(-sqr(r / px)) * (2.0 + 9.0 * flash) + beam * (0.10 + 0.55 * near_) + 0.000035 / (r * r + 0.00003) * (0.10 + 0.5 * flash)) + vec3(0.40, 0.46, 1.0) * rings * 0.14;
}
vec3 comet(vec3 d, vec3 dir) {
if (dot(d, dir) < 0.90) return vec3(0.0);
vec3 away = normalize(dir - HOLE_DIR * dot(dir, HOLE_DIR));
vec3 ex = normalize(away - dir * dot(away, dir)), ey = cross(dir, ex);
vec2 q = vec2(dot(d, ex), dot(d, ey)) / dot(d, dir);
float x = q.x, r = length(q);
vec3 col = vec3(0.62, 1.0, 0.86) * (0.000055 / (r * r + 0.000022)) * exp(-r * 42.0);
if (x > -0.004) {
float xx = max(x, 0.0);
float yd = q.y - xx * xx * 0.85, wd = 0.0026 + 0.135 * xx;
float streak = 0.72 + 0.56 * noise2(vec2(yd / wd * 5.0 + 9.0, xx * 7.0));
col += vec3(1.0, 0.84, 0.62) * exp(-sqr(yd / wd)) * exp(-xx / 0.105) * 0.50 * streak * smoothstep(-0.004, 0.006, x);
float yi = q.y + xx * 0.06, wi = 0.0017 + 0.030 * xx;
float knot = 0.45 + 1.1 * noise2(vec2(xx * 60.0 - gTime * 0.55, yi / wi * 1.6 + 3.0));
col += vec3(0.26, 0.52, 1.0) * exp(-sqr(yi / wi)) * exp(-xx / 0.17) * 0.62 * knot * smoothstep(-0.004, 0.006, x);
}
return col * smoothstep(0.90, 0.93, dot(d, dir));
}
vec3 shooting(vec3 d) {
vec3 sum = vec3(0.0);
for (int k = 0; k < 3; k++) {
float life = gTime / 2.9 + float(k) * 0.37, n = floor(life), f = fract(life) * 3.2;
if (f > 1.0) continue;
vec3 h = hash33(vec3(n, float(k) * 7.0, 3.0)), h2 = hash33(vec3(n, float(k) * 7.0, 19.0));
vec3 a = normalize(h - 0.5), b = normalize(cross(a, h2 - 0.5));
vec3 at = normalize(a + b * (f * 0.34));
if (dot(d, at) < 0.97) continue;
vec2 q = vec2(dot(d - at, normalize(b - at * dot(b, at))), dot(d, cross(a, b)));
float w = max(0.0007, pixelRad() * 0.55);
sum += mix(vec3(0.80, 0.90, 1.0), vec3(1.0, 0.80, 0.60), h2.z) * exp(-sqr(q.y / w)) * exp(min(q.x, 0.0) * 15.0) * step(q.x, w * 2.0) * sin(f * PI) * 1.1;
}
return sum;
}
vec3 endDeep(vec3 d, bool fine) {
vec4 gas = endNebula(d);
vec3 sky = vec3(0.0);
if (fine) {
sky += farGalaxies(d) * 0.70;
sky += endStars(d, 62.0, 0.120, 0.0013, 5.0, 3.0);
sky += endStars(d, 128.0, 0.190, 0.0010, 19.0, 1.7) * 0.80;
sky += endStars(d, 236.0, 0.330, 0.0008, 43.0, 0.9) * 0.60;
float gc = acos(clamp(dot(d, vec3(-0.43301, 0.86603, 0.25000)), -1.0, 1.0)) / 0.046, gd = acos(clamp(dot(d, vec3(0.71985, -0.64279, -0.26200)), -1.0, 1.0)) / 0.034;
gc = min(gc, gd);
if (gc < 3.0) sky += (endStars(d, 420.0, saturate(1.25 / (1.0 + gc * gc * 3.0)), 0.0008, 71.0, 1.6) * 2.4 + vec3(1.0, 0.86, 0.62) * 0.16 * exp(-gc * gc * 2.2)) * (1.0 - smoothstep(2.0, 3.0, gc));
float y = acos(clamp(dot(d, vec3(0.03188, 0.40674, -0.91299)), -1.0, 1.0)) / 0.050;
if (y < 2.2) {
vec3 b = vec3(0.0);
for (int i = 0; i < 7; i++) {
vec3 h = hash33(vec3(float(i), 5.0, 77.0)); vec3 s = normalize(vec3(0.03188, 0.40674, -0.91299) + (h - 0.5) * 0.085);
float a = acos(clamp(dot(d, s), -1.0, 1.0)), px = max(0.0012, pixelRad() * 0.7);
b += vec3(0.50, 0.70, 1.0) * ((exp(-sqr(a / px)) * 2.6 + 0.0000030 / (a * a + 0.0000030)) * (0.5 + h.z) + 0.10 * exp(-a * 62.0) * (0.35 + 1.1 * noise2(d.xy * 70.0 + d.z * 50.0)));
}
sky += b * (1.0 - smoothstep(1.6, 2.2, y));
}
}
vec3 far_ = vec3(0.0);
galaxy(far_, d, vec3(-0.49808, 0.58779, -0.63751), normalize(vec3(0.62, 0.66, 0.10)), 0.335, 0.60, 0.0, 0.9, 0.95);
galaxy(far_, d, vec3(-0.31891, -0.84805, -0.42321), normalize(vec3(0.75, 0.20, -0.40)), 0.270, 0.46, 1.0, 2.0, 0.85);
galaxyEdge(far_, d, vec3(0.30732, 0.10453, 0.94585), normalize(vec3(0.55, 0.72, 0.10)), 0.165, 0.80);
if (fine) {
galaxy(far_, d, vec3(-0.06534, 0.88295, 0.46490), normalize(vec3(0.9, 0.1, 0.3)), 0.070, 0.42, 1.0, 1.0, 0.62);
galaxy(far_, d, vec3(-0.98650, 0.13917, -0.08631), normalize(vec3(0.1, 0.9, 0.5)), 0.040, 0.30, 0.0, 4.0, 0.60);
galaxy(far_, d, vec3(0.55667, 0.50000, 0.66341), normalize(vec3(0.3, 0.5, -0.8)), 0.050, 0.85, 0.0, 2.2, 0.55);
galaxy(far_, d, vec3(0.17354, -0.03490, -0.98421), normalize(vec3(0.8, 0.5, 0.0)), 0.052, 0.36, 1.0, 5.1, 0.60);
galaxy(far_, d, vec3(-0.33455, 0.20791, -0.91916), normalize(vec3(0.5, 0.9, 0.0)), 0.034, 0.70, 0.0, 3.1, 0.55);
galaxy(far_, d, vec3(-0.60402, -0.76604, 0.21985), normalize(vec3(0.4, -0.2, 0.9)), 0.072, 0.55, 0.0, 0.3, 0.60);
galaxyEdge(far_, d, vec3(-0.81380, 0.34202, -0.46985), normalize(vec3(0.25, 0.95, 0.10)), 0.050, 0.55);
far_ += deadStar(d, vec3(0.26709, -0.40674, 0.87363), normalize(vec3(0.3, 1.0, 0.0)), 0.047, 0.0, 3.0) * 0.46;
far_ += deadStar(d, vec3(-0.57886, 0.80902, -0.10207), normalize(vec3(0.7, 0.4, 0.5)), 0.026, 0.0, 21.0) * 0.50;
far_ += deadStar(d, vec3(-0.94192, 0.08716, -0.32433), normalize(vec3(0.2, 0.9, -0.5)), 0.038, 1.0, 47.0) * 0.50;
}
sky = (sky + far_) * gas.a + gas.rgb;
if (fine) {
sky += endBeacons(d) * 0.60 * sqrt(gas.a);
sky += supernova(d, vec3(-0.73400, 0.15643, 0.66089), 0.085) * 0.44 * mix(gas.a, 1.0, 0.75);
sky += pulsar(d, vec3(-0.06959, 0.06976, -0.99513)) * 0.55;
sky += comet(d, vec3(-0.67596, 0.69466, -0.24603)) * 0.62;
sky += shooting(d) * 0.8;
}
return sky;
}
vec4 discGas(vec3 p, vec3 v) {
float rho = length(p);
if (rho < DISC_IN || rho > DISC_OUT) return vec4(0.0);
vec3 e1 = normalize(cross(DISC_N, vec3(0.3, 0.1, 1.0))), e2 = cross(DISC_N, e1);
float phi = atan(dot(p, e2), dot(p, e1));
const float PERIOD = 45.0;
float speed = 1.9 / (rho * sqrt(rho)), life = gTime / PERIOD, n = 0.0, w2 = 0.0;
for (int k = 0; k < 2; k++) {
float f = life + 0.5 * float(k), age = fract(f), w = 1.0 - abs(2.0 * age - 1.0), seed = floor(f) * 5.3 + float(k) * 31.0;
float a = phi - speed * (age - 0.5) * PERIOD + (rho - 6.0) * 0.10;
vec3 q = vec3(vec2(cos(a), sin(a)) * 2.6 + seed, log(rho) * 7.5);
float s = gas3(q) - 0.5;
q.xy += s * 0.9;
float m = s * 0.55 + (gas3(q * vec3(2.3, 2.3, 2.9) + 11.0) - 0.5) * 0.42 + (gas3(q * vec3(5.1, 5.1, 8.3) + 5.0) - 0.5) * 0.34 + (gas3(q * vec3(10.0, 10.0, 18.0) + 3.0) - 0.5) * 0.24;
n += m * w; w2 += w * w;
}
n = n / sqrt(max(w2, 0.25)) + 0.5;
float x = (rho - DISC_IN) / (DISC_OUT - DISC_IN);
float body = smoothstep(0.0, 0.035, x) * exp(-x * x * 2.6) * (1.0 - smoothstep(0.62, 1.0, x));
float dens = saturate((n - 0.5) * 2.2 + body * 0.80) * smoothstep(0.0, 0.30, body);
float heat = pow(DISC_IN / rho, 1.9);
vec3 col = mix(vec3(0.60, 0.060, 0.120), vec3(1.0, 0.34, 0.085), smoothstep(0.07, 0.24, heat));
col = mix(col, vec3(1.0, 0.70, 0.36), smoothstep(0.22, 0.52, heat));
col = mix(col, vec3(1.0, 0.93, 0.86), smoothstep(0.50, 0.98, heat));
float beta = min(0.70 / sqrt(max(rho - 1.0, 0.5)), 0.55);
float shift = 1.0 / (1.0 + beta * dot(cross(DISC_N, p / rho), v));
float boost = pow(shift, 2.1);
col = mix(col * vec3(1.0, 0.80, 0.66), mix(col, vec3(0.90, 0.95, 1.0) * maxOf(col), 0.35 * saturate(shift - 1.0)), smoothstep(0.72, 1.1, shift));
float shine = (0.10 + 12.0 * heat * heat) * (0.30 + 1.4 * dens);
return vec4(col * shine * boost * smoothstep(0.0, 0.22, dens) * (1.0 + 1.2 * endFlashIntensity), min(dens * 1.5, 1.0) * mix(0.98, 0.55, x));
}
bool throughHole(inout vec3 rd, float dither, out vec3 light, out float through) {
light = vec3(0.0); through = 1.0;
const float R = 15.0;
float c = dot(rd, HOLE_DIR);
float b2 = HOLE_D * HOLE_D * (1.0 - c * c);
if (c < 0.0 || b2 > R * R) return true;
vec3 x = -HOLE_DIR * HOLE_D + rd * (HOLE_D * c - sqrt(R * R - b2)), v = rd;
vec3 am = cross(x, v); float h2 = dot(am, am);
float side = dot(x, DISC_N), glow = 0.0, jet = 0.0;
for (int i = 0; ; i++) {
float r2 = dot(x, x), r = i < 128 ? sqrt(r2) : 0.0;
if (r < 1.02) { light += (vec3(1.0, 0.55, 0.22) * glow + vec3(0.36, 0.46, 1.0) * jet) * through; return false; }
if (r > R + 0.05 && dot(x, v) > 0.0) break;
float dt = max(0.035, (r - 0.85) * 0.135) * (i == 0 ? 0.25 + 0.75 * dither : 1.0);
v += x * (-1.5 * h2 / (r2 * r2 * r)) * dt * smoothstep(R, R * 0.55, r);
vec3 x1 = x + v * dt;
float s1 = dot(x1, DISC_N);
glow += exp(-abs(s1) / (0.05 + 0.045 * r) - 0.62 * max(r - DISC_IN, 0.0)) * smoothstep(DISC_IN - 0.9, DISC_IN + 0.2, r) * dt * 0.50;
vec3 w0 = x - DISC_N * side, dw = (x1 - x) - DISC_N * (s1 - side);
float L2 = max(dot(dw, dw), 1e-6), tm = -dot(w0, dw) / L2, up = abs(mix(side, s1, clamp(tm, 0.0, 1.0))), wide = 0.13 + 0.050 * up;
float k = sqrt(L2) / wide, off2 = dot(w0 + dw * tm, w0 + dw * tm);
jet += exp(-off2 / (wide * wide)) * (tanh(1.2 * k * (1.0 - tm)) + tanh(1.2 * k * tm)) * 0.886 / k * dt
* smoothstep(1.0, 2.8, up) * exp(-up * 0.22) * (0.50 + 1.0 * noise2(vec2(up * 1.1 - gTime * 0.35, s1 > 0.0 ? 3.0 : 9.0))) * 0.34;
if (side * s1 < 0.0) {
vec4 g = discGas(mix(x, x1, side / (side - s1)), normalize(v));
light += (g.rgb + vec3(0.36, 0.46, 1.0) * jet) * through; jet = 0.0;
through *= 1.0 - g.a;
if (through < 0.01) { through = 0.0; break; }
}
side = s1; x = x1;
}
light += vec3(1.0, 0.55, 0.22) * glow + vec3(0.36, 0.46, 1.0) * jet * through;
rd = normalize(v);
return true;
}
const vec3 GIANT_DIR = vec3(0.38458, 0.32557, -0.86377), BROKEN_DIR = vec3(0.23653, 0.58779, 0.77367);
const float GIANT_R = 0.098, BROKEN_R = 0.082;
const vec3 GIANT_AXIS = vec3(0.3420, 0.9063, -0.2486);
float ball(vec3 rd, vec3 dir, float size, out vec3 n, out float rim) {
float D = 1.0 / sin(size), c = dot(rd, dir), b2 = D * D * (1.0 - c * c), b = sqrt(b2), px = D * pixelRad() * 0.6;
vec3 o = -dir * D;
n = normalize(o + rd * (D * c - sqrt(max(1.0 - b2, 0.0))));
rim = b;
return c < 0.0 ? 0.0 : 1.0 - smoothstep(1.0 - px, 1.0 + px, b);
}
void giant(inout vec3 sky, vec3 rd, bool fine) {
if (dot(rd, GIANT_DIR) < cos(GIANT_R * 2.9)) return;
vec3 n; float b, cover = ball(rd, GIANT_DIR, GIANT_R, n, b);
float day = dot(n, HOLE_DIR);
if (fine) {
for (int i = 0; i < 2; i++) {
vec3 at = normalize(GIANT_DIR + (i == 0 ? vec3(-0.170, 0.030, -0.060) : vec3(0.150, -0.060, 0.075))), m; float mb;
float mc = ball(rd, at, i == 0 ? 0.0135 : 0.0085, m, mb);
if (mc > 0.0) {
float cr = gas3(m * 4.0 + float(i) * 9.0) * 0.6 + gas3(m * 9.0 + 3.0) * 0.4;
sky = mix(sky, mix(vec3(0.46, 0.42, 0.40), vec3(0.42, 0.50, 0.62), float(i)) * (0.45 + 0.9 * cr) * (vec3(1.0, 0.80, 0.60) * max(dot(m, HOLE_DIR), 0.0) * 0.85 + vec3(0.012, 0.010, 0.024)), mc);
}
}
}
vec3 haze = mix(vec3(1.0, 0.36, 0.22), vec3(0.40, 0.50, 1.0), smoothstep(-0.10, 0.12, day)) * exp(-max(b - 1.0, 0.0) / 0.016) * smoothstep(-0.30, 0.35, day);
sky += haze * 0.55 * (1.0 - cover);
if (cover <= 0.0) return;
vec3 ax = normalize(cross(GIANT_AXIS, vec3(1.0, 0.0, 0.0))), ay = cross(GIANT_AXIS, ax), m = vec3(dot(n, ax), dot(n, GIANT_AXIS), dot(n, ay));
vec2 uv = vec2(atan(m.z, m.x) / TAU + gTime * (2.0 / 3600.0) + 0.115, asin(clamp(m.y, -1.0, 1.0)) / PI + 0.5);
vec4 tex = textureLod(endPlanetTex, uv, 0.0);
if (fine) for (int i = 0; i < 3; i++) tex = mix(tex, textureLod(endPlanetTex, uv + vec2(i == 0 ? 0.0011 : -0.0011, i == 1 ? 0.0018 : -0.0018), 0.0), 1.0 / float(i + 2));
vec3 paint = srgbToLinear(tex.rgb);
float ndv = max(-dot(n, rd), 0.0), sun = smoothstep(-0.10, 0.16, day) * (max(day, 0.0) * 0.92 + 0.04);
vec3 col = paint * mix(vec3(1.0, 0.42, 0.20), vec3(1.0, 0.86, 0.68), smoothstep(0.0, 0.34, day)) * sun * 1.5;
col = mix(col, vec3(0.34, 0.40, 0.95) * (smoothstep(-0.16, 0.45, day) * 0.58 + 0.006), pow(1.0 - ndv, 2.6) * 0.70);
float night = (1.0 - smoothstep(-0.16, 0.10, day)), pole = acos(clamp(abs(m.y), 0.0, 1.0));
col += paint * vec3(0.020, 0.015, 0.042);
col += mix(vec3(0.10, 0.95, 0.62), vec3(0.62, 0.20, 1.0), smoothstep(0.28, 0.44, pole)) * exp(-sqr((pole - 0.33) / 0.060)) * (0.35 + 1.0 * gas3(vec3(uv.x * 90.0, pole * 3.0, gTime * 0.12))) * night * 0.16;
if (fine && night > 0.0) {
vec2 g = uv * vec2(30.0, 16.0); vec3 h = hash33(vec3(floor(g), floor(gTime * 0.9)));
if (h.x < 0.07) { vec2 q = fract(g) - (0.25 + 0.5 * h.yz); float f = fract(gTime * 0.9); col += vec3(0.62, 0.70, 1.0) * exp(-dot(q, q) * 50.0) * (exp(-f * 9.0) + 0.7 * exp(-abs(f - 0.28) * 26.0)) * night * (0.8 + 4.0 * endFlashIntensity); }
}
sky = mix(sky, col, cover);
}
void brokenWorld(inout vec3 sky, vec3 rd, bool fine) {
float c = dot(rd, BROKEN_DIR);
if (c < cos(BROKEN_R * 3.0)) return;
float D = 1.0 / sin(BROKEN_R);
float a = 0.55 + 0.45 * sin(gTime * (6.2831853 * 12.0 / 3600.0)); vec3 ez = -BROKEN_DIR, ex = normalize(cross(vec3(0.15, 1.0, 0.1), ez)), ey = cross(ez, ex);
vec3 fx = ex * cos(a) + ez * sin(a), fz = -ex * sin(a) + ez * cos(a);
mat3 M = mat3(fx, ey, fz);
vec3 o = (-BROKEN_DIR * D) * M, v = rd * M, L = HOLE_DIR * M;
float b2 = dot(o, o) - sqr(dot(o, v));
sky += vec3(1.0, 0.34, 0.08) * (0.050 / (0.10 + b2 * 1.9)) * (1.0 - smoothstep(2.6, 5.8, b2)) * 0.55;
const int N = 20;
vec3 seed[N]; float push[N];
for (int i = 0; i < N; i++) {
float y = 1.0 - 2.0 * (float(i) + 0.5) / float(N), p = float(i) * 2.39996; vec3 h = hash33(vec3(float(i), 3.0, 9.0)) - 0.5;
seed[i] = normalize(vec3(sqrt(1.0 - y * y) * cos(p), y, sqrt(1.0 - y * y) * sin(p)) + h * 1.15) * (0.66 + 0.55 * h.x);
push[i] = 0.055 + 0.95 * pow(smoothstep(-0.25, 1.0, dot(normalize(seed[i]), normalize(vec3(0.80, 0.45, 0.28)))), 2.2) * (0.7 + 0.9 * (h.z + 0.5)) + 0.05 * (h.y + 0.5) + 0.012 * sin(gTime * 0.23 + float(i) * 1.7);
}
float best = 1e9; vec3 bn = vec3(0.0), bp = vec3(0.0); bool crust = false;
{ float B = dot(o, v), C = dot(o, o) - 0.1369, d = B * B - C; if (d > 0.0) { best = -B - sqrt(d); bp = o + v * best; bn = bp / 0.37; } }
bool heart = best < 1e8;
for (int i = 0; i < N; i++) {
vec3 oi = o - seed[i] * push[i];
float B = dot(oi, v), C = dot(oi, oi) - 1.0, d = B * B - C;
if (d <= 0.0) continue;
float t0 = -B - sqrt(d), t1 = -B + sqrt(d); vec3 n0 = oi + v * t0; bool skin = true;
for (int j = 0; j < N; j++) {
if (j == i) continue;
vec3 pn = seed[j] - seed[i]; float k = 0.5 * (dot(seed[j], seed[j]) - dot(seed[i], seed[i])) - 0.009, den = dot(pn, v), num = k - dot(pn, oi);
if (abs(den) < 1e-5) { if (num < 0.0) { t1 = -1.0; break; } continue; }
float t = num / den;
if (den > 0.0) t1 = min(t1, t); else if (t > t0) { t0 = t; n0 = normalize(pn); skin = false; }
if (t0 > t1) break;
}
if (t0 < t1 && t0 < best && t1 > 0.0) { best = t0; bn = skin ? normalize(n0) : n0; bp = oi + v * t0; crust = skin; heart = false; }
}
if (best > 1e8) return;
float r = length(bp), lit; vec3 col;
if (heart) {
float n = gas3(bp * 9.0 + gTime * 0.05) * 0.6 + gas3(bp * 21.0 - gTime * 0.04) * 0.4;
col = mix(vec3(0.95, 0.16, 0.02), vec3(1.0, 0.72, 0.26), smoothstep(0.30, 0.66, n)) * (1.6 + 1.4 * smoothstep(0.45, 0.75, n));
} else {
vec3 w = vec3(gas3(bp * 5.0), gas3(bp * 5.0 + 17.0), gas3(bp * 5.0 + 41.0)) - 0.5;
if (crust) {
float land = gas3(bp * 2.6 + w * 0.8 + 3.0) * 0.55 + gas3(bp * 6.5 + 9.0) * 0.30 + gas3(bp * 15.0 + 2.0) * 0.15, fineN = gas3(bp * 23.0 + 5.0) * 0.6 + gas3(bp * 51.0 + 7.0) * 0.4;
col = mix(vec3(0.16, 0.12, 0.20), vec3(0.80, 0.75, 0.53), smoothstep(0.42, 0.50, land)) * (0.50 + 1.0 * fineN);
col = mix(col, vec3(0.36, 0.15, 0.46), smoothstep(0.58, 0.72, gas3(bp * 4.1 + 31.0)) * 0.75);
bn = normalize(bn + w * 0.9);
lit = 1.0;
} else {
float lay = 0.5 + 0.5 * sin(r * 46.0 + w.x * 9.0);
col = mix(vec3(0.15, 0.10, 0.10), vec3(0.30, 0.21, 0.18), lay) * (0.7 + 0.8 * gas3(bp * 13.0));
bn = normalize(bn + w * 1.3);
lit = 1.0;
}
float l = max(dot(bn, L), 0.0), core = max(dot(bn, -normalize(bp)), 0.0) / (0.35 + 1.6 * r * r);
col *= vec3(1.0, 0.80, 0.58) * l * 1.25 + vec3(0.016, 0.013, 0.034) + vec3(1.0, 0.36, 0.09) * core * 0.75;
if (!crust) {
float heat = (1.0 - smoothstep(0.28, 0.86, r + w.y * 0.30)), vein = smoothstep(0.72, 0.93, 1.0 - abs(2.0 * gas3(bp * 7.0 + 51.0) - 1.0));
col += mix(vec3(0.75, 0.06, 0.01), vec3(1.0, 0.50, 0.12), heat) * (heat * heat * 1.5 + vein * (1.0 - smoothstep(0.5, 1.05, r)) * 0.65);
}
}
sky = mix(sky, col, 1.0);
}
bool boulders(vec3 rd, vec3 amb, out vec3 col, out float far_) {
const float CELL = 34.0, THICK = 34.0, LEVEL = -58.0;
col = vec3(0.0); far_ = 0.0;
float down = -rd.y;
if (down < 0.03) return false;
float H = cameraPosition.y - LEVEL;
float t0 = max((H - THICK) / down, 2.0), t1 = min((H + THICK) / down, 900.0);
if (t1 <= t0) return false;
vec3 drift = vec3(0.55, 0.0, 0.20), rounds = hourly(drift, CELL);
vec2 base = eyePlace().xz + drift.xz * mod(gTime, 3600.0);
vec2 dir = rd.xz, pos = (base + dir * t0) / CELL, cell = floor(pos);
vec2 inv = 1.0 / (abs(dir) + 1e-5), stp = vec2(dir.x < 0.0 ? -1.0 : 1.0, dir.y < 0.0 ? -1.0 : 1.0);
vec2 side = (stp * (cell - pos) + stp * 0.5 + 0.5) * inv * CELL + t0;
for (int i = 0; i < 32; i++) {
vec2 one = mod(cell, rounds.xz);
vec3 h = hash33(vec3(one, 17.0));
if (h.x < 0.95 * smoothstep(0.48, 0.68, noise2(one * 0.17 + 5.0))) {
vec3 h2 = hash33(vec3(one, 91.0));
float r = mix(0.8, 11.0, pow(h.y, 4.0));
vec3 ctr = vec3((cell.x + 0.5 + (h2.x - 0.5) * 0.45) * CELL - base.x, (h2.z - 0.5) * (THICK * 1.7 - r) - H, (cell.y + 0.5 + (h2.y - 0.5) * 0.45) * CELL - base.y);
vec3 a1 = normalize(h - 0.5 + 1e-3), a2 = normalize(cross(a1, h2 - 0.5 + 1e-3));
float spin = gTime * (6.2831853 / 3600.0) * floor(17.0 + 57.0 * h.z) + h2.x * 6.0; a2 = a2 * cos(spin) + cross(a1, a2) * sin(spin);
vec3 o = -ctr; float k1 = 0.35 + 0.9 * h2.y, k2 = 0.15 + 0.6 * h2.x;
vec3 rs = rd + a1 * dot(rd, a1) * k1 + a2 * dot(rd, a2) * k2, os = o + a1 * dot(o, a1) * k1 + a2 * dot(o, a2) * k2;
float A = dot(rs, rs), B = dot(rs, os), C = dot(os, os) - r * r, D = B * B - A * C;
if (D > 0.0) {
float t = (-B - sqrt(D)) / A;
if (t > 1.0) {
vec3 q = os + rs * t, n = q / r;
n = normalize(n + a1 * dot(n, a1) * k1 + a2 * dot(n, a2) * k2);
vec3 g = vec3(dot(q, a1), dot(q, a2), dot(q, cross(a1, a2))) / r * 2.2 + h * 40.0;
vec3 b = vec3(gas3(g), gas3(g + 19.0), gas3(g + 41.0)) * 0.62 + vec3(gas3(g * 3.1), gas3(g * 3.1 + 7.0), gas3(g * 3.1 + 29.0)) * 0.38 - 0.5;
float crack = (1.0 - smoothstep(0.0, 0.10, abs(b.y))) * 0.45;
n = normalize(n + b * 2.6);
vec3 stone = mix(vec3(0.20, 0.17, 0.23), vec3(0.62, 0.58, 0.46), h.z * h.z) * (0.62 + 1.1 * (b.x + 0.5)) * (1.0 - crack);
col = stone * (vec3(1.0, 0.68, 0.37) * (max(dot(n, HOLE_DIR), 0.0) * 1.9) + amb * (0.45 + 0.22 * n.y));
col += vec3(1.0, 0.80, 0.55) * pow(max(dot(reflect(rd, n), HOLE_DIR), 0.0), 26.0) * 0.30;
far_ = t;
return true;
}
}
}
float m = min(side.x, side.y);
if (m > t1) break;
if (side.x <= m) { side.x += inv.x * CELL; cell.x += stp.x; } else { side.y += inv.y * CELL; cell.y += stp.y; }
}
return false;
}
vec3 endSky(vec3 rd, float dither, bool fine) {
vec3 light; float through; vec3 bent = rd;
bool out_ = throughHole(bent, dither, light, through);
vec3 sky = light;
if (out_ && through > 0.0) sky += endDeep(bent, fine) * through;
giant(sky, rd, fine);
brokenWorld(sky, rd, fine);
if (fine) {
vec3 rock; float tr;
if (boulders(rd, vec3(0.085, 0.060, 0.150), rock, tr)) {
float fade = 1.0 - smoothstep(380.0, 860.0, tr);
sky = mix(sky, mix(rock, sky, 0.50 * smoothstep(80.0, 700.0, tr)), fade);
}
}
return sky;
}
vec3 dimSky(vec3 rd) { return endSky(normalize(rd), 0.5, false); }
#endif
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
const float sunPathRotation = -66.0;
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
#ifndef VOXY_PATCH
uniform float nearSea;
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
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
bool insideVoxels(vec3 c) { return all(greaterThanEqual(c, vec3(1.0))) && all(lessThan(c, vec3(VOX_SIZE - 1))); }
float voxelFade(vec3 c) {
vec3 d = min(c, vec3(VOX_SIZE) - c);
return saturate((minOf(d) - 2.0) / 10.0);
}
const uint VOX_STANDS = 1u;
const uint VOX_TINT = 2u;
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
float voxelLevel(uint v) { return float((v >> 24) & 15u) / 15.0; }
vec3 voxelColor(uint v) { return vec3(float((v >> 12) & 63u), float((v >> 6) & 63u), float(v & 63u)) / 63.0; }
float voxelBright(uint v) { return float((v >> 18) & 63u) / 63.0; }
bool voxelIsLeaf(uint v) { return (v >> 24) == ((VOX_TINT << 4) | 15u); }
vec3 voxelLeafColor(uint v) { return sqr(voxelColor(v)) * sqr(voxelBright(v)); }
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
return 1.0;
return exp2((skyLight - 1.0) * 15.0 * COVER_FALL) * smoothstep(0.0, 0.25, skyLight);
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
uniform float fireflyLand;
#ifdef VOXEL_LIGHT
uniform usampler3D voxelTex;
#endif
vec3 renderFireflies(vec3 rd, float dist, float pixelAngle) {
#if defined FIREFLIES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
float hour = float(worldTime), night = (1.0 - smoothstep(-0.16, -0.06, gSunDir.y)) * fireflyLand * (1.0 - smoothstep(0.0, 0.2, rainStrength)) * (1.0 - eyeIndoors())
* (hour < 12000.0 ? 0.0 : 1.0 - 0.75 * smoothstep(16500.0, 18500.0, hour));
if (night < 0.01 || isEyeInWater != 0) return vec3(0.0);
const float CELL = 4.0;
const int STEPS = 18;
vec3 sum = vec3(0.0);
vec3 base = eyePlace();
vec3 pos = base / CELL;
vec3 cell = floor(pos);
vec3 inv = 1.0 / (abs(rd) + 1e-5);
vec3 stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
float far2 = min(dist, 46.0);
for (int i = 0; i < STEPS; i++) {
vec3 h = hash33(cell + 17.0);
if (h.x < 0.34 * smoothstep(0.60, 0.78, noise2(cell.xz * 0.125 + 53.0))) {
vec3 h2 = hash33(cell + 91.0);
float t = gTime * (0.35 + 0.35 * h.y) + h.z * 80.0;
vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 2.2
+ vec3(sin(t) + 0.5 * sin(t * 2.3 + 1.0), 0.45 * sin(t * 1.7 + 2.0), cos(t * 0.9) + 0.5 * sin(t * 1.9 + 4.0)) * 0.75;
vec3 rel = c - base;
float along = dot(rel, rd);
if (along > 0.6 && along < far2) {
float d = length(rel - rd * along);
float size = 0.026 + along * pixelAngle * 0.60;
if (d < size * 14.0) {
float beat = fract(gTime * (0.16 + 0.14 * h2.x) + h2.y);
float on = smoothstep(0.0, 0.12, beat) * (1.0 - smoothstep(0.30, 0.55, beat));
if (on > 0.0) {
ivec3 v = ivec3(voxelCoord(rel));
bool air = insideVoxels(vec3(v)) && voxelKind(texelFetch(voxelTex, v, 0).r) != VOX_SOLID;
bool ground = false, done = !air;
for (int k = 0; k <= 4 && !done; k++) {
uint b = texelFetch(voxelTex, v - ivec3(0, k, 0), 0).r, kind = voxelKind(b);
if (kind == VOX_STANDS && voxelLevel(b) < 0.5) { ground = true; done = true; }
else if (kind == VOX_SOLID) { vec3 c0 = sqr(voxelColor(b)); ground = c0.g > c0.r * 1.12 && c0.g > c0.b * 1.45; done = true; }
else if (kind != 0u) done = true;
}
for (int k = 1; k <= 14 && ground; k++) if (voxelKind(texelFetch(voxelTex, v + ivec3(0, k, 0), 0).r) == VOX_SOLID) ground = false;
float shy = 1.0 - smoothstep(0.0004, 0.0030, luminance(textureLod(floodTexA, (vec3(v) + 0.5) / vec3(VOX_SIZE), 0.0).rgb));
if (air && ground && shy > 0.0) {
float core = exp(-sqr(d / size) * 1.6);
float halo = 0.060 / (1.0 + sqr(d / size) * 0.55);
float e = min(0.026 / max(size, 0.026), 1.0);
sum += vec3(0.80, 1.0, 0.24) * (core + halo) * (on * shy) * (0.35 + 0.65 * e) * (1.0 - smoothstep(30.0, 46.0, along))
* smoothstep(1.5, 3.4, length(rel));
}
}
}
}
}
float m = minOf(side);
if (m * CELL > far2) break;
vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
side += mask * inv;
cell += mask * stepDir;
}
return sum * night;
#elif defined WORLD_END && defined FIREFLIES
const float CELL = 3.1;
vec3 sum = vec3(0.0);
vec3 rise = vec3(0.10, 0.23, -0.07);
vec3 hour = hourly(rise, CELL);
vec3 base = eyePlace() - rise * mod(gTime, 3600.0);
vec3 pos = base / CELL, cell = floor(pos);
vec3 inv = 1.0 / (abs(rd) + 1e-5);
vec3 stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
float far2 = min(dist, 44.0);
for (int i = 0; i < 24; i++) {
vec3 own = mod(cell, hour), h = hash33(own + 29.0);
if (h.x < 0.075) {
vec3 h2 = hash33(own + 83.0);
float t = gTime * (0.22 + 0.25 * h.y) + h.z * 90.0;
vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 1.9 + vec3(sin(t), 0.6 * sin(t * 1.3 + 2.0), cos(t * 0.8)) * 0.45;
vec3 rel = c - base;
float along = dot(rel, rd);
if (along > 0.5 && along < far2) {
float d = length(rel - rd * along);
float size = 0.008 + 0.009 * h2.z + along * pixelAngle * 0.50;
if (d < size * 12.0) {
float e = min(0.014 / size, 1.0);
float glow = exp(-sqr(d / size) * 1.6) + 0.050 / (1.0 + sqr(d / size) * 0.6);
vec3 hue = h2.y < 0.78 ? vec3(1.0, 0.70, 0.40) : vec3(0.66, 0.46, 1.0);
sum += hue * glow * (0.35 + 0.65 * e) * (0.55 + 0.45 * sin(gTime * (0.7 + h.y) + h.x * 70.0)) * (1.0 - smoothstep(28.0, 44.0, along));
}
}
}
float m = minOf(side);
if (m * CELL > far2) break;
vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
side += mask * inv;
cell += mask * stepDir;
}
return sum * 0.34;
#else
return vec3(0.0);
#endif
}
vec2 leafBlade(float x, float y, float px) {
float ax = abs(x), t = saturate(y * 0.5 + 0.5);
float w = 0.79 * sqrt(min(t * 1.9, 1.0)) * pow(1.0 - t, 0.72);
w *= 0.88 + 0.22 * cos((t + 0.30 * ax) * 19.0 - 2.1);
float s = px * 0.8 + 0.01;
float blade = smoothstep(-s, s, w - ax) * smoothstep(-s, s, 1.0 - abs(y));
float stalk = y < -0.8 ? smoothstep(-s, s, 0.045 + px * 0.25 - abs(x + 0.10 * sqr(y + 0.9))) * smoothstep(-1.36 - s, -1.36 + s, y) : 0.0;
float rib = 1.0 - smoothstep(0.02, 0.075 + px, ax);
float vein = smoothstep(0.80, 0.98, abs(fract((t - 0.55 * ax) * 6.0) - 0.5) * 2.0) * (1.0 - smoothstep(0.04, 0.14, px));
float shade = (0.84 + 0.24 * smoothstep(-0.04 - px, 0.04 + px, x)) * (1.0 + 0.28 * rib) * (1.0 + 0.13 * vein);
return vec2(max(blade, stalk), stalk > blade ? 0.70 : shade);
}
vec2 leafPetal(float x, float y, float px) {
float e = 1.0 - length(vec2(x / 0.46, (y + 0.42 * max(y, 0.0) * exp(-sqr(x / 0.12))) / 0.60));
float s = px * 1.6 + 0.02;
return vec2(smoothstep(-s, s, e), 0.90 + 0.16 * saturate(0.5 - y));
}
vec4 renderFallingLeaves(vec3 rd, float dist, float pixelAngle, vec3 sunC, vec3 amb) {
#if defined FALLING_LEAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
if (isEyeInWater != 0 || dist < 0.5) return vec4(0.0);
const float CELL = 1.8;
const int STEPS = 28;
const float LEN = 0.115;
const vec3 DRIFT = vec3(0.50, -0.78, 0.26);
float many = 0.17;
float autumn = 0.0;
#if SEASONS > 0
autumn = smoothstep(2.0, 2.45, yearNow) * (1.0 - smoothstep(3.0, 3.4, yearNow));
many = mix(many, 0.62, autumn) * (1.0 - 0.87 * smoothstep(3.1, 3.5, yearNow) * (1.0 - smoothstep(3.7, 4.0, yearNow)));
#endif
many = min(many * (1.0 + 1.6 * thunderStrength * rainStrength), 0.8);
vec3 base = eyePlace();
vec3 origin = base - DRIFT * mod(gTime, 3600.0);
vec3 pos = origin / CELL;
vec3 cell = floor(pos);
vec3 inv = 1.0 / (abs(rd) + 1e-5);
vec3 stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
float far2 = min(dist, 30.0);
for (int i = 0; i < STEPS; i++) {
vec3 own = mod(cell, vec3(1000.0, 1560.0, 520.0));
vec3 h = hash33(own + 5.0);
if (h.x < many) {
vec3 h2 = hash33(own + 63.0);
float t = gTime * (0.8 + 0.5 * h.y) + h.z * 60.0;
vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 0.7 + vec3(sin(t) * 0.34, 0.10 * cos(2.0 * t), sin(t * 0.83 + 1.0) * 0.28);
vec3 rel = c - origin;
float along = dot(rel, rd);
float px = along * pixelAngle;
if (along > 0.7 && along < far2 + 0.2 && dot(rel, rel) - along * along < sqr(LEN * 1.4 + px)) {
float a = t * (1.1 + 1.2 * h2.x);
vec3 n = normalize(vec3(sin(a) * 0.9, cos(a * 0.8 + h2.y * 9.0) + 0.35, cos(a * 1.1) * 0.8));
vec3 U = normalize(cross(n, vec3(h2.z - 0.5, 0.31, h2.x - 0.5)));
vec3 W = cross(n, U);
float dn = dot(rd, n);
dn = abs(dn) < 0.12 ? (dn < 0.0 ? -0.12 : 0.12) : dn;
vec3 q = rd * (dot(rel, n) / dn) - rel;
vec2 uv = vec2(dot(q, U), dot(q, W)) / LEN;
vec2 blade = leafBlade(uv.x, uv.y, px / LEN);
vec2 bloom = leafPetal(uv.x * 1.9, uv.y * 1.9, 1.9 * px / LEN);
if (max(blade.x, bloom.x) > 0.01) {
ivec3 v = ivec3(voxelCoord(rel));
uint tree = 0u;
if (insideVoxels(vec3(v)) && voxelKind(texelFetch(voxelTex, v, 0).r) == 0u) {
vec3 from = voxelCoord(rel);
vec3 back = vec3(-DRIFT.x, 0.0, -DRIFT.z) / -DRIFT.y;
bool open0 = true, open1 = true;
for (int k = 1; k <= 17 && (open0 || open1); k++) {
vec3 q0 = from + vec3(0.0, float(k), 0.0);
vec3 q1 = q0 + back * float(k);
if (open0 && insideVoxels(q0)) {
uint up = texelFetch(voxelTex, ivec3(q0), 0).r;
if (voxelIsLeaf(up)) { tree = up; break; }
if (voxelKind(up) == VOX_SOLID) open0 = false;
}
if (open1 && insideVoxels(q1)) {
uint up = texelFetch(voxelTex, ivec3(q1), 0).r;
if (voxelIsLeaf(up)) { tree = up; break; }
if (voxelKind(up) == VOX_SOLID) open1 = false;
}
}
}
if (tree != 0u) {
vec3 pig = voxelLeafColor(tree) * 1.35;
float l = luminance(pig);
bool petal = pig.r > pig.g * 1.1;
vec3 dry = mix(mix(vec3(1.45, 1.05, 0.22), vec3(1.55, 0.86, 0.40), h2.y),
mix(vec3(1.75, 0.92, 0.12), vec3(2.60, 0.52, 0.14), h2.y), autumn);
float dried = mix(h.y < 0.35 ? 0.15 : 0.75, 0.95, autumn);
if (!petal && autumn < 0.5 && h2.z > 0.55) return vec4(0.0);
if (!petal) pig = mix(pig, dry * l * 1.25, dried);
vec2 shape = petal ? bloom : blade;
float cover = shape.x * smoothstep(1.3, 3.2, along);
pig *= shape.y;
vec3 L = gLightDir;
float facing = abs(dot(normalize(n + W * uv.y * 0.45 + U * uv.x * 0.7), L));
float through = pow4(saturate(dot(rd, L) * 0.5 + 0.5));
vec3 sun = sunC * sampleShadowSimple(rel).rgb * cloudShadow(rel, L);
vec3 col = pig * (sun * (0.30 + 0.55 * facing + 1.1 * through) + amb);
cover *= 1.0 - smoothstep(22.0, 30.0, along);
return vec4(col * cover, cover);
}
}
}
}
float m = minOf(side);
if (m * CELL > far2) break;
vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
side += mask * inv;
cell += mask * stepDir;
}
#endif
return vec4(0.0);
}
vec3 renderMotes(vec3 rd, float dist, float pixelAngle, vec3 sunC, float indoors) {
#if defined MOTES && !defined NO_SKY_WORLD
if (isEyeInWater != 0 || dist < 0.6) return vec3(0.0);
float cosT = dot(rd, gLightDir), low = 1.0 - smoothstep(0.22, 0.80, gLightDir.y);
float many = mix(mix(0.03, 0.15, low) * smoothstep(0.02, 0.10, gSunDir.y), 0.30, indoors) * (1.0 - smoothstep(0.0, 0.25, rainStrength)) * (1.0 - coldSky);
float ph = 0.16 + 0.30 * phaseHG(cosT, 0.55) * 4.0 * PI * 0.25 + 1.15 * pow(saturate(cosT * 0.5 + 0.5), 26.0);
float seen = max(smoothstep(-0.35, -0.05, cosT), saturate(indoors * 20.0));
ph *= seen;
if (many < 0.01 || seen <= 0.0) return vec3(0.0);
float shone = cloudShadow(vec3(0.0), gLightDir);
if (shone * luminance(sunC) < 1e-4) return vec3(0.0);
const float CELL = 1.15;
vec3 wind = vec3(0.16, 0.03, 0.06);
vec3 hour = hourly(wind, CELL);
vec3 origin = eyePlace() - wind * mod(gTime, 3600.0), pos = origin / CELL, cell = floor(pos), sum = vec3(0.0);
vec3 inv = 1.0 / (abs(rd) + 1e-5), stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
float far2 = min(dist, 17.0);
for (int i = 0; i < 30; i++) {
vec3 own = mod(cell, hour), h = hash33(own + 41.0);
if (h.x < many) {
vec3 h2 = hash33(own + 137.0);
float t = gTime * (0.30 + 0.45 * h.y) + h.z * 70.0, lively = mix(1.0 + 1.6 * step(0.86, h2.z), 0.5, indoors);
vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 0.66 + vec3(sin(t * lively) + 0.4 * sin(t * 2.7), 0.7 * sin(t * 0.8 * lively + 2.0), cos(t * 0.9) + 0.4 * sin(t * 2.1 * lively + 4.0)) * 0.13;
vec3 rel = c - origin;
float along = dot(rel, rd);
if (along > 0.7 && along < far2) {
float d = length(rel - rd * along), grain = mix(0.0032, 0.0085, h2.y * h2.y), size = max(grain, along * pixelAngle * 0.62);
size += 0.010 * (1.0 - smoothstep(0.7, 2.2, along));
if (d < size * 3.0) {
float lit = luminance(sampleShadowSimple(rel).rgb);
if (lit > 0.01) sum += sunC * (lit * exp(-sqr(d / size) * 1.4) * min(sqr(grain * 1.5 / size), 1.0) * (0.45 + 0.55 * sin(t * 3.1)) * (1.0 - smoothstep(9.0, 17.0, along)));
}
}
}
float m = minOf(side);
if (m * CELL > far2) break;
vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
side += mask * inv;
cell += mask * stepDir;
}
return max(sum, vec3(0.0)) * ph * shone;
#else
return vec3(0.0);
#endif
}
vec4 flameLight(float heat, bool blue) {
vec3 c = blue ? mix(mix(vec3(0.010, 0.11, 0.42), vec3(0.045, 0.50, 0.85), smoothstep(0.0, 0.45, heat)), vec3(0.50, 0.95, 1.00), smoothstep(0.45, 1.0, heat))
: mix(mix(vec3(0.72, 0.050, 0.004), vec3(1.00, 0.215, 0.014), smoothstep(0.0, 0.42, heat)), vec3(1.00, 0.50, 0.085), smoothstep(0.42, 1.0, heat));
return vec4(c, mix(0.05, 0.24, heat * heat * (1.6 - 0.6 * heat)));
}
#define SMOKE_READER
const int SMOKE_ROW = 1025, SMOKE_LIST = 1029, SMOKE_MAX = 10;
const float SMOKE_REACH = 260.0;
#if defined SMOKE_ON && defined SMOKE_WRITER
layout(r32ui) uniform uimage2D carveDirImg;
#endif
#ifdef SMOKE_ON
struct Fire { vec3 at; float top, wide, sky, many, roof, seed; bool open; vec4 low, high; };
vec2 smokeWind() {
float gust = 0.55 + 0.45 * sin(gTime * 0.23 + 1.7 * sin(gTime * 0.091));
return vec2(0.88, 0.47) * mix(0.10, 0.34, gust) * (1.0 + 1.3 * rainStrength + 1.6 * thunderStrength);
}
float smokeOpen(Fire s) { return (1.0 - s.roof) * smoothstep(0.30, 0.80, s.sky); }
float smokeRise(Fire s) { return 1.45 * (1.0 + 0.55 * log2(1.0 + s.wide)); }
float smokeWide(Fire s, float h) {
float r = s.wide * mix(1.0, 0.74, smoothstep(0.0, 2.2 * s.wide, h)) + 0.082 * h + 0.12 * (1.0 - exp(-h * 1.1));
return r * (1.0 + 2.6 * s.roof * smoothstep(0.66, 1.0, h / s.top));
}
vec3 smokeDrum(Fire s, vec2 wind) {
vec2 lean = wind * (0.30 * s.top * sqrt(s.top) / (1.0 + 0.35 * s.wide) * smokeOpen(s));
return vec3(s.at.xz + lean * 0.5, 0.5 * length(lean) + 0.18 * s.top + smokeWide(s, s.top) * 1.5 + 0.25);
}
const int SMOKE_DRUM = 512, SMOKE_WALLS = 80;
#endif
#if defined SMOKE_ON && defined SMOKE_READER
uniform usampler2D carveDirTex;
#ifdef VOXEL_LIGHT
bool smokeStopped(uint v) { return voxelKind(v) == VOX_SOLID || (voxelKind(v) == VOX_TINT && !voxelIsLeaf(v)); }
#endif
Fire smokeFire(int i) {
float v[8];
for (int k = 0; k < 8; k++) v[k] = uintBitsToFloat(texelFetch(carveDirTex, ivec2(i * 8 + k, SMOKE_LIST), 0).r);
Fire f;
f.at = vec3(v[0], v[1], v[2]);
f.top = v[3];
f.wide = v[4];
f.sky = v[5];
f.many = max(v[6], 1.0);
f.open = v[7] > 1.5;
f.roof = fract(v[7]) > 0.25 ? 1.0 : 0.0;
f.low = unpackUnorm4x8(texelFetch(carveDirTex, ivec2(SMOKE_WALLS + i * 2, SMOKE_LIST), 0).r) * 25.5;
f.high = unpackUnorm4x8(texelFetch(carveDirTex, ivec2(SMOKE_WALLS + i * 2 + 1, SMOKE_LIST), 0).r) * 25.5;
f.seed = f.open ? fract(dot(vec3(ivec3(floor((f.at + cameraPositionFract + vec3(cameraPositionInt & 2047)) / 16.0)) & 127), vec3(0.137, 0.071, 0.293))) * 17.0 : fract(dot(vec3((ivec3(floor(f.at + cameraPositionFract + 0.01)) + cameraPositionInt) & 1023), vec3(0.137, 0.071, 0.293))) * 17.0;
return f;
}
vec2 smokeMiddle(Fire s, float h, vec2 wind) {
float born = gTime - h / smokeRise(s), calm = 1.0 / (1.0 + 0.35 * s.wide);
return wind * (0.30 * h * sqrt(h) * calm * smokeOpen(s)) + (noise2v(vec2(born * 0.37 * calm + s.seed, s.seed * 3.7)) - 0.5) * (0.10 + 0.21 * h) + (noise2v(vec2(born * 1.15 * calm + s.seed * 5.0, 9.0)) - 0.5) * (0.06 + 0.075 * h);
}
float smokeAt(Fire s, vec3 p, vec2 wind, bool fine) {
float h = p.y;
if (h <= 0.0 || h >= s.top) return 0.0;
vec4 wall = h < 0.5 * s.top ? s.low : s.high;
float inside = saturate((min(min(wall.x - p.x, wall.y + p.x), min(wall.z - p.z, wall.w + p.z)) + 0.05) * 2.6);
if (inside <= 0.0) return 0.0;
float r = smokeWide(s, h);
vec2 q = p.xz - smokeMiddle(s, h, wind);
float e = length(q) / r;
if (e > 1.55) return 0.0;
float lev = log2(r / 0.13), k = floor(lev), f = smoothstep(0.15, 0.85, lev - k), size = 1.0 / (0.13 * exp2(k));
vec3 u = vec3(q.x, h - gTime * smokeRise(s), q.y);
u.xz += (noise2v(vec2(u.y * 0.9 / (1.0 + s.wide) + s.seed, 3.0)) - 0.5) * r * 0.5;
vec3 a = textureLod(cloudBillowTex, u * (size * 0.205) + s.seed, 0.0).rgb, b = textureLod(cloudBillowTex, u * (size * 0.1025) + s.seed + 0.37, 0.0).rgb, n = mix(a, b, f) - 0.54;
float body = (s.open ? 1.32 - 0.92 * e : 1.0 - e) + n.r * 1.25 + n.g * 0.75;
if (fine) {
body += n.b * 0.42;
if (r > 0.8 && body > -0.1) body += (textureLod(cloudBillowTex, u.zyx * (size * 0.71) + 0.13, 0.0).g - 0.54) * 0.30;
}
float d = smoothstep(0.05, 0.75, body) * (0.75 + 0.9 * n.g + 0.5 * n.r);
float thin = 6.2 * pow(0.13 / r, 1.12) * pow(1.0 + s.wide / 0.13, 0.55) * (s.open ? 1.0 / (1.0 + 0.12 * s.wide) : 1.0);
thin *= mix(1.0, 0.42, s.roof);
thin *= 1.0 + 0.9 * s.roof * smoothstep(0.66, 0.90, h / s.top) * inside;
return max(d, 0.0) * thin * inside * smoothstep(0.0, 0.85 + 0.5 * s.wide, h) * (1.0 - smoothstep(mix(0.42, 0.94, s.roof), 1.0, h / s.top));
}
float smokeFlames(Fire s) { return 0.55 + 1.15 * pow(s.many, 0.36); }
vec2 blazeAt(Fire s, vec3 p) {
float high = smokeFlames(s), h = p.y / high, e = length(p.xz) / (s.wide * mix(1.12, 0.62, saturate(h)) + 0.1);
if (h > 1.6 || e > 1.35) return vec2(0.0);
float cell = 0.55 + 0.16 * s.wide, rush = gTime * (2.6 + 0.7 * s.wide);
vec3 u = vec3(p.x, (p.y - rush) * 0.42, p.z) / cell;
u.xz += (noise2v(vec2(p.y * 0.7 / cell - rush * 0.45, s.seed)) - 0.5) * 0.9 * saturate(h * 1.5);
float n = textureLod(cloudBillowTex, u * 0.145, 0.0).r * 0.55 + textureLod(cloudBillowTex, u.zyx * 0.17 + 0.21, 0.0).g * 0.30 + textureLod(cloudBillowTex, u * 0.21 + 0.43, 0.0).b * 0.15 - 0.54;
float body = 0.66 - 0.92 * h - 0.55 * smoothstep(0.40, 1.3, e) + n * mix(1.4, 2.5, saturate(h));
return vec2(saturate(body * 1.25), smoothstep(0.02, 0.42, body) * mix(1.0, 0.45, saturate(h)) * 3.0 / (0.6 + 0.5 * s.wide));
}
vec4 renderSmoke(vec3 rd, float dist, float dither, float pixelAngle) {
vec4 sum = vec4(0.0, 0.0, 0.0, 1.0);
int count = min(int(texelFetch(carveDirTex, ivec2(1023, SMOKE_LIST), 0).r), SMOKE_MAX);
uint near_ = 0u;
float across = dot(rd.xz, rd.xz);
for (int i = 0; i < count; i++) {
vec2 m = unpackUnorm2x16(texelFetch(carveDirTex, ivec2(SMOKE_DRUM + i * 2, SMOKE_LIST), 0).r) * 800.0 - 400.0;
float side = m.x * rd.z - m.y * rd.x, on = dot(m, rd.xz), R = float(texelFetch(carveDirTex, ivec2(SMOKE_DRUM + i * 2 + 1, SMOKE_LIST), 0).r) * 0.01;
if (dot(m, m) < R * R || (on > 0.0 && side * side < R * R * across && on - R * sqrt(across) < dist * across)) near_ |= 1u << uint(i);
}
if (near_ == 0u) return sum;
LightEnv env = getLightEnv();
vec2 wind = smokeWind();
float flat_ = max(length(rd.xz), 0.12), c = dot(rd, env.lightDir);
float phase = 0.36 + 0.10 * c * c + 1.25 * pow(saturate(c * 0.5 + 0.5), 9.0);
vec3 skyUp = shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)), skySide = shIrradiance(env.ambient, normalize(vec3(-rd.x, 0.15, -rd.z)));
float eye = max(stateFetch(STATE_EXPOSURE).r, 0.25);
for (int i = 0; i < count && sum.a > 0.02; i++) {
if ((near_ >> uint(i) & 1u) == 0u) continue;
Fire s = smokeFire(i);
if (s.top < 0.5) continue;
vec3 drum = smokeDrum(s, wind);
vec2 m = drum.xy;
float R = drum.z, b = dot(m, rd.xz), a = dot(rd.xz, rd.xz), q = b * b - a * (dot(m, m) - R * R);
if (q <= 0.0) continue;
q = sqrt(q);
float t0 = max((b - q) / max(a, 1e-6), 0.0), t1 = min((b + q) / max(a, 1e-6), dist);
if (abs(rd.y) > 1e-4) { float y0 = s.at.y / rd.y, y1 = (s.at.y + s.top) / rd.y; t0 = max(t0, min(y0, y1)); t1 = min(t1, max(y0, y1)); }
else if (s.at.y > 0.0 || s.at.y + s.top < 0.0) continue;
if (t1 <= t0) continue;
float fade = 1.0 - smoothstep(0.75, 0.97, length(s.at) / min(SMOKE_REACH, shadowDistance)), sky = skyVisibility(s.sky), blaze = s.open && s.many > 2.5 ? smokeFlames(s) * 1.6 : 0.0;
vec3 grain = s.open ? vec3(0.250, 0.235, 0.225) : vec3(0.80, 0.835, 0.88);
#ifdef NO_SKY_WORLD
float cs = 0.0;
#else
float cs = cloudShadow(s.at, env.lightDir);
#endif
float flick = 0.72 + 0.56 * noise2(vec2(gTime * 3.7 + s.seed, s.seed));
vec3 sunE = env.lightColor * SUN_STRENGTH * (cs * phase * smoothstep(0.02, 0.4, sky));
vec3 shade = vec3(1.0);
float t = t0;
bool first = true;
for (int n = 0; n < 60 && t < t1 && sum.a > 0.02; n++) {
vec3 p = rd * t - s.at;
float h = clamp(p.y, 0.0, s.top), r = smokeWide(s, h), away = length(p.xz - smokeMiddle(s, h, wind)) - 1.45 * r;
if (h < blaze) away = min(away, length(p.xz) - 1.4 * s.wide);
if (away > 0.0) { t += max(away * 0.8 / flat_, 0.03); first = true; continue; }
float ds = max(min(r * 0.21, 0.55 + 0.04 * r), t * pixelAngle * 1.5);
if (h < blaze) ds = min(ds, 0.10 + 0.12 * s.wide);
if (first) { t += ds * dither; first = false; p = rd * t - s.at; if (t >= t1) break; }
float d = smokeAt(s, p, wind, true) * fade;
#ifdef VOXEL_LIGHT
if (d > 0.0) { vec3 vc = voxelCoord(p + s.at); if (insideVoxels(vc) && smokeStopped(texelFetch(voxelTex, ivec3(vc), 0).r)) d = 0.0; }
#endif
vec3 glow = vec3(0.0);
float burn = 0.0;
if (p.y < blaze) {
vec2 f = blazeAt(s, p);
vec4 g = flameLight(f.x, false);
burn = f.y;
glow = g.rgb * (g.a * min(6.5, 5.5 / eye) * EMISSIVE_STRENGTH * 0.95);
d *= smoothstep(0.25, 0.95, p.y / blaze) * (1.0 - saturate(f.y));
}
if (d + burn > 0.002) {
if ((n & 3) == 0 || n < 4) shade = sampleShadowSimple(p + s.at).rgb;
float w = smokeWide(s, p.y), thick = 0.0;
for (int k = 0; k < ROUNDS(2); k++) thick += smokeAt(s, p + env.lightDir * (w * (k == 0 ? 0.38 : 1.05)), wind, false) * (w * (k == 0 ? 0.55 : 0.80));
vec3 L = sunE * shade * (0.78 * exp(-thick) + 0.34 * exp(-thick * 0.28));
L += mix(skySide, skyUp, 0.55) * (AMBIENT_STRENGTH * 0.62 * sky * mix(0.55, 1.0, exp(-thick * 0.7)));
float over = max(p.y - 0.6 * s.wide, 0.0) / (1.0 + 0.7 * s.wide);
vec3 lamp = blockLightAt(saturate(1.0 - over * 0.085), p + s.at, vec3(0.0));
vec3 below = lamp / (1.0 + maxOf(lamp) * eye * 0.125) * (flick * (s.open ? 0.55 : 0.34) * exp(-over * 0.42)) * (lamp.b > lamp.r ? vec3(1.0) : vec3(1.10, 0.92, 0.74));
#ifdef VOXEL_LIGHT
vec3 room = voxelLight(p + s.at) * 0.9;
below = max(below, room / (1.0 + maxOf(room) * eye * 0.125));
#endif
L += below + vec3(0.004) * MIN_LIGHT;
float pass = exp(-(d + burn) * ds);
sum.rgb += sum.a * (1.0 - pass) * (grain * L * d + glow * burn) / (d + burn);
sum.a *= pass;
}
t += ds;
}
}
return sum;
}
#endif
in vec2 vUv;
uniform sampler2D colortex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex6;
uniform sampler2D colortex7;
uniform sampler2D colortex11;
uniform sampler2D depthtex0;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 sceneOut;
const float FOG_SCALE = 0.5;
vec4 sampleCloudsFull(vec2 uv) {
#ifdef CLOUDS
vec4 c = texelFetch(colortex6, ivec2(uv * viewSize()), 0);
return c.a < 0.0 ? vec4(0.0, 0.0, 0.0, 1.0) : c;
#else
return vec4(0.0, 0.0, 0.0, 1.0);
#endif
}
void main() {
initGlobals();
ivec2 px = ivec2(gl_FragCoord.xy);
vec4 scene = texelFetch(colortex0, px, 0);
vec3 color = scene.rgb;
float unlit = scene.a;
float depth = sceneDepth0(px);
bool sky = depth >= SKY_DEPTH;
vec3 viewPos = screenToView(vUv, depth);
float dist = sky ? 60000.0 : (depth < 0.56 ? 0.0 : length(viewPos));
vec3 rd = viewDirToWorld(normalize(viewPos));
if (!sky && depth >= 0.56 && isEyeInWater == 0) {
vec3 p = viewToPlayer(viewPos);
float fade = worldEdgeFade(p, depth < sceneDepth1(px) - 1e-7);
if (fade > 0.0) {
#ifdef NO_SKY_WORLD
vec3 skyCol = dimSky(rd);
#else
vec3 skyCol = rd.y >= 0.0 ? atmSky(rd, gSunDir) + nightAir(rd) : farWorld(rd);
vec4 c = sampleCloudsFull(vUv);
skyCol = skyCol * c.a + c.rgb;
skyCol = withHills(skyCol, rd, skyFilter(rd)) * skyFilter(rd);
#endif
color = mix(color, skyCol, fade);
unlit = mix(unlit, 1.0, fade);
}
}
#ifndef NO_SKY_WORLD
if (sceneDepth1(px) >= SKY_DEPTH && isEyeInWater == 0) color *= skyFilter(rd);
#endif
float angle1 = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
#ifdef VOLUMETRIC_FOG
vec2 region = ceil(viewSize() * FOG_SCALE);
ivec2 pmax = ivec2(region) - 1;
vec2 hp = vUv * region - 0.5;
ivec2 ip = ivec2(floor(hp));
vec2 f = hp - vec2(ip);
vec3 S = vec3(0.0);
vec4 T = vec4(0.0);
float wsum = 0.0;
for (int i = 0; i < 4; i++) {
ivec2 o = ivec2(i & 1, i >> 1);
ivec2 q = clamp(ip + o, ivec2(0), pmax);
vec4 s = texelFetch(colortex7, q, 0);
vec4 t = texelFetch(colortex11, q, 0);
float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
float dd = abs(min(s.a, 4000.0) - min(dist, 4000.0));
w *= exp(-dd / (0.06 * min(dist, 4000.0) + 0.4)) + 1e-4;
S += s.rgb * w;
T += t * w;
wsum += w;
}
S /= wsum;
T /= wsum;
float lampHere = (1.0 - unlit) * luminance(color * T.rgb) + T.a;
#if DEBUG_VIEW == 4
color = T.rgb;
#elif DEBUG_VIEW == 5
color = S;
#elif DEBUG_VIEW > 0
if (sky) color = vec3(0.0);
#else
color = color * T.rgb + S;
#endif
unlit = 1.0 - saturate(lampHere / max(luminance(color), 1e-7));
#endif
#if defined CLOUDS && !defined NO_SKY_WORLD
if (!sky && depth >= 0.56 && isEyeInWater == 0 && cameraPosition.y > cloudShellBaseBlocks() - 4.0 && depth < sceneDepth1(px) - 1e-7) {
vec4 c = sampleCloudsFull(vUv);
color = color * c.a + c.rgb;
}
#endif
#ifndef NO_SKY_WORLD
if (isEyeInWater == 0 && depth >= 0.56 && rainbowAmount() > 0.003) {
float lit = cloudShadow(rd * BOW_FAR * 0.8, gSunDir);
color = throughRainbow(color, rd, sky ? 1e5 : dist, stateFetch(STATE_LIGHT) * mix(0.35, 1.0, smoothstep(0.1, 0.8, lit)));
}
#endif
float clear = 1.0;
#ifdef SMOKE_ON
if (isEyeInWater == 0 && depth >= 0.56) {
vec4 sm = renderSmoke(rd, sky ? 1e5 : dist, blueNoise(gl_FragCoord.xy).g, angle1);
float was = luminance(color) * sm.a, more = luminance(sm.rgb);
color = color * sm.a + sm.rgb;
clear = sm.a;
unlit = mix(unlit, 0.35, more / max(was + more, 1e-7) * (1.0 - gDayFactor));
}
#endif
{
float pixelAngle = angle1;
#if defined FALLING_LEAVES && !defined NO_SKY_WORLD
{
LightEnv env = getLightEnv();
vec4 fl = renderFallingLeaves(rd, dist, pixelAngle, env.lightColor * SUN_STRENGTH, shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)) * AMBIENT_STRENGTH * 0.7);
color = color * (1.0 - fl.a * clear) + fl.rgb * clear;
}
#endif
#if defined MOTES && !defined NO_SKY_WORLD
color += renderMotes(rd, dist, pixelAngle, getLightEnv().lightColor * SUN_STRENGTH, eyeIndoors()) * clear;
#endif
vec3 ff = renderFireflies(rd, dist, pixelAngle);
color += ff * (7.0 * clear / max(stateFetch(STATE_EXPOSURE).r, 0.25));
}
if (blindness > 0.0 || darknessFactor > 0.0) {
float back = sceneDepth1(px);
float far1 = back >= SKY_DEPTH ? 1e5 : (depth < 0.56 ? 0.0 : length(screenToView(vUv, back)));
float d = saturate(far1 / mix(48.0, 6.0, max(blindness, darknessFactor)));
color *= mix(1.0, (1.0 - d) * (1.0 - d), max(blindness, darknessFactor));
}
sceneOut = vec4(max(color, vec3(0.0)), unlit);
}

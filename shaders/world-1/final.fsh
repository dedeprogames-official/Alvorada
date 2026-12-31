#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#extension GL_ARB_shader_storage_buffer_object : enable
#extension GL_ARB_shading_language_420pack : enable
#define STAGE_FRAGMENT
#define PROGRAM_FINAL
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;
uniform float near;
uniform float far;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform float blindness;
uniform float darknessFactor;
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
uniform float inWarped;
uniform float inBasalt;
#ifdef NO_SKY_WORLD
const float inCave = 0.0;
#else
uniform float inCave;
#endif
#define rainSeen (rainStrength * (1.0 - inCave))
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }
float pow4(float x) { x *= x; return x * x; }
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 srgbToLinear(vec3 c) {
return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
vec3 linearToSrgb(vec3 c) {
c = max(c, 0.0);
return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
float hash11(float p) {
p = fract(p * 0.1031);
p *= p + 33.33;
p *= p + p;
return fract(p);
}
float hash12(vec2 p) {
vec3 p3 = fract(vec3(p.xyx) * 0.1031);
p3 += dot(p3, p3.yzx + 33.33);
return fract((p3.x + p3.y) * p3.z);
}
vec3 hash33(vec3 p3) {
p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
p3 += dot(p3, p3.yxz + 33.33);
return fract((p3.xxy + p3.yxx) * p3.zyx);
}
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
float decodeWaterDist(float c) { return 0.05 * exp2(c * 20.0); }
#define farWaterHidden(code, solid, uv) ((code) > 0.0 && (solid) < 1.0 && decodeWaterDist(code) > ((solid) < 0.56 ? 0.0 : length(screenToView(uv, solid)) * 1.01 + 0.5))
float airTropic() { return inJungle * AIR_BODY * M_AIR * (1.0 - rainStrength); }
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
vec3 viewToPlayer(vec3 viewPos) { return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz; }
vec3 viewDirToWorld(vec3 d) { return mat3(gbufferModelViewInverse) * d; }
vec3 worldDirToView(vec3 d) { return mat3(gbufferModelView) * d; }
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
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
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
const int STATE_LENS = 16;
const int STATE_GLARE = 10;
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
vec4 blueNoiseStatic(vec2 fragCoord) {
return texelFetch(bluenoisetex, ivec2(fragCoord) & 127, 0);
}
const float TM_MIN_EV = -9.0;
const float TM_MAX_EV = 4.8;
const float TM_PIVOT_X = 0.652174;
const float TM_PIVOT_Y = 0.4587;
const float TM_SLOPE = 2.2;
const float TM_TOE_POW = 1.5;
const float TM_TOE_SCL = 0.523910;
const float TM_SHO_POW = 2.40;
const float TM_SHO_SCL = 0.687020;
const float TM_INSET = 0.86;
const float TM_LOOK_SAT = 1.08;
vec3 alvSigmoid(vec3 t) {
vec3 d = TM_SLOPE * (t - TM_PIVOT_X);
vec3 up = d / pow(1.0 + pow(max(d, vec3(0.0)) / TM_SHO_SCL, vec3(TM_SHO_POW)), vec3(1.0 / TM_SHO_POW));
vec3 dn = d / pow(1.0 + pow(max(-d, vec3(0.0)) / TM_TOE_SCL, vec3(TM_TOE_POW)), vec3(1.0 / TM_TOE_POW));
return saturate(TM_PIVOT_Y + mix(dn, up, step(0.0, d)));
}
const float TM_KEEP_HUE = 0.55;
vec3 tonemapAlvorada(vec3 c, float low) {
c = max(c, vec3(0.0));
float l = luminance(c);
vec3 ci = mix(vec3(l), c, TM_INSET);
vec3 t = saturate((log2(max(ci, vec3(1e-8)) / 0.18) - TM_MIN_EV) / (TM_MAX_EV - TM_MIN_EV));
vec3 y = alvSigmoid(t);
y = max(mix(vec3(luminance(y)), y, TM_LOOK_SAT / TM_INSET), vec3(0.0));
vec3 film = pow(y, vec3(2.2));
float tl = saturate((log2(max(l, 1e-8) / 0.18) - TM_MIN_EV) / (TM_MAX_EV - TM_MIN_EV));
float Y = pow(alvSigmoid(vec3(tl)).x, 2.2);
vec3 keep = c * (Y / max(l, 1e-8));
float mx = max(keep.r, max(keep.g, keep.b));
const float KNEE = 0.62;
if (mx > KNEE) {
float to = max(KNEE + (1.0 - KNEE) * (1.0 - exp(-(mx - KNEE) / (1.0 - KNEE))), Y);
keep = mix(vec3(Y), keep, (to - Y) / max(mx - Y, 1e-5));
}
return mix(film, max(keep, vec3(0.0)), mix(TM_KEEP_HUE, 1.0, low) * smoothstep(0.04, 0.55, Y));
}
vec3 tmRange(vec3 c) { return c / (1.0 + luminance(c)); }
vec3 tmRangeInv(vec3 c) { return c / max(1.0 - luminance(c), 1e-4); }
vec3 applySaturation(vec3 c, float s) {
float l = luminance(c);
return max(mix(vec3(l), c, s), vec3(0.0));
}
vec3 applyVibrance(vec3 c, float v) {
float mx = max(c.r, max(c.g, c.b)), mn = min(c.r, min(c.g, c.b)), s = (mx - mn) / max(mx, 1e-5);
return applySaturation(c, 1.0 + v * (1.0 - s) * smoothstep(0.02, 0.16, s));
}
vec3 applyDaylightBlue(vec3 c, float amount) {
float mx = max(c.r, max(c.g, c.b));
float mn = min(c.r, min(c.g, c.b));
float ch = mx - mn;
if (amount <= 0.0 || ch < 1e-5 || c.b < mx) return c;
float toBlue = saturate((c.b - c.g) / ch);
float w = smoothstep(0.0, 0.25, toBlue) * (1.0 - smoothstep(0.0, 0.15, (c.r - c.g) / ch));
w *= smoothstep(0.04, 0.34, ch / max(mx, 1e-5));
float l = luminance(c);
vec3 s = max(mix(vec3(l), c, 1.0 + amount * w), vec3(0.0));
return s * (1.0 - 0.12 * amount * w);
}
vec3 applyShadeSense(vec3 c, float amount) {
float mx = max(c.r, max(c.g, c.b)), mn = min(c.r, min(c.g, c.b)), ch = mx - mn;
if (amount <= 0.0 || ch < 1e-5 || c.b < mx) return c;
float l = luminance(c), s = ch / max(mx, 1e-5);
float w = smoothstep(0.02, 0.22, s) * (1.0 - smoothstep(0.62, 0.90, s)) * (1.0 - smoothstep(0.22, 0.62, l)) * saturate((c.b - c.g) / ch * 3.0);
return mix(vec3(l), c, 1.0 - amount * w);
}
vec3 applyHeat(vec3 c, float amount) {
float r = max(c.r, 1e-6), g = c.g / r, l = luminance(c);
float w = amount * (1.0 - smoothstep(0.10, 0.42, c.b / r)) * smoothstep(0.02, 0.10, g) * (1.0 - smoothstep(0.55, 0.85, g));
if (w <= 0.0) return c;
float heat = smoothstep(-2.0, 3.4, log2(max(l, 1e-6) / 0.18));
vec3 hot = vec3(1.0, mix(g, 0.62, heat * heat), c.b / r * mix(1.0, 0.35, heat));
hot *= l / max(luminance(hot), 1e-6);
return mix(c, hot, w);
}
vec3 applyContrastLuma(vec3 c, float k) {
float l = max(luminance(c), 1e-7);
return max(c, vec3(0.0)) * pow(l / 0.18, k - 1.0);
}
vec3 applyWhiteBalance(vec3 c, float t) {
vec3 warm = vec3(1.08, 1.0, 0.90);
vec3 cool = vec3(0.92, 1.0, 1.10);
return c * mix(vec3(1.0), t > 0.0 ? warm : cool, abs(t));
}
#define BLOOM_TILES 7
vec4 bloomTileRect(float lod) {
float s = exp2(-lod);
if (lod < 1.5) return vec4(0.0, 0.0, s, s);
return vec4(0.51, 0.5 - exp2(1.0 - lod) + (lod - 2.0) * 0.012, s, s);
}
const vec4 ZONE_RECT = vec4(0.0, 0.60, 0.0625, 0.0625);
vec3 atlasTileSample(sampler2D tex, vec4 rect, vec2 uv, vec2 viewSz) {
vec2 t = rect.xy + uv * rect.zw;
vec2 size = viewSz;
vec2 pos = t * size - 0.5;
vec2 f = fract(pos);
vec2 ip = floor(pos);
vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
vec2 w2 = (1.0 + 3.0 * f + 3.0 * f * f - 3.0 * f * f * f) / 6.0;
vec2 w3 = f * f * f / 6.0;
vec2 g0 = w0 + w1;
vec2 g1 = w2 + w3;
vec2 h0 = (ip - 1.0 + w1 / g0 + 0.5) / size;
vec2 h1 = (ip + 1.0 + w3 / g1 + 0.5) / size;
vec2 lo = rect.xy + 0.5 / size;
vec2 hi = rect.xy + rect.zw - 0.5 / size;
h0 = clamp(h0, lo, hi);
h1 = clamp(h1, lo, hi);
return textureLod(tex, vec2(h0.x, h0.y), 0.0).rgb * g0.x * g0.y
+ textureLod(tex, vec2(h1.x, h0.y), 0.0).rgb * g1.x * g0.y
+ textureLod(tex, vec2(h0.x, h1.y), 0.0).rgb * g0.x * g1.y
+ textureLod(tex, vec2(h1.x, h1.y), 0.0).rgb * g1.x * g1.y;
}
vec3 bloomTileSample(sampler2D tex, vec2 uv, float lod, vec2 viewSz) { return atlasTileSample(tex, bloomTileRect(lod), uv, viewSz); }
float lensNoise3(vec2 x) { return 0.571 * noise2(x) + 0.286 * noise2(x * 2.03 + vec2(17.1, 41.7)) + 0.143 * noise2(x * 4.12 + vec2(5.3, 9.1)); }
float lensNoise2(vec2 x) { return 0.667 * noise2(x) + 0.333 * noise2(x * 2.03 + vec2(17.1, 41.7)); }
float lensWater(vec2 q, float t, float run, out float thick, out float wet) {
float s = 1.0 - q.y, since = t + 0.12, pace = s / since, p = min(pace, run);
float film = sqrt(saturate(pace / run));
float bend = lensNoise2(vec2(q.x * 2.2 + 11.0, p * 1.1 + 3.0)) - 0.5;
float lane = lensNoise3(vec2(q.x * 8.5 + 3.0 * bend + 5.0, p * 1.7 + 2.0 * bend + 2.0));
float bar = 0.64 - 0.80 * smoothstep(0.04 * run, 1.05 * run, pace) + 0.26 * smoothstep(0.5, 2.7, t);
float u = saturate((lane - bar) / 0.60), full = smoothstep(0.75 * run, 1.10 * run, pace);
thick = mix(sqrt(1.0 - sqr(1.0 - u)), 1.0, full) * (0.30 + 0.70 * film);
wet = smoothstep(0.02, 0.30, thick);
float wave = mix(lensNoise3(vec2(q.x * 7.0, p * 2.4 - 0.5 * t)), lensNoise3(vec2(q.x * 7.0 + 7.0, (s - 0.8 * run * since) * 4.8 / run)), smoothstep(0.7 * run, run, pace)) - 0.5;
float gone = 0.875 * (1.0 - exp(-t / 0.70));
float rush = (lensNoise3(vec2(q.x * 2.2 + 3.0, (s - gone) * 1.8)) - 0.5 + 0.5 * (lensNoise2(vec2(q.x * 6.0 + 9.0, (s - 1.1 * gone) * 4.5)) - 0.5)) * 0.150 * exp(-t / 0.70) * smoothstep(0.0, 0.3, film);
return 0.060 * thick + wet * 0.100 * (0.35 + 0.65 * film * film) * wave + rush;
}
vec4 lensBead(vec2 q, float t, float run, float amount, int layer, out float up) {
vec2 cell = layer == 0 ? vec2(0.21, 0.36) : vec2(0.085, 0.14), sizes = layer == 0 ? vec2(0.016, 0.034) : vec2(0.005, 0.013);
vec2 p = vec2(q.x, 1.0 - q.y), id = floor(p / cell);
vec3 a = hash33(vec3(id, 40.0 + 30.0 * float(layer))), b = hash33(vec3(id, 41.0 + 30.0 * float(layer))), c = hash33(vec3(id, 42.0 + 30.0 * float(layer)));
up = 0.0;
if (a.x > (layer == 0 ? 0.22 : 0.15) * amount) return vec4(0.0);
float size = mix(sizes.x, sizes.y, a.y * a.y), top = id.y * cell.y + 1.05 * size, low = (id.y + 1.0) * cell.y - 1.05 * size, y0 = mix(top, low, 0.55 * b.x);
float born = y0 / (0.5 * run) + 0.4 + 1.4 * b.y, life = (1.6 + 2.6 * b.z) * mix(0.7, 1.3, a.y), slips = born + 0.6 + 1.8 * c.x;
float u = smoothstep(slips, slips + 0.30, t), way = c.y < 0.45 ? (low - y0) * mix(0.3, 1.0, c.z) : 0.0;
float rad = size * smoothstep(born, born + 0.35, t) * (1.0 - smoothstep(born + life - 1.2, born + life, t)) * (1.0 - 0.15 * u);
if (rad < 0.0025) return vec4(0.0);
vec2 d = p - vec2(id.x * cell.x + 1.05 * size + (cell.x - 2.1 * size) * a.z, y0 + way * u);
d.x *= 1.0 + 0.16 * (b.x - 0.5) + 0.22 * clamp(-d.y / rad, -1.0, 1.0);
d.y /= 1.12 + 2.2 * u * (1.0 - u);
float r = length(d) / rad;
if (r >= 1.0) return vec4(0.0);
vec2 dir = d / max(length(d), 1e-5), look = -d - dir * rad * 3.3 * r * (0.45 + 0.55 * r * r);
up = -dir.y * r * r;
return vec4(look.x, -look.y, 1.0 - smoothstep(0.88, 1.0, r), smoothstep(0.68, 1.0, r));
}
float plungeAir(vec2 q, float t, out float grain) {
float rise = 0.62 * (1.0 - exp(-t * 3.4)) + 0.20 * t;
vec2 p = q - vec2(0.0, rise);
p += (vec2(lensNoise2(p * 1.7 + vec2(3.0, t * 0.6)), lensNoise2(p * 1.7 + vec2(31.0, 7.0 - t * 0.5))) - 0.5) * 0.20;
float n = 0.48 * noise2(p * 2.1 + 5.0) + 0.27 * noise2(p * 4.7 + 23.0) + 0.16 * noise2(p * 10.3 + 41.0) + 0.09 * noise2(p * 23.0 + 3.0);
grain = n;
float under = q.y + (noise2(vec2(q.x * 2.1 + 9.0, 3.0 + t * 0.8)) - 0.5) * 0.60 + (n - 0.5) * 0.55 - mix(-0.75, 1.30, smoothstep(0.0, 1.10, t));
return smoothstep(-0.12, 0.62, under) * smoothstep(0.22, 0.66, n + 0.42 * exp(-t * 5.5)) * (1.0 - smoothstep(0.75, 1.45, t));
}
float plungeFizz(vec2 q, float t, float cell, float pace, float share, float seed) {
float column = floor(q.x / cell), own = pace * (0.65 + 0.70 * hash12(vec2(column, seed)));
vec2 g = vec2(q.x / cell, (q.y - own * (0.50 * (1.0 - exp(-t * 3.0)) + 0.55 * t)) / cell), c = floor(g);
vec3 r = hash33(vec3(c, seed));
if (r.z > share) return 0.0;
float size = r.z / share, now = own * (1.5 * exp(-t * 3.0) + 0.55);
vec2 d = g - c - 0.5 - vec2((r.x - 0.5) * 0.5 + 0.10 * sin(t * 9.0 + r.y * 40.0), (r.y - 0.5) * 0.4);
float rad = mix(0.055, 0.13, size * size), streak = now * 0.012 / cell;
d.y = max(abs(d.y) - streak * 0.5, 0.0);
return exp(-dot(d, d) / (rad * rad)) * mix(0.35, 1.0, size) / (1.0 + streak * 0.6 / rad);
}
uniform float frost;
float powderGrain(vec3 p) {
return noise2(p.xz + p.y * vec2(0.71, -0.53)) * 0.6 + noise2(p.zy * 2.3 + p.x * vec2(-0.47, 0.82) + 17.0) * 0.4;
}
vec3 powderLight(vec3 rd) {
float sky = float(eyeBrightnessSmooth.y) / 240.0, lamp = float(eyeBrightnessSmooth.x) / 240.0;
vec3 day = mix(vec3(0.66, 0.74, 0.86), vec3(0.82, 0.70, 0.62), gGolden);
vec3 c = mix(vec3(0.030, 0.045, 0.085), day, gDayFactor) * sky * sqrt(sky) * (1.0 - 0.35 * rainStrength)
+ vec3(0.62, 0.40, 0.20) * lamp * lamp;
c *= (0.70 + 0.42 * smoothstep(-0.8, 0.9, rd.y)) * mix(vec3(0.82, 0.92, 1.08), vec3(1.0), smoothstep(-0.3, 0.8, rd.y));
c += vec3(0.09, 0.08, 0.07) * pow4(saturate(dot(rd, gSunDir))) * sky * gDayFactor;
return max(c, vec3(0.004, 0.005, 0.008));
}
vec3 powderSnow(vec3 color, vec3 rd, float dist, bool hand, vec2 uv) {
vec3 light = powderLight(rd);
vec3 eye = fract(cameraPosition / 64.0) * 64.0;
vec3 col = light;
const vec3 reach = vec3(1.30, 0.62, 0.26), fine = vec3(3.6, 7.0, 15.0), deep = vec3(0.16, 0.20, 0.15);
for (int i = 0; i < 3; i++) {
float n = powderGrain((eye + rd * reach[i]) * fine[i] + vec3(0.0, float(i) * 7.3, 0.0));
float lump = smoothstep(0.46, 0.80, n), pit = 1.0 - smoothstep(0.18, 0.46, n);
col *= 1.0 + deep[i] * (0.75 * lump - 0.85 * pit);
}
vec3 g = (eye + rd * 0.34) * 150.0;
float glint = smoothstep(0.86, 0.93, noise2(g.xz + g.y * vec2(1.37, 0.91))) * smoothstep(0.70, 0.90, noise2(g.zy * 0.7 + gTime * 0.9 + g.x));
col += light * glint * 0.42;
float through = hand ? 0.62 : exp(-max(dist, 0.0) * 2.6);
col = mix(col, color * vec3(0.74, 0.86, 1.04) + light * 0.22, through * 0.85);
if (frost > 0.003) {
vec2 q = (uv - 0.5) * vec2(aspectRatio, 1.0);
float r = length(q / vec2(aspectRatio, 1.0) * 2.0);
float clump = noise2(q * 11.0 + 5.0) * 0.6 + noise2(q * 27.0 + 19.0) * 0.4;
float ice = smoothstep(0.0, 0.42, r - (1.38 - 0.60 * frost) + 0.62 * (clump - 0.5));
if (ice > 0.0) {
vec2 g = q * 190.0 + (noise2v(q * 60.0) - 0.5) * 3.0;
float grain = noise2(g), spark = smoothstep(0.80, 0.95, noise2(g * 0.47 + 31.0)) * smoothstep(0.55, 0.85, noise2(q * 40.0 + gTime * 0.2));
vec3 crust = light * (0.98 + 0.30 * smoothstep(0.35, 0.75, clump) + 0.22 * (grain - 0.5) + 0.45 * spark) * vec3(0.93, 0.97, 1.05);
col = mix(col, crust, saturate(ice * (0.55 + 0.45 * smoothstep(0.30, 0.70, grain))) * (0.55 + 0.40 * frost));
}
}
return col;
}
vec3 lavaInside(vec3 color, vec3 rd, float dist, bool hand, vec2 uv) {
vec3 eye = fract(cameraPosition / 64.0) * 64.0, rise = vec3(0.0, -gTime * 0.33, 0.0);
float a = powderGrain((eye + rd * 0.9) * 1.6 + rise), b = powderGrain((eye + rd * 0.45) * 3.7 + rise * 2.2 + 31.0);
float vein = 1.0 - abs(a * 0.65 + b * 0.35 - 0.5) * 2.0;
vec3 col = mix(vec3(0.22, 0.028, 0.004), vec3(0.92, 0.27, 0.022), smoothstep(0.30, 0.72, a * 0.55 + b * 0.45));
col += vec3(0.75, 0.46, 0.08) * smoothstep(0.82, 0.99, vein) * smoothstep(0.35, 0.65, b);
col *= 0.82 + 0.30 * smoothstep(-0.7, 0.9, rd.y) + 0.05 * sin(gTime * 2.3 + a * 6.0);
float through = hand ? 0.40 : exp(-max(dist, 0.0) * 3.2);
col = mix(col, color * vec3(0.55, 0.14, 0.04), through * 0.82);
float edge = length((uv - 0.5) * vec2(1.9, 2.1));
return col * (1.0 - 0.55 * smoothstep(0.55, 1.35, edge));
}
#if defined BIRDS && !defined NO_SKY_WORLD
uniform float nearSea;
#ifdef CLOUDS
uniform sampler2D colortex6;
#endif
const float BIRD_RANGE = 720.0;
const float BIRD_HOUR = 3600.0;
float segmentDistance(vec2 p, vec2 a, vec2 b, out float along) {
vec2 ab = b - a;
along = saturate(dot(p - a, ab) / max(dot(ab, ab), 1e-9));
return length(p - a - ab * along);
}
vec2 birdSwing(float t, float n, float phase) {
float w = 6.2831853 * n / BIRD_HOUR;
return vec2(sin(w * t + phase), w * cos(w * t + phase));
}
float birdShape(vec3 rd, vec3 pos, vec3 dir, float bank, float flap, float tip, float span, float size, float wing, float tail, float pixelAngle) {
float d = length(pos);
vec3 to = pos / d;
if (dot(rd, to) < cos(min(size * 1.4 / d + 2.5 * pixelAngle, 1.55))) return 0.0;
vec3 side = normalize(cross(dir, vec3(0.0, 1.0, 0.0)) + vec3(1e-4, 0.0, 0.0));
vec3 up = cross(side, dir);
vec3 s = side * cos(bank) + up * sin(bank), u = up * cos(bank) - side * sin(bank);
vec3 ex = normalize(cross(abs(to.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), to));
vec3 ey = cross(to, ex);
vec2 p = vec2(dot(rd, ex), dot(rd, ey)) / max(dot(rd, to), 1e-3) * d;
vec2 fore = vec2(dot(dir, ex), dot(dir, ey)) * size;
float along;
float m = segmentDistance(p, fore * 0.13, fore * -0.17, along) - size * mix(0.060, 0.125, 4.0 * along * (1.0 - along));
m = min(m, length(p - fore * 0.27) - size * 0.062);
m = min(m, segmentDistance(p, fore * 0.12, fore * 0.25, along) - size * 0.040);
if (tail > 0.0) m = min(m, segmentDistance(p, fore * -0.15, fore * -0.34, along) - size * tail * mix(0.035, 0.115, along));
float broad = mix(0.030, 0.165, abs(dot(to, u))) * wing;
for (int k = -1; k <= 1; k += 2) {
vec3 arm = s * float(k) * cos(flap) + u * sin(flap);
vec3 elbow3 = arm * (0.44 * span * size) + dir * (0.17 * size);
vec3 tip3 = elbow3 + (s * float(k) * cos(tip) + u * sin(tip)) * (0.58 * span * size) - dir * (0.40 * size);
vec3 mid3 = mix(elbow3, tip3, 0.5) + dir * (0.07 * size);
vec2 elbow = vec2(dot(elbow3, ex), dot(elbow3, ey)), end = vec2(dot(tip3, ex), dot(tip3, ey)), mid = vec2(dot(mid3, ex), dot(mid3, ey));
float h;
m = min(m, segmentDistance(p, fore * -0.02, elbow, h) - size * broad * mix(1.30, 0.95, h));
m = min(m, segmentDistance(p, elbow, mid, h) - size * broad * mix(0.95, 0.62, h));
m = min(m, segmentDistance(p, mid, end, h) - size * broad * mix(0.62, 0.06, h));
}
float soft = max(d * pixelAngle, 0.012);
return smoothstep(soft * 0.75, -soft * 0.75, m);
}
void renderBirds(inout vec3 color, vec3 rd, float pixelAngle, float maxDist, float thin) {
float day = smoothstep(0.02, 0.16, gSunDir.y) * (1.0 - smoothstep(0.02, 0.25, rainStrength));
if (day <= 0.0 || isEyeInWater != 0) return;
float t = mod(gTime, BIRD_HOUR);
float cover = 0.0, far = 0.0;
vec3 coat = vec3(0.0);
for (int f = 0; f < 6; f++) {
float ff = float(f);
vec3 h = hash33(vec3(ff * 7.0 + 1.0, 3.0, float(worldDay % 64)));
bool slow = f == 5;
float heading = 6.2831853 * fract(h.x + ff * 0.381966), speed = slow ? 1.2 + 1.0 * h.y : 5.5 + 6.0 * h.y;
vec2 v = floor(vec2(cos(heading), sin(heading)) * speed * (BIRD_HOUR / BIRD_RANGE) + 0.5) * (BIRD_RANGE / BIRD_HOUR);
vec2 across = vec2(-v.y, v.x) / max(length(v), 1e-3), sway = birdSwing(t, floor(28.0 + 30.0 * h.z), ff * 2.1);
vec2 place = h.zy * BIRD_RANGE + v * t + across * sway.x * (slow ? 3.0 : 10.0);
vec2 go = v + across * sway.y * (slow ? 3.0 : 10.0);
vec2 rel = mod(place - cameraPosition.xz + 0.5 * BIRD_RANGE, BIRD_RANGE) - 0.5 * BIRD_RANGE;
vec2 lap = floor((place - cameraPosition.xz + 0.5 * BIRD_RANGE) / BIRD_RANGE);
vec3 who = hash33(vec3(lap + ff * 13.7, float(worldDay % 61) + 5.0 + ff * 0.71));
if (who.x > (slow ? 0.60 : 0.46)) continue;
int kind = slow ? 4 : (who.y < 0.20 ? 0 : (who.y < 0.45 ? 1 : (who.y < 0.66 ? 2 : (who.y < 0.84 ? 3 : (nearSea > 0.4 || inOcean > 0.4 ? 5 : 2)))));
#ifdef BIRD_TEST
kind = f == 5 ? 4 : (f == 4 ? 5 : f);
#endif
float room = kind == 0 ? 34.0 : (kind == 1 || kind == 5 ? 17.0 : (kind == 4 ? 34.0 : 7.0));
vec2 rise = birdSwing(t, floor(40.0 + 40.0 * who.z), who.z * 40.0);
float height = (kind == 0 ? 120.0 + 34.0 * who.z : (kind == 1 ? 84.0 + 24.0 * who.z : (kind == 4 ? 122.0 + 44.0 * who.z : (kind == 5 ? 72.0 + 22.0 * who.z : 92.0 + 46.0 * who.z))));
vec3 C = vec3(rel.x, height + 4.0 * rise.x - cameraPosition.y, rel.y);
#ifdef BIRD_TEST
vec3 ahead = -gbufferModelViewInverse[2].xyz, sideways = gbufferModelViewInverse[0].xyz, upward = gbufferModelViewInverse[1].xyz;
C = ahead * (22.0 + 5.0 * ff) + sideways * (mod(ff, 3.0) - 1.0) * 13.0 + upward * (ff < 3.0 ? 7.0 : -3.0);
#endif
float D = length(C), reach = room + 12.0;
if (D > 310.0 + room || (D > reach && dot(rd, C) < D * cos(min(reach / D, 1.5)))) continue;
vec3 vel = vec3(go.x, 4.0 * rise.y, go.y);
vec3 lead = normalize(vel), flank = normalize(cross(lead, vec3(0.0, 1.0, 0.0)) + vec3(1e-4, 0.0, 0.0));
int count = kind == 0 ? 7 + int(who.z * 7.0) : (kind == 1 ? 8 + int(who.z * 8.0) : (kind == 2 ? 2 : (kind == 5 ? 3 + int(who.z * 4.0) : 1)));
for (int i = 0; i < count; i++) {
float fi = float(i);
vec3 g = hash33(vec3(fi + 2.0, ff + lap.x * 0.31, 9.0 + lap.y * 0.17));
vec3 pos = C, move = vel;
float bank = 0.0, size = 0.7, wing = 1.0, span = 1.0, tail = 0.35, flap, tip;
float beat, busy;
if (kind == 0) {
float rank = floor((fi + 1.0) * 0.5);
vec2 bob = birdSwing(t, 420.0 + floor(200.0 * g.x), fi);
pos += -lead * (rank * 3.6 + 1.3 * g.x) + flank * (rank * 3.0 + 0.9 * g.y) * (i % 2 == 0 ? 1.0 : -1.0) + vec3(0.0, 0.9 * g.z + 0.35 * bob.x, 0.0);
move.y += 0.35 * bob.y;
size = 0.95 * (0.9 + 0.2 * g.z); wing = 0.95; tail = 0.25;
beat = t * (19.0 + 3.0 * g.y) + g.x * 40.0; busy = 1.0;
flap = 0.12 + 0.52 * sin(beat); tip = 0.05 + 0.50 * sin(beat - 0.9);
} else if (kind == 1) {
vec2 a = birdSwing(t, 560.0 + floor(400.0 * g.x), g.y * 30.0), b = birdSwing(t, 700.0 + floor(400.0 * g.z), g.x * 30.0), c = birdSwing(t, 620.0 + floor(300.0 * g.y), g.z * 30.0);
pos += (g - 0.5) * vec3(17.0, 6.0, 17.0) + vec3(a.x, 0.45 * b.x, c.x) * 2.0;
move += vec3(a.y, 0.45 * b.y, c.y) * 2.0;
size = 0.34 * (0.85 + 0.35 * g.y); wing = 1.45; tail = 0.55;
beat = t * (50.0 + 10.0 * g.z) + g.x * 40.0; busy = smoothstep(-0.35, 0.05, birdSwing(t, 1500.0 + floor(400.0 * g.x), g.y * 20.0).x);
flap = mix(-0.25, 0.80 * sin(beat), busy); tip = mix(-0.45, 0.60 * sin(beat - 0.8), busy); span = mix(0.30, 1.0, busy);
} else if (kind == 4) {
float n = floor(120.0 + 60.0 * g.x), w = 6.2831853 * n / BIRD_HOUR, a = w * t + g.y * 6.28, R = 20.0 + 12.0 * g.z;
pos += vec3(cos(a), 0.0, sin(a)) * R;
move += vec3(-sin(a), 0.0, cos(a)) * R * w;
bank = -0.42; size = 1.45; wing = 1.55; tail = 0.95;
beat = t * 9.0 + g.x * 40.0; busy = smoothstep(0.80, 0.93, birdSwing(t, 130.0, g.z * 17.0).x);
flap = mix(0.14, 0.42 * sin(beat), busy); tip = mix(0.30, 0.45 * sin(beat - 0.8), busy);
} else {
vec2 a = birdSwing(t, 230.0 + floor(200.0 * g.x), g.y * 30.0), b = birdSwing(t, 310.0 + floor(200.0 * g.z), g.x * 30.0);
if (kind == 2) pos += flank * (i == 0 ? -1.3 : 1.3) + lead * (i == 0 ? 0.7 : -0.7);
if (kind == 5) pos += (g - 0.5) * vec3(24.0, 8.0, 24.0);
pos += flank * a.x * 1.6 + vec3(0.0, b.x * 0.9, 0.0);
move += flank * a.y * 1.6 + vec3(0.0, b.y * 0.9, 0.0);
bank = clamp(-a.x * 0.30, -0.35, 0.35);
size = kind == 5 ? 0.92 : 0.55 + 0.25 * g.y; wing = kind == 5 ? 0.80 : 1.05; span = kind == 5 ? 1.12 : 1.0; tail = kind == 5 ? 0.45 : 0.35;
beat = t * (kind == 5 ? 14.0 : 26.0 + 6.0 * g.z) + g.x * 40.0; busy = smoothstep(-0.20, 0.40, birdSwing(t, 300.0 + floor(150.0 * g.z), g.x * 17.0 + fi).x);
flap = mix(0.16, 0.70 * sin(beat), busy); tip = mix(kind == 5 ? -0.18 : 0.10, 0.55 * sin(beat - 0.9), busy);
}
float d = length(pos);
if (d < 22.0) {
float near = sqr(1.0 - d / 22.0);
vec3 away = normalize(pos + vec3(0.0, 0.35 * d + 0.5, 0.0));
pos += away * near * 9.0;
move += away * near * 14.0;
d = length(pos);
}
if (d > maxDist) continue;
float c = birdShape(rd, pos, normalize(move), bank, flap, tip, span, size, wing, tail, pixelAngle) * (1.0 - smoothstep(190.0, 300.0, d));
if (c > cover) {
cover = c; far = d;
coat = kind == 5 ? vec3(0.62, 0.64, 0.66) : (kind == 0 ? vec3(0.085, 0.070, 0.055) : (kind == 4 ? vec3(0.070, 0.045, 0.028) : vec3(0.050, 0.045, 0.042)));
}
}
}
cover *= day * thin;
if (cover <= 0.0) return;
vec3 lit = coat * (stateFetch(STATE_LIGHT) * 0.55 + shIrradiance(stateSkySH(), vec3(0.0, 1.0, 0.0)) * 0.85);
color = mix(color, mix(lit, color, 0.85 * smoothstep(50.0, 320.0, far)), cover * 0.93);
}
#endif
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16;
const int colortex2Format = RGBA8;
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = RGBA16F;
const int colortex7Format = RGBA16F;
const int colortex8Format = RGBA16;
const int colortex9Format = RGBA16;
const int colortex10Format = RGBA16F;
const int colortex11Format = RGBA16F;
const int colortex12Format = RGBA16F;
const int colortex13Format = RGBA16F;
const int colortex14Format = RGBA16F;
const int colortex15Format = RGBA16F;
*/
const bool colortex0Clear = true;
const bool colortex1Clear = true;
const bool colortex2Clear = true;
const bool colortex3Clear = true;
const bool colortex4Clear = false;
const bool colortex5Clear = false;
const bool colortex6Clear = false;
const bool colortex7Clear = false;
const bool colortex8Clear = true;
const bool colortex9Clear = true;
const bool colortex10Clear = false;
const bool colortex11Clear = false;
const bool colortex12Clear = false;
const bool colortex13Clear = false;
const bool colortex14Clear = false;
const bool colortex15Clear = true;
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 1.0);
const vec4 colortex1ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex2ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex8ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex9ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex15ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
in vec2 vUv;
uniform sampler2D colortex2;
uniform sampler2D colortex0;
uniform sampler2D colortex12;
uniform sampler2D depthtex1;
uniform sampler2D colortex8;
uniform sampler2D colortex11;
uniform sampler2D depthtex0;
#include "/lib/settings.glsl"
#if defined LOADING_SCREEN && defined IRIS_FEATURE_SSBO && defined IRIS_FEATURE_COMPUTE_SHADERS && defined IRIS_FEATURE_CUSTOM_IMAGES
#define LOADING_ON
#endif
#if defined LOADING_ON && defined RELIEF
#define LOAD_BLOCKS
#endif
#define ALV_VERSION ivec3(1, 2, 5)
#ifdef LOADING_ON
layout(std430, binding = 1) buffer LoadState {
float loadTime;
float loadReadyAt;
float loadShown;
float loadSky;
float loadLight;
uint loadFrames;
uint loadQuiet;
uint loadDone, loadTotal;
};
#endif
#ifdef LOADING_ON
const uvec2 LOAD_FONT[40] = uvec2[](
uvec2(1033774u, 17969u), uvec2(1001022u, 31281u), uvec2(541230u, 14896u), uvec2(575068u, 29265u), uvec2(999967u, 32272u), uvec2(999967u, 16912u),
uvec2(770606u, 15921u), uvec2(1033777u, 17969u), uvec2(135310u, 14468u), uvec2(807505u, 18004u), uvec2(541200u, 32272u), uvec2(710513u, 17969u),
uvec2(644913u, 17969u), uvec2(575022u, 14897u), uvec2(1001022u, 16912u), uvec2(1001022u, 18004u), uvec2(475663u, 30753u), uvec2(135327u, 4228u),
uvec2(575025u, 14897u), uvec2(575025u, 4433u), uvec2(706097u, 18293u), uvec2(141873u, 4228u), uvec2(133183u, 32264u), uvec2(708142u, 14905u),
uvec2(135556u, 14468u), uvec2(198190u, 32264u), uvec2(198190u, 14881u), uvec2(600258u, 2143u), uvec2(64031u, 14881u), uvec2(999686u, 14897u),
uvec2(133183u, 8456u), uvec2(476718u, 14897u), uvec2(509486u, 12353u), uvec2(0u, 0u), uvec2(0u, 12672u), uvec2(133185u, 16648u),
uvec2(133977u, 19816u), uvec2(1020032u, 132u), uvec2(574464u, 4433u), uvec2(591904u, 276u));
const int LOAD_EACUTE = 40;
const int LOAD_TEXT[175] = int[](
0, 10, 19, 13, 15, 0, 3, 0, 33, 37, 33, 8, 0, 16, 7, 0, 3, 4, 15, 16, 33, 2, 13, 11,
14, 8, 10, 4, 3, 16, 7, 0, 3, 4, 15, 16, 33, 2, 13, 11, 14, 8, 10, 0, 3, 13, 16, 16,
9, 21, 33, 0, 12, 3, 33, 0, 8, 15, 2, 40, 18, 33, 4, 33, 0, 17, 11, 13, 16, 5, 4, 15,
0, 10, 8, 6, 7, 17, 16, 10, 18, 22, 4, 16, 1, 10, 13, 2, 9, 33, 15, 4, 10, 8, 4, 5,
15, 4, 10, 4, 19, 13, 33, 3, 13, 16, 33, 1, 10, 13, 2, 13, 16, 12, 4, 18, 15, 0, 10, 33,
12, 4, 17, 20, 13, 15, 9, 33, 15, 4, 3, 4, 33, 12, 4, 18, 15, 0, 10, 33, 13, 9, 24, 34,
26, 33, 0, 24, 34, 26, 33, 1, 24, 34, 25, 33, 0, 24, 34, 25, 33, 1, 24, 34, 24, 33, 0, 24,
34, 24, 33, 1, 24, 34, 23);
const ivec2 LOAD_TITLE = ivec2(0, 8);
const ivec2 LOAD_IA = ivec2(8, 5);
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_COMPILED = ivec2(29, 18);
#else
const ivec2 LOAD_COMPILED = ivec2(13, 16);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_SKY = ivec2(58, 15);
#else
const ivec2 LOAD_SKY = ivec2(47, 11);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_LIGHT = ivec2(79, 5);
#else
const ivec2 LOAD_LIGHT = ivec2(73, 6);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_TILES = ivec2(96, 17);
#else
const ivec2 LOAD_TILES = ivec2(84, 12);
#endif
#if LOADING_LANGUAGE == 1
const ivec2 LOAD_NET = ivec2(128, 12);
#else
const ivec2 LOAD_NET = ivec2(113, 15);
#endif
const ivec2 LOAD_OK = ivec2(140, 2);
const ivec2 LOAD_M130 = ivec2(142, 5);
const ivec2 LOAD_M131 = ivec2(147, 5);
const ivec2 LOAD_M120 = ivec2(152, 5);
const ivec2 LOAD_M121 = ivec2(157, 5);
const ivec2 LOAD_M110 = ivec2(162, 5);
const ivec2 LOAD_M111 = ivec2(167, 5);
const ivec2 LOAD_M100 = ivec2(172, 3);
const int LOAD_DIGIT_0 = 23, LOAD_SLASH = 35, LOAD_PERCENT = 36, LOAD_V = 38, LOAD_DOT = 34, LOAD_TICK = 39;
#if defined DEPTHER && defined LABPBR && defined PARALLAX && defined LOAD_BLOCKS
#define LOAD_AI
#endif
bool loadGlyph(int g, ivec2 q) {
if (g == LOAD_EACUTE) {
if ((q.y == -2 && q.x == 3) || (q.y == -1 && q.x == 2)) return true;
g = 4;
}
if (q.x < 0 || q.x > 4 || q.y < 0 || q.y > 6) return false;
uvec2 f = LOAD_FONT[g];
uint row = q.y < 4 ? f.x >> uint(5 * q.y) : f.y >> uint(5 * (q.y - 4));
return ((row >> uint(4 - q.x)) & 1u) != 0u;
}
bool loadWords(vec2 p, ivec2 words, float s, bool bold, out int letter) {
ivec2 f = ivec2(floor(p / s));
int adv = bold ? 7 : 6;
letter = 0;
if (f.x < 0 || f.y < -2 || f.y > 6 || f.x >= words.y * adv) return false;
letter = f.x / adv;
ivec2 q = ivec2(f.x - letter * adv, f.y);
int g = LOAD_TEXT[words.x + letter];
return loadGlyph(g, q) || (bold && loadGlyph(g, q - ivec2(1, 0)));
}
float loadWidth(int letters, float s, bool bold) { return float(letters * (bold ? 7 : 6) - 1) * s; }
void loadPrint(inout vec3 c, vec2 p, ivec2 words, float s, vec3 ink, float a) {
int i;
if (loadWords(p - vec2(s), words, s, false, i)) c = mix(c, ink * 0.25, a);
if (loadWords(p, words, s, false, i)) c = mix(c, ink, a);
}
bool loadRow(vec2 p, int codes[12], int n, float s) {
ivec2 f = ivec2(floor(p / s));
if (f.x < 0 || f.y < 0 || f.y > 6 || f.x >= n * 6) return false;
int i = f.x / 6;
return loadGlyph(codes[i], ivec2(f.x - i * 6, f.y));
}
int loadNumber(inout int codes[12], int n, uint v) {
int len = v > 999u ? 4 : (v > 99u ? 3 : (v > 9u ? 2 : 1));
for (int i = len - 1; i >= 0; i--) { codes[n + i] = LOAD_DIGIT_0 + int(v % 10u); v /= 10u; }
return n + len;
}
void loadRight(inout vec3 c, vec2 p, int codes[12], int n, float s, vec3 ink, float a) {
vec2 q = p + vec2(loadWidth(n, s, false), 0.0);
if (loadRow(q - vec2(s), codes, n, s)) c = mix(c, ink * 0.25, a);
if (loadRow(q, codes, n, s)) c = mix(c, ink, a);
}
const vec3 LOAD_COLOURS[8] = vec3[](
vec3(0.333, 0.333, 1.0), vec3(0.667, 0.0, 0.667), vec3(1.0, 0.333, 1.0), vec3(1.0, 0.333, 0.333),
vec3(1.0, 0.667, 0.0), vec3(1.0, 1.0, 0.333), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0));
void loadItem(inout vec3 c, vec2 p, float wide, float s, ivec2 words, ivec2 more, bool done, int codes[12], int n, float a) {
if (p.y < -3.0 * s || p.y > 9.0 * s) return;
vec3 ink = done ? vec3(0.92) : vec3(0.78);
if (done) {
if (loadGlyph(LOAD_TICK, ivec2(floor(p / s)))) c = mix(c, vec3(0.45, 0.95, 0.55), a);
} else {
ivec2 q = ivec2(floor((p - vec2(0.0, 0.5 * s)) / (2.0 * s)));
if (all(greaterThanEqual(q, ivec2(0))) && all(lessThan(q, ivec2(3))) && q != ivec2(1)) {
float turn = fract(frameTimeCounter * 1.3) * 8.0;
const int ORDER[9] = int[](0, 1, 2, 7, 0, 3, 6, 5, 4);
float d = mod(turn - float(ORDER[q.y * 3 + q.x]), 8.0);
c = mix(c, vec3(1.0, 0.72, 0.25), a * (d < 1.0 ? 1.0 : (d < 2.0 ? 0.55 : 0.18)));
}
}
vec2 t = p - vec2(9.0 * s, 0.0);
loadPrint(c, t, words, s, ink, a);
if (more.y > 0) loadPrint(c, t - vec2(float(words.y * 6) * s, 0.0), more, s, ink, a);
if (done) {
int i;
vec2 r = t - vec2(wide - 9.0 * s - loadWidth(LOAD_OK.y, s, false), 0.0);
if (loadWords(r - vec2(s), LOAD_OK, s, false, i)) c = mix(c, vec3(0.1, 0.25, 0.12), a);
if (loadWords(r, LOAD_OK, s, false, i)) c = mix(c, vec3(0.45, 0.95, 0.55), a);
} else if (n > 0) {
loadRight(c, t - vec2(wide - 9.0 * s, 0.0), codes, n, s, vec3(0.70), a);
}
}
vec3 loadingScreen(vec3 color) {
float shown = loadShown, ready = loadReadyAt, t = loadTime;
float sky = loadSky, light = loadLight;
uint done = loadDone, total = loadTotal, quiet = loadQuiet, frames = loadFrames;
#ifdef LOADING_TEST
shown = 0.62; ready = 0.0; t = 3.0; sky = 1.0; light = 0.7; done = 312u; total = 540u; quiet = 0u; frames = 40u;
#endif
float a = ready > 0.0 ? 1.0 - smoothstep(0.3, 1.2, t - ready) : 1.0;
if (a <= 0.0 || frames == 0u || frames > 6000u) return color;
vec2 view = vec2(viewWidth, viewHeight), p = vec2(gl_FragCoord.x, viewHeight - gl_FragCoord.y);
float s = max(1.0, floor(min(viewHeight / 270.0, viewWidth / 420.0)));
float wide = 200.0 * s, high = 98.0 * s;
vec2 o = floor(vec2((view.x - wide) * 0.5, (view.y - high) * 0.5));
vec2 m = (p - view * 0.5) / view.y;
float low = (m.y - 0.16) * 4.5;
float glow = exp(-low * low) * exp(-m.x * m.x * 2.2);
vec3 back = mix(vec3(0.020, 0.018, 0.042), vec3(0.17, 0.075, 0.072), glow);
color = mix(color, back + (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0, 0.86 * a);
float big = 3.0 * s;
vec2 q = p - vec2(o.x + floor((wide - loadWidth(LOAD_TITLE.y, big, true)) * 0.5), o.y);
int i;
if (loadWords(q - vec2(big), LOAD_TITLE, big, true, i)) color = mix(color, LOAD_COLOURS[i] * 0.25, a);
if (loadWords(q, LOAD_TITLE, big, true, i)) color = mix(color, LOAD_COLOURS[i], a);
int v[12];
int n = 0;
v[n++] = LOAD_V;
n = loadNumber(v, n, uint(ALV_VERSION.x)); v[n++] = LOAD_DOT;
n = loadNumber(v, n, uint(ALV_VERSION.y)); v[n++] = LOAD_DOT;
n = loadNumber(v, n, uint(ALV_VERSION.z));
float ia = 0.0;
#ifdef LOAD_AI
ia = float(LOAD_IA.y * 6) * s;
#endif
q = p - vec2(o.x + floor((wide - loadWidth(n, s, false) - ia) * 0.5), o.y + 25.0 * s);
if (loadRow(q - vec2(s), v, n, s)) color = mix(color, vec3(0.25, 0.25, 0.08), a);
if (loadRow(q, v, n, s)) color = mix(color, vec3(1.0, 1.0, 0.333), a);
#ifdef LOAD_AI
loadPrint(color, q - vec2(float(n * 6) * s, 0.0), LOAD_IA, s, vec3(1.0, 0.333, 1.0), a);
#endif
int share[12];
int ns = loadNumber(share, 0, uint(floor(clamp(shown, 0.0, 1.0) * 100.0 + 0.5)));
share[ns++] = LOAD_PERCENT;
loadRight(color, p - o - vec2(wide, 34.0 * s), share, ns, s, vec3(0.85), a);
vec2 b = p - o - vec2(0.0, 43.0 * s);
if (b.x >= 0.0 && b.x < wide && b.y >= 0.0 && b.y < 5.0 * s) {
bool edge = b.x < s || b.x >= wide - s || b.y < s || b.y >= 4.0 * s;
if (edge) color = mix(color, vec3(0.55, 0.52, 0.62), a * 0.8);
else if (b.x - s < (wide - 2.0 * s) * clamp(shown, 0.0, 1.0)) {
float u = (b.x - s) / (wide - 2.0 * s) * 5.0;
int k = int(floor(u));
const int STOPS[6] = int[](0, 2, 3, 4, 5, 6);
vec3 fill = mix(LOAD_COLOURS[STOPS[min(k, 5)]], LOAD_COLOURS[STOPS[min(k + 1, 5)]], fract(u));
color = mix(color, fill * (b.y < 2.0 * s ? 1.0 : 0.82), a);
} else color = mix(color, vec3(0.0), a * 0.35);
}
int codes[12];
float row = 55.0 * s;
vec2 at = p - o - vec2(0.0, row);
loadItem(color, at, wide, s, LOAD_COMPILED, ivec2(0), true, codes, 0, a);
row += 11.0 * s;
n = loadNumber(codes, 0, uint(floor(clamp(sky, 0.0, 1.0) * 100.0)));
codes[n++] = LOAD_PERCENT;
loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_SKY, ivec2(0), sky >= 1.0, codes, n, a);
row += 11.0 * s;
#ifdef COLORED_LIGHT
n = loadNumber(codes, 0, uint(floor(clamp(light, 0.0, 1.0) * 100.0)));
codes[n++] = LOAD_PERCENT;
loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_LIGHT, ivec2(0), light >= 1.0, codes, n, a);
row += 11.0 * s;
#endif
#ifdef LOAD_BLOCKS
bool made = ready > 0.0 || (quiet > 20u && (total > 0u || frames > 90u));
n = loadNumber(codes, 0, done);
codes[n++] = LOAD_SLASH;
n = loadNumber(codes, n, total);
#ifdef LOAD_AI
#if DEPTHER_PICK == 131
ivec2 model = LOAD_M131;
#elif DEPTHER_PICK == 120
ivec2 model = LOAD_M120;
#elif DEPTHER_PICK == 121
ivec2 model = LOAD_M121;
#elif DEPTHER_PICK == 110
ivec2 model = LOAD_M110;
#elif DEPTHER_PICK == 111
ivec2 model = LOAD_M111;
#elif DEPTHER_PICK == 100
ivec2 model = LOAD_M100;
#else
ivec2 model = LOAD_M130;
#endif
loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_NET, model, made, codes, total > 0u ? n : 0, a);
#else
loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_TILES, ivec2(0), made, codes, total > 0u ? n : 0, a);
#endif
#endif
return color;
}
#endif
#if defined BODY_EFFECTS && defined IS_IRIS
uniform float currentPlayerHealth;
uniform float currentPlayerAir;
uniform float hurtFx;
#endif
layout(location = 0) out vec4 fragColor;
#ifndef HALATION
#define HALATION 0.72
#endif
#ifndef VEIL
#define VEIL 0.30
#endif
#ifndef VEIL_HUE
#define VEIL_HUE vec3(0.62, 1.08, 0.80)
#endif
#define VEIL_BEHIND vec3(0.74, 1.00, 1.32)
#define VEIL_BACK 0.16
#ifndef SHADE_COLD
#define SHADE_COLD vec3(0.85, 1.00, 1.25)
#endif
#ifndef LIGHT_BREATH
#define LIGHT_BREATH 0.04
#endif
#ifndef SHADE_SENSE
#define SHADE_SENSE 0.46
#endif
#ifndef FAR_COOL
#define FAR_COOL vec3(0.92, 0.95, 1.16)
#endif
float skyShare(ivec2 px) {
float d = sceneDepth0(px);
if (d >= SKY_DEPTH) return 1.0;
if (d < 0.56 || isEyeInWater == 1) return 0.0;
#ifdef NO_SKY_WORLD
return 0.0;
#else
vec4 w8 = texelFetch(colortex8, px, 0);
return worldEdgeFade(viewToPlayer(screenToView((vec2(px) + 0.5) / viewSize(), d)), w8.b > 0.0 && w8.a > 0.9);
#endif
}
#ifndef SUN_LIFT
#define SUN_LIFT 0.20
#endif
float sunOnIt(ivec2 px, float l, float veil) {
ivec2 last = ivec2(viewSize()) - 1;
vec3 own = texelFetch(colortex2, px, 0).rgb * 0.36;
own += (texelFetch(colortex2, min(px + ivec2(1, 1), last), 0).rgb + texelFetch(colortex2, max(px - ivec2(1, 1), ivec2(0)), 0).rgb) * 0.16;
own += (texelFetch(colortex2, clamp(px + ivec2(1, -1), ivec2(0), last), 0).rgb + texelFetch(colortex2, clamp(px + ivec2(-1, 1), ivec2(0), last), 0).rgb) * 0.16;
float a = luminance(srgbToLinear(own));
return smoothstep(0.34, 0.76, l / (1.0 - exp(-1.6 * a) + 0.012 + 0.030 * veil)) * smoothstep(0.006, 0.026, a);
}
void main() {
initGlobals();
ivec2 px = ivec2(gl_FragCoord.xy);
vec3 color = texelFetch(colortex0, px, 0).rgb;
bool bentView = false;
vec2 seen = vUv;
#if DEBUG_VIEW == 3 || DEBUG_VIEW == 4 || DEBUG_VIEW == 6 || DEBUG_VIEW == 7
fragColor = vec4(linearToSrgb(saturate(color)), 1.0);
return;
#endif
#ifdef WATER_ON_LENS
{
vec3 lens = stateFetch(STATE_LENS);
#ifdef LENS_TEST
lens = vec3(LENS_TEST, LENS_TEST, 1.0);
#endif
vec2 q = vec2(vUv.x * aspectRatio, vUv.y), toUv = vec2(1.0 / aspectRatio, 1.0);
#ifdef AUTO_EXPOSURE
float white = 1.0 / max(stateFetch(STATE_EXPOSURE).r, 0.25);
#else
float white = 0.5;
#endif
if (isEyeInWater == 0 && lens.r < 7.5 && lens.b > 0.02) {
float t = lens.r, force = sqrt(saturate(lens.b * 1.25)), run = 1.35 * mix(0.45, 1.0, length(gUpView.xy));
vec2 bend = vec2(0.0);
float thick = 0.0, wet = 0.0, steep = 0.0;
if (t < 3.4) {
float e = 1.5 / viewHeight, k0, k1, h = lensWater(q, t, run, thick, wet);
vec2 slope = vec2(lensWater(q + vec2(e, 0.0), t, run, k0, k1) - h, lensWater(q + vec2(0.0, e), t, run, k0, k1) - h) / e * (force * (1.0 - smoothstep(2.8, 3.4, t)));
steep = length(slope);
bend = -0.060 * slope / (1.0 + steep / 1.6);
bend += (1.0 / (1.0 + 0.09 * force * exp(-t / 0.45)) - 1.0) * (q - 0.5 * vec2(aspectRatio, 1.0));
}
float upA = 0.0, upB = 0.0;
vec4 bead = t > 0.4 ? lensBead(q, t, run, force, 0, upA) : vec4(0.0), small = t > 0.4 ? lensBead(q, t, run, force, 1, upB) : vec4(0.0);
if (small.z > bead.z) { bead = small; upA = upB; }
bead.zw *= 1.0 - 0.8 * wet;
bend = mix(bend, bead.xy, bead.z);
if (wet * force > 0.004 || steep > 0.002 || bead.z > 0.0) {
seen = clamp(vUv + bend * toUv, vec2(0.002), vec2(0.998));
vec2 split = bend * 0.045 * toUv;
color = vec3(textureLod(colortex0, clamp(seen - split, vec2(0.002), vec2(0.998)), 0.0).r, textureLod(colortex0, seen, 0.0).g, textureLod(colortex0, clamp(seen + split, vec2(0.002), vec2(0.998)), 0.0).b);
float soft = (0.0015 * wet + 0.0052 * pow(thick, 1.5)) * (1.0 - 0.6 * bead.z) * viewHeight * force * (1.0 - smoothstep(2.2, 3.4, t)), tile = log2(max(soft, 0.01) / 2.9);
#ifdef BLOOM
if (tile <= 0.0) color = mix(color, bloomTileSample(colortex12, seen, 1.0, viewSize()), saturate(soft / 2.9));
else color = mix(bloomTileSample(colortex12, seen, floor(tile) + 1.0, viewSize()), bloomTileSample(colortex12, seen, min(floor(tile) + 2.0, float(BLOOM_TILES)), viewSize()), fract(tile));
vec3 sky = bloomTileSample(colortex12, vec2(0.5, 0.94), 5.0, viewSize()), ground = bloomTileSample(colortex12, vec2(0.5, 0.06), 5.0, viewSize());
color = mix(color, mix(ground, sky, saturate(0.5 + 0.9 * upA)) * (upA > 0.0 ? 1.15 : 0.7), 0.38 * bead.w * bead.z);
color += sky * (0.16 * smoothstep(0.35, 1.9, -bend.y * 60.0 * 0.4) * wet * force);
#endif
color *= 1.0 - 0.26 * smoothstep(0.5, 2.2, steep) * wet;
bentView = true;
}
} else if (isEyeInWater == 1 && lens.g < 2.2) {
float t = lens.g, stir = exp(-t * 3.2), grain;
vec2 sway = (vec2(lensNoise2(q * 1.5 + vec2(3.0, -t * 1.4)), lensNoise2(q * 1.5 + vec2(27.0, -t * 1.7))) - 0.5) * 0.115 * stir + (vec2(lensNoise2(q * 4.3 + vec2(9.0, -t * 2.6)), lensNoise2(q * 4.3 + vec2(51.0, -t * 2.9))) - 0.5) * 0.030 * stir;
seen = clamp(vUv + (sway - (vUv - 0.5) * vec2(aspectRatio, 1.0) * 0.07 * exp(-t * 5.0)) * toUv, vec2(0.002), vec2(0.998));
float air = plungeAir(q + sway * 0.5, t, grain);
color = textureLod(colortex0, seen, 0.0).rgb;
#ifdef BLOOM
float soft = (0.0125 * air + 0.0060 * stir) * viewHeight, tile = log2(max(soft, 0.01) / 2.9);
if (tile <= 0.0) color = mix(color, bloomTileSample(colortex12, seen, 1.0, viewSize()), saturate(soft / 2.9));
else color = mix(bloomTileSample(colortex12, seen, floor(tile) + 1.0, viewSize()), bloomTileSample(colortex12, seen, min(floor(tile) + 2.0, float(BLOOM_TILES)), viewSize()), fract(tile));
vec3 around = mix(bloomTileSample(colortex12, mix(seen, vec2(0.5), 0.35), 6.0, viewSize()), bloomTileSample(colortex12, vec2(0.5, 0.85), 6.0, viewSize()), 0.5);
#else
vec3 around = color;
#endif
vec3 milk = mix(vec3(luminance(around)), around, 0.72) * mix(1.25, 2.30, vUv.y) + white * vec3(0.030, 0.052, 0.054) * mix(0.10, 1.0, gDayFactor);
vec2 up = q + sway * 0.5 - vec2(0.0, 0.62 * (1.0 - exp(-t * 3.4)) + 0.20 * t);
float dust = noise2(up * 150.0) * 0.5 + noise2(up * 290.0 + 7.0) * 0.5 - 0.5;
color = mix(color, milk * (0.62 + 0.80 * grain + dust * 0.75 * (1.0 - 0.6 * air)), air * 0.90);
float swarm = smoothstep(0.46, 0.74, noise2(up * vec2(2.9, 1.5) + 13.0) * 0.65 + noise2(up * vec2(7.1, 3.3) + 31.0) * 0.35);
float trail = smoothstep(0.02, 0.14, t) * (1.0 - smoothstep(0.35, 1.55, t + 0.50 * (1.0 - q.y)));
if (trail * swarm > 0.004) {
float fizz = plungeFizz(q + sway * 0.4, t, 0.016, 0.42, 0.66, 3.0) * 0.55 + plungeFizz(q + sway * 0.4, t, 0.029, 0.62, 0.42, 7.0) * 0.80 + plungeFizz(q + sway * 0.4, t, 0.062, 0.90, 0.22, 12.0) * 0.9;
color += milk * (fizz * trail * swarm * mix(1.3, 0.5, air));
}
bentView = true;
}
}
#endif
bool fringed = false;
if (CHROMATIC_ABERRATION + M_FRINGE > 0.0) {
vec2 ca = (vUv - 0.5) * dot(vUv - 0.5, vUv - 0.5) * 0.020 * (CHROMATIC_ABERRATION + M_FRINGE);
color.r = bentView ? color.r : textureLod(colortex0, vUv + ca, 0.0).r;
color.b = bentView ? color.b : textureLod(colortex0, vUv - ca, 0.0).b;
fringed = true;
}
#ifdef TAA
if (TAA_SHARPEN > 0.0 && !bentView) {
ivec2 lo = max(px - 1, ivec2(0)), hi = min(px + 1, ivec2(viewSize()) - 1);
vec3 a = texelFetch(colortex0, ivec2(px.x, hi.y), 0).rgb;
vec3 b = texelFetch(colortex0, ivec2(px.x, lo.y), 0).rgb;
vec3 c = texelFetch(colortex0, ivec2(hi.x, px.y), 0).rgb;
vec3 d = texelFetch(colortex0, ivec2(lo.x, px.y), 0).rgb;
vec3 mn = min(color, min(min(a, b), min(c, d)));
vec3 mx = max(color, max(max(a, b), max(c, d)));
vec3 tc = tmRange(color);
vec3 tavg = 0.25 * (tmRange(a) + tmRange(b) + tmRange(c) + tmRange(d));
vec3 sharp = tmRangeInv(max(tc + (tc - tavg) * TAA_SHARPEN * 0.9, vec3(0.0)));
if (fringed) { mn = min(mn, color); mx = max(mx, color); }
color = clamp(sharp, mn, mx);
}
#endif
#if defined BIRDS && !defined NO_SKY_WORLD
{
float zb = sceneDepth0(px);
if (zb >= 0.56) {
float thin = 1.0;
#ifdef CLOUDS
if (cameraPosition.y > CLOUD_ALTITUDE) { float a = texelFetch(colortex6, px, 0).a; thin = a < 0.0 ? 1.0 : a; }
#endif
renderBirds(color, viewDirToWorld(normalize(screenToView(vUv, 0.9))), 2.0 * gbufferProjectionInverse[1][1] / viewHeight, zb >= SKY_DEPTH ? 1e5 : length(screenToView(vUv, zb)), thin);
}
}
#endif
float plain = luminance(color);
float gone = 0.0, hills = 0.0;
#ifndef NO_SKY_WORLD
if (isEyeInWater == 0) {
float z0 = sceneDepth0(ivec2(gl_FragCoord.xy));
float off0 = z0 < 0.56 ? 0.0 : length(screenToView(vUv, z0));
gone = z0 >= SKY_DEPTH ? 0.45 : smoothstep(45.0, 130.0, off0);
hills = smoothstep(120.0, 260.0, off0);
gone *= smoothstep(-0.04, 0.12, gSunDir.y) * (1.0 - rainStrength) * (1.0 - eyeIndoors()) * (1.0 - 0.85 * inJungle);
gone *= 1.0 - smoothstep(-0.30, 0.45, dot(normalize(viewDirToWorld(screenToView(vUv, 0.9))), gSunDir)) * (1.0 - smoothstep(0.34, 0.62, gSunDir.y));
}
#endif
#if defined BLOOM && DEBUG_VIEW == 0
{
const float G[7] = float[](0.150, 0.088, 0.046, 0.024, 0.0125, 0.0065, 0.0040);
const float W[7] = float[](0.55, 0.85, 0.60, 0.50, 0.42, 0.36, 0.32);
vec3 stray = vec3(0.0), bloom = vec3(0.0), wide = vec3(0.0);
float wsum = 0.0;
#ifdef AUTO_EXPOSURE
float ex = max(stateFetch(STATE_EXPOSURE).r, 0.25);
#else
float ex = 2.0;
#endif
vec2 from = seen;
#ifndef NO_SKY_WORLD
{
vec3 Lv = worldDirToView(gSunDir);
vec2 at = vec2(gbufferProjection[0][0], gbufferProjection[1][1]) * Lv.xy / max(-Lv.z, 0.35) * 0.5 + 0.5, go = (at - seen) * 0.30;
from = clamp(seen + go * min(1.0, 0.20 / max(length(go), 1e-4)) * smoothstep(-0.05, 0.10, gSunDir.y), vec2(0.03), vec2(0.97));
}
#endif
for (int i = 0; i < BLOOM_TILES; i++) {
vec3 t = bloomTileSample(colortex12, seen, float(i + 1), viewSize());
bloom += t * W[i];
wsum += W[i];
if (i >= 4) wide += bloomTileSample(colortex12, from, float(i + 1), viewSize()) * (i == 4 ? 0.22 : i == 5 ? 0.34 : 0.44);
t /= 1.0 + luminance(t) * ex * 0.42;
stray += G[i] * max(t - color, vec3(0.0));
}
bloom /= wsum;
vec2 off = vUv - 0.5;
color += stray * (HALATION * mix(1.0, 1.50, gone) * BLOOM_STRENGTH * M_GLOW * mix(1.0, 0.45, smoothstep(0.05, 0.50, dot(off, off))));
float glow = LIGHT_BREATH * mix(1.0, 2.1, gone);
#if defined VOLUMETRIC_AIR && defined VOLUMETRIC_FOG
if (isEyeInWater == 0) glow += 0.32 * (1.0 - saturate(textureLod(colortex11, seen * ceil(viewSize() * 0.5) / viewSize(), 0.0).g));
#endif
color = mix(color, bloom, min(glow * BLOOM_STRENGTH * M_GLOW, 0.5));
#ifndef NO_SKY_WORLD
if (isEyeInWater == 0) {
float day = gDayFactor * airTropic(), l = luminance(wide), b = l * ex;
vec3 way = normalize(viewDirToWorld(screenToView(vUv, 0.9)));
float ahead = smoothstep(-0.25, 0.72, dot(way, gSunDir));
float high = smoothstep(0.26, 0.50, gSunDir.y);
vec3 hue = mix(wide / max(l, 1e-6), mix(VEIL_BEHIND, VEIL_HUE, ahead), 0.85 * high);
float much = b * smoothstep(0.10, 0.60, b) / (1.0 + 0.25 * b) * mix(VEIL_BACK, 1.0, ahead);
much *= 1.0 - 0.75 * smoothstep(0.10, 0.50, -way.y);
#ifdef VEIL_DEBUG
color = vec3(0.0);
#endif
color += hue * (VEIL * mix(0.40, 1.0, high) * (1.0 - 0.80 * skyShare(px)) * day * much / ex * BLOOM_STRENGTH * M_GLOW);
}
#endif
}
#endif
#if defined LOCAL_EXPOSURE && defined AUTO_EXPOSURE && !defined NO_SKY_WORLD && DEBUG_VIEW == 0
{
vec2 zone = atlasTileSample(colortex12, ZONE_RECT, vUv, viewSize()).xy;
float vary = max(zone.y - zone.x * zone.x, 0.0);
float own = clamp(log2(max(plain * max(stateFetch(STATE_EXPOSURE).r, 0.25) / 0.18, 1e-4)), -7.0, 5.0);
float base = mix(zone.x, own, vary / (vary + 1.1));
float under = max(-base - 0.35, 0.0);
float dusk = (1.0 - skyShare(ivec2(gl_FragCoord.xy))) * smoothstep(-0.24, -0.08, gSunDir.y) * (1.0 - smoothstep(-0.03, 0.12, gSunDir.y));
color *= exp2(0.48 * LOCAL_LIFT * M_LIFT * under / (under + 2.2) * (gDayFactor + 4.8 * dusk) * (1.0 - 0.6 * rainStrength) * (1.0 - max(blindness, darknessFactor)));
}
#endif
#if !defined NO_SKY_WORLD && DEBUG_VIEW == 0
if (isEyeInWater == 0 && GLARE_STRENGTH > 0.0) {
float seen = stateFetch(STATE_GLARE).r * (1.0 - max(blindness, darknessFactor));
if (seen > 0.002) {
float deg = degrees(acos(clamp(dot(normalize(viewDirToWorld(screenToView(vUv, 0.9))), gSunDir), -1.0, 1.0)));
vec3 sunL = stateFetch(STATE_LIGHT);
vec3 veil = mix(sunL, vec3(luminance(sunL)) * vec3(0.97, 1.0, 1.05), 0.62 * smoothstep(0.15, 0.50, gSunDir.y)) * (seen * GLARE_STRENGTH * 0.46 * 31.4 / (deg * deg + 14.0)) * (1.0 - smoothstep(14.0, 46.0, deg));
#ifdef AUTO_EXPOSURE
veil /= 1.0 + luminance(veil) * max(stateFetch(STATE_EXPOSURE).r, 0.25) * (1.0 / 0.42);
#else
veil /= 1.0 + luminance(veil) * 2.0 * (1.0 / 0.42);
#endif
color += veil;
}
}
#endif
#ifdef AUTO_EXPOSURE
vec3 expState = stateFetch(STATE_EXPOSURE);
float exposure = expState.r;
if (!(exposure > 0.0)) exposure = 2.0;
float dark = 1.0 - smoothstep(0.012, 0.09, expState.g);
if (dark > 0.0) {
float l = luminance(color);
float rods = dark * (1.0 - smoothstep(0.0012, 0.022, l));
rods *= smoothstep(0.08, 0.95, texelFetch(colortex0, px, 0).a);
vec3 own = srgbToLinear(texelFetch(colortex2, px, 0).rgb);
float warm = color.r / max(color.b, 1e-6) * (own.r > 0.002 ? clamp(own.b / own.r, 0.04, 1.0) : 1.0);
rods *= 1.0 - 0.9 * smoothstep(6.0, 12.0, warm);
color = mix(color, l * vec3(0.46, 0.83, 1.60), rods * 0.74);
}
#else
float exposure = 2.0;
#endif
color *= exposure * exp2(EXPOSURE + M_LIGHT);
#if DEBUG_VIEW == 1 || DEBUG_VIEW == 2 || DEBUG_VIEW == 5
fragColor = vec4(linearToSrgb(color / (1.0 + color)), 1.0);
return;
#endif
color = applyWhiteBalance(color, WHITE_BALANCE + M_WARM);
if (rainSeen > 0.002) {
float gloom = rainSeen * (1.0 - dryStorm) * (1.0 - 0.62 * snowStorm);
float lit = 1.0 - saturate(texelFetch(colortex0, px, 0).a);
lit = max(sqrt(lit), smoothstep(1.5, 3.2, color.r / max(color.b, 1e-6)) * smoothstep(0.07, 0.30, luminance(color)));
color *= mix(vec3(1.0), mix(mix(vec3(0.76, 0.96, 1.22), vec3(0.80, 0.98, 1.12), thunderStrength), vec3(1.16, 0.90, 0.62), lit), gloom * mix(0.45, 1.0, gDayFactor));
}
{
float l = luminance(color);
float shade = 1.0 - smoothstep(0.02, 0.45, l);
float lamp = smoothstep(2.2, 5.0, color.r / max(color.b, 1e-6)) * smoothstep(0.05, 0.4, l);
color *= mix(vec3(1.0), vec3(0.78, 0.99, 1.34), shade * (1.0 - lamp) * rainSeen * (1.0 - dryStorm) * (1.0 - 0.75 * snowStorm) * mix(0.70, 0.30, thunderStrength) * gDayFactor);
}
float golden = smoothstep(-0.08, 0.01, gSunDir.y) * (1.0 - smoothstep(0.20, 0.64, gSunDir.y)) * (1.0 - 0.85 * rainStrength);
#ifndef NO_SKY_WORLD
{
vec3 look = normalize(viewDirToWorld(screenToView(vUv, 0.9)));
vec4 wet = texelFetch(colortex8, ivec2(gl_FragCoord.xy), 0);
float solid0 = texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).r;
float open = max(skyShare(ivec2(gl_FragCoord.xy)), wet.b > 0.0 && wet.a > 0.9 && !farWaterHidden(wet.b, solid0, vUv) ? 0.85 * smoothstep(40.0, 300.0, decodeWaterDist(wet.b)) : 0.0);
float away = open * (1.0 - smoothstep(-0.45, 0.60, dot(normalize(look.xz + vec2(1e-5)), normalize(gSunDir.xz + vec2(1e-5))))) * (1.0 - smoothstep(0.03, 0.20, look.y));
float own = open * smoothstep(0.08, 0.26, gSunDir.y), up = open * smoothstep(0.10, 0.42, gSunDir.y);
color *= mix(vec3(1.0), mix(vec3(1.10, 0.99, 0.80), FAR_COOL, away), golden * (1.0 - 0.85 * own) * smoothstep(0.06, 1.3, luminance(color)));
float hue = max(color.r - color.b, 0.0) / max(color.r, 1e-5);
color = mix(color, luminance(color) * mix(vec3(1.05, 1.01, 0.91), vec3(0.95, 1.06, 0.95), saturate(inJungle) * smoothstep(0.26, 0.50, gSunDir.y)), 0.80 * up * smoothstep(0.0, 0.18, hue));
color *= mix(vec3(1.0), FAR_COOL, 0.55 * away * golden);
}
#endif
{
float l = luminance(color);
if (l > 0.9) {
float e = l - 0.9;
#ifdef NO_SKY_WORLD
color *= (0.9 + e / (1.0 + e / mix(4.8, 3.1, golden))) / l;
#else
float low = 0.9 + 0.23 * pow(log2(l / 0.9), 1.3);
color *= mix(0.9 + e / (1.0 + e / 4.8), low, golden * (1.0 - 0.80 * smoothstep(0.08, 0.26, gSunDir.y))) / l;
#endif
}
}
#ifdef NO_SKY_WORLD
float byDay = 0.0;
#else
float byDay = gDayFactor * (1.0 - rainStrength) * float(isEyeInWater == 0);
#endif
color = applyContrastLuma(color, CONTRAST + M_CONTRAST + 0.08 * rainStrength + 0.08 * thunderStrength * rainStrength);
color = tonemapAlvorada(applyHeat(color, 1.0), 0.90);
color = applySaturation(color, SATURATION * M_COLOR * (1.0 - 0.14 * rainStrength + 0.14 * golden * (1.0 - rainStrength)));
color = applyVibrance(color, 0.12 * byDay);
#ifdef NO_SKY_WORLD
color = applyDaylightBlue(color, DAYLIGHT_BLUE * byDay);
#else
vec4 waterHere = texelFetch(colortex8, px, 0);
bool mirror = waterHere.b > 0.0 && waterHere.a > 0.9;
#ifdef FAR_TERRAIN
{ float solid = texelFetch(depthtex1, px, 0).r; if (farWaterHidden(waterHere.b, solid, vUv)) mirror = false; }
#endif
float ofSky = mirror ? 1.0 : skyShare(px);
{
float bg = color.b - color.g, w = smoothstep(-0.08, 0.05, bg / max(maxOf(color), 1e-4)) * ofSky * smoothstep(0.05, 0.17, gSunDir.y) * (1.0 - rainStrength);
float red = max(color.r - (color.g - 0.5 * bg), 0.0) * w;
color.r -= 0.45 * red;
color.g += 0.35 * red;
}
vec3 asLand = ofSky < 1.0 && isEyeInWater == 0 ? applyShadeSense(color, SHADE_SENSE * 0.45 * gDayFactor) : color;
if (isEyeInWater == 0) {
float l = luminance(asLand), deepShade = (1.0 - smoothstep(0.02, 0.17, l)) * gDayFactor * (1.0 - 0.6 * rainStrength) * (1.0 - eyeIndoors()) * (1.0 - inCave);
float sunny = mirror || ofSky > 0.0 || sceneDepth0(px) < 0.56 ? 0.0 : sunOnIt(px, l, gone) * gDayFactor * (1.0 - rainStrength) * (1.0 - eyeIndoors()) * (1.0 - inCave);
deepShade *= 1.0 - 0.90 * sunny;
deepShade *= 1.0 - 0.70 * gone * (1.0 - 0.65 * hills);
vec3 cold = asLand * SHADE_COLD;
asLand = mix(asLand, cold * (l / max(luminance(cold), 1e-6)), deepShade);
asLand *= 1.0 + SUN_LIFT * sunny * (1.0 - smoothstep(0.12, 0.46, l));
#ifdef SHOW_SUN
fragColor = vec4(vec3(sunny), 1.0); return;
#endif
}
color = mix(asLand, applyDaylightBlue(color, DAYLIGHT_BLUE * byDay * (mirror ? 0.7 : 1.0)), ofSky);
#endif
color = moodTone(color);
if (isEyeInWater >= 2) {
float zp = sceneDepth0(px), dp = zp >= SKY_DEPTH ? 1e5 : length(screenToView(vUv, zp));
vec3 look = viewDirToWorld(normalize(screenToView(vUv, 0.9)));
color = isEyeInWater == 3 ? powderSnow(color, look, dp, zp < 0.56, vUv) : lavaInside(color, look, dp, zp < 0.56, vUv);
}
vec2 q = vUv - 0.5;
vec2 qr = q * vec2(aspectRatio / 1.7778, 1.0);
color *= 1.0 - max(VIGNETTE + M_CORNER, 0.0) * smoothstep(0.25, 0.95, dot(qr, qr) * 2.0);
#if defined BODY_EFFECTS && defined IS_IRIS
{
float rim = smoothstep(0.06, 0.62, dot(q, q) * 2.0);
if (currentPlayerHealth >= 0.0 && currentPlayerHealth < 0.36) {
float weak = (1.0 - smoothstep(0.06, 0.36, currentPlayerHealth));
float t = fract(gTime * mix(1.0, 1.75, weak));
float beat = exp(-t * 7.0) + 0.65 * exp(-max(t - 0.27, 0.0) * 9.0) * step(0.27, t);
color = mix(color, vec3(luminance(color)), 0.62 * weak);
color *= mix(vec3(1.0), vec3(0.62, 0.06, 0.05), rim * weak * (0.50 + 0.45 * beat));
}
if (currentPlayerAir >= 0.0 && currentPlayerAir < 0.40 && isEyeInWater == 1)
color *= 1.0 - (1.0 - smoothstep(0.0, 0.40, currentPlayerAir)) * smoothstep(0.00, 0.42, dot(q, q) * 2.0) * 0.94;
if (hurtFx > 0.004) color = mix(color, color * vec3(0.95, 0.22, 0.18) + vec3(0.10, 0.0, 0.0), rim * hurtFx * 0.75);
}
#endif
color = linearToSrgb(color);
vec3 n = blueNoiseStatic(gl_FragCoord.xy).rgb;
if (FILM_GRAIN + M_GRAIN > 0.0) color += (blueNoise(gl_FragCoord.xy).rgb - 0.5) * 0.03 * (FILM_GRAIN + M_GRAIN);
color += (n - 0.5) / 255.0;
#ifdef GRIDLINES
{
vec2 g = abs(fract(vUv * 3.0 + 0.5) - 0.5) / (3.0 * viewTexel());
float line = 1.0 - smoothstep(0.6, 1.4, min(g.x, g.y));
vec2 edge = min(vUv, 1.0 - vUv) / viewTexel();
color = mix(color, vec3(luminance(color) > 0.5 ? 0.0 : 1.0), line * 0.35 * step(4.0, min(edge.x, edge.y)));
}
#endif
#ifdef LOADING_ON
color = loadingScreen(color);
#endif
fragColor = vec4(color, 1.0);
}

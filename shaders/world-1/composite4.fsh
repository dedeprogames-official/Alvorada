#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_COMPOSITE4
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;
uniform float frameTime;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform float centerDepthSmooth;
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
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float hash11(float p) {
p = fract(p * 0.1031);
p *= p + 33.33;
p *= p + p;
return fract(p);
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
#define gameDepth0(p) min(texelFetch(depthtex0, p, 0).r, texelFetch(depthtex1, p, 0).r)
#define gameDepth0uv(u) min(textureLod(depthtex0, u, 0.0).r, textureLod(depthtex1, u, 0.0).r)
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
in vec2 vUv;
uniform sampler2D colortex0;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
const float centerDepthHalflife = 0.8;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 sceneOut;
#if DOF_MODE > 0
float focusDistance() {
#if DOF_FOCUS == 0
return centerDepthSmooth >= 0.99999 ? 4000.0 : max(linearDepth(centerDepthSmooth), 0.35);
#else
return float(DOF_FOCUS);
#endif
}
float circleOfConfusion(float depth, float focus) {
if (depth < 0.56) return 0.0;
float d = depth >= SKY_DEPTH ? 1.0e5 : linearDepth(depth);
float k = DOF_APERTURE * 0.030 / (1.0 + 0.22 * focus);
#if DOF_MODE == 1
k *= 0.35;
if (d < focus) k *= 0.5;
#endif
float c = k * (1.0 - focus / d) * viewHeight;
float limit = 0.026 * viewHeight;
return clamp(c, -limit, limit);
}
vec2 aperture(vec2 p, float r) {
const float BLADES = 7.0;
float a = atan(p.y, p.x) + 0.3;
float seg = TAU / BLADES;
float edge = cos(seg * 0.5) / cos(mod(a, seg) - seg * 0.5);
return p * r * mix(1.0, edge, 0.75);
}
vec3 depthOfField(vec3 centre, ivec2 px) {
float focus = focusDistance();
float d0 = sceneDepth0(px);
float c0 = circleOfConfusion(d0, focus);
if (d0 < 0.56) return centre;
float maxR = 0.026 * viewHeight;
const int N = 144;
float area0 = max(c0 * c0, 0.5);
vec3 sum = centre / area0;
float wsum = 1.0 / area0;
for (int i = 1; i <= N; i++) {
float r = sqrt((float(i) - 0.5) / float(N));
float a = float(i) * 2.39996323;
vec2 o = aperture(vec2(cos(a), sin(a)), r) * maxR;
vec2 uv = vUv + o * viewTexel();
if (minOf(min(uv, 1.0 - uv)) < 0.0) continue;
float ds = sceneDepth0uv(uv);
float cs = circleOfConfusion(ds, focus);
if (ds < 0.56) continue;
float reach = ds > d0 ? min(abs(cs), max(abs(c0), 0.0)) : abs(cs);
float m = smoothstep(r * maxR - 1.0, r * maxR + 1.0, reach);
if (m <= 0.0) continue;
float w = m / max(reach * reach, 0.5);
sum += min(textureLod(colortex0, uv, 0.0).rgb, vec3(200.0)) * w;
wsum += w;
}
return sum / wsum;
}
#endif
#ifdef HEAT_HAZE
vec2 heatHaze(ivec2 px) {
float depth = sceneDepth0(px);
if (depth < 0.56 || isEyeInWater != 0) return vec2(0.0);
float hot = 0.9;
float level = 1.0;
float d = depth >= SKY_DEPTH ? 400.0 : linearDepth(depth);
float amount = hot * level * smoothstep(14.0, 110.0, d);
if (amount < 0.01) return vec2(0.0);
vec2 q = vec2(vUv.x * aspectRatio, vUv.y);
float t = gTime;
float a = noise2(vec2(q.x * 34.0, q.y * 15.0 - t * 1.7)) - 0.5;
float b = noise2(vec2(q.x * 71.0 + 9.0, q.y * 33.0 - t * 3.1)) - 0.5;
return vec2((a + 0.6 * b) / aspectRatio, 0.55 * b - 0.35 * a) * 0.0058 * amount;
}
#endif
void main() {
ivec2 px = ivec2(gl_FragCoord.xy);
vec3 color = texelFetch(colortex0, px, 0).rgb;
#ifdef HEAT_HAZE
initGlobals();
vec2 bend = heatHaze(px);
if (bend != vec2(0.0)) {
vec2 at = clamp(vUv + bend, viewTexel(), 1.0 - viewTexel());
float z1 = sceneDepth0uv(at), z0 = sceneDepth0(px);
if (z1 >= 0.56 && (z1 >= SKY_DEPTH || (z0 < SKY_DEPTH && linearDepth(z1) > 0.85 * linearDepth(z0)))) color = textureLod(colortex0, at, 0.0).rgb;
}
#endif
#if DOF_MODE > 0
color = depthOfField(color, px);
#endif
#ifdef MOTION_BLUR
{
float depth = sceneDepth0(px);
if (depth >= 0.56) {
vec3 p = viewToPlayer(screenToView(vUv, depth));
vec4 pc = depth >= SKY_DEPTH ? gbufferPreviousProjection * vec4(mat3(gbufferPreviousModelView) * p, 1.0)
: gbufferPreviousProjection * (gbufferPreviousModelView * vec4(p + (cameraPosition - previousCameraPosition), 1.0));
vec2 v = vUv - (pc.xy / pc.w * 0.5 + 0.5);
v *= clamp(MOTION_BLUR_STRENGTH * 0.5 * (1.0 / 60.0) / max(frameTime, 1e-3), 0.0, 6.0);
float len = length(v * viewSize());
if (len > 1.0 && pc.w > 0.0) {
v *= min(1.0, 0.04 * viewHeight / len);
float j = blueNoise(gl_FragCoord.xy).a;
vec3 sum = color;
float w = 1.0;
for (int i = 0; i < 14; i++) {
vec2 uv = vUv + v * ((float(i) + j) / 14.0 - 0.5);
if (minOf(min(uv, 1.0 - uv)) < 0.0) continue;
if (sceneDepth0uv(uv) < 0.56) continue;
sum += textureLod(colortex0, uv, 0.0).rgb;
w += 1.0;
}
color = sum / w;
}
}
}
#endif
sceneOut = vec4(max(color, vec3(0.0)), texelFetch(colortex0, px, 0).a);
}

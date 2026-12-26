#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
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
uniform float inCave;
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }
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
float worldEdgeFade(vec3 p) {
float d = length(p.xz), r = d / worldFar();
#ifdef FAR_TERRAIN
return smoothstep(0.90, 0.99, r);
#else
float down = smoothstep(0.05, 0.30, -p.y / max(d, 1.0));
float sea = (1.0 - smoothstep(0.7, 2.6, abs(p.y + cameraPosition.y - 62.9))) * smoothstep(0.012, 0.045, -p.y / max(d, 1.0));
return smoothstep(mix(mix(1.03, 0.90, down), 0.62, sea), mix(1.08, 0.99, max(down, sea)), r);
#endif
}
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
const int STATE_LIGHT = 4;
const int STATE_LENS = 16;
const int STATE_GLARE = 10;
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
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
return worldEdgeFade(viewToPlayer(screenToView((vec2(px) + 0.5) / viewSize(), d)));
#endif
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
vec3 a = texelFetch(colortex0, px + ivec2(0, 1), 0).rgb;
vec3 b = texelFetch(colortex0, px + ivec2(0, -1), 0).rgb;
vec3 c = texelFetch(colortex0, px + ivec2(1, 0), 0).rgb;
vec3 d = texelFetch(colortex0, px + ivec2(-1, 0), 0).rgb;
vec3 mn = min(color, min(min(a, b), min(c, d)));
vec3 mx = max(color, max(max(a, b), max(c, d)));
vec3 tc = tmRange(color);
vec3 tavg = 0.25 * (tmRange(a) + tmRange(b) + tmRange(c) + tmRange(d));
vec3 sharp = tmRangeInv(max(tc + (tc - tavg) * TAA_SHARPEN * 0.9, vec3(0.0)));
if (fringed) { mn = min(mn, color); mx = max(mx, color); }
color = clamp(sharp, mn, mx);
}
#endif
float plain = luminance(color);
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
color += stray * (HALATION * BLOOM_STRENGTH * M_GLOW * mix(1.0, 0.45, smoothstep(0.05, 0.50, dot(off, off))));
float glow = LIGHT_BREATH;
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
if (rainStrength > 0.002) {
float gloom = rainStrength * (1.0 - dryStorm) * (1.0 - 0.62 * snowStorm);
float lit = 1.0 - saturate(texelFetch(colortex0, px, 0).a);
lit = max(sqrt(lit), smoothstep(1.5, 3.2, color.r / max(color.b, 1e-6)) * smoothstep(0.07, 0.30, luminance(color)));
color *= mix(vec3(1.0), mix(mix(vec3(0.76, 0.96, 1.22), vec3(0.80, 0.98, 1.12), thunderStrength), vec3(1.16, 0.90, 0.62), lit), gloom * mix(0.45, 1.0, gDayFactor));
}
{
float l = luminance(color);
float shade = 1.0 - smoothstep(0.02, 0.45, l);
float lamp = smoothstep(2.2, 5.0, color.r / max(color.b, 1e-6)) * smoothstep(0.05, 0.4, l);
color *= mix(vec3(1.0), vec3(0.78, 0.99, 1.34), shade * (1.0 - lamp) * rainStrength * (1.0 - dryStorm) * (1.0 - 0.75 * snowStorm) * mix(0.70, 0.30, thunderStrength) * gDayFactor);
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
vec3 cold = asLand * SHADE_COLD;
asLand = mix(asLand, cold * (l / max(luminance(cold), 1e-6)), deepShade);
}
color = mix(asLand, applyDaylightBlue(color, DAYLIGHT_BLUE * byDay * (mirror ? 0.7 : 1.0)), ofSky);
#endif
color = moodTone(color);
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
fragColor = vec4(color, 1.0);
}

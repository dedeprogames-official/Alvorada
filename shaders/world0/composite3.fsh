#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_COMPOSITE3
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
#define SWAY_SCALE 32.0
uniform float viewWidth;
uniform float viewHeight;
uniform float far;
uniform float frameTime;
uniform float rainStrength;
uniform int frameCounter;
uniform float snowStorm;
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec2 octSign(vec2 v) { return vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0); }
vec3 decodeNormal(vec2 e) {
e = e * 2.0 - 1.0;
vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
if (v.z < 0.0) v.xy = (1.0 - abs(v.yx)) * octSign(v.xy);
return normalize(v);
}
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
float decodeWaterDist(float c) { return 0.05 * exp2(c * 20.0); }
#define farWaterHidden(code, solid, uv) ((code) > 0.0 && (solid) < 1.0 && decodeWaterDist(code) > ((solid) < 0.56 ? 0.0 : length(screenToView(uv, solid)) * 1.01 + 0.5))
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
vec3 tmRange(vec3 c) { return c / (1.0 + luminance(c)); }
vec3 tmRangeInv(vec3 c) { return c / max(1.0 - luminance(c), 1e-4); }
in vec2 vUv;
uniform float nearSea;
uniform float stillNight;
uniform sampler2D colortex0;
uniform sampler2D colortex4;
uniform sampler2D colortex5;
uniform sampler2D colortex8;
uniform sampler2D depthtex1;
uniform sampler2D colortex9;
uniform sampler2D colortex15;
uniform sampler2D depthtex0;
#ifndef NIGHT_WATER_HUSH
#define NIGHT_WATER_HUSH 1.0
#endif
const ivec2 EXPOSURE_AT = ivec2(288 + 7, 512);
/* RENDERTARGETS: 0,5 */
layout(location = 0) out vec4 sceneOut;
layout(location = 1) out vec4 historyOut;
vec3 rgbToYCoCg(vec3 c) {
return vec3(0.25 * c.r + 0.5 * c.g + 0.25 * c.b, 0.5 * c.r - 0.5 * c.b, -0.25 * c.r + 0.5 * c.g - 0.25 * c.b);
}
vec3 yCoCgToRgb(vec3 c) {
return vec3(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z);
}
float historyDepth(ivec2 px) {
#ifdef FAR_TERRAIN
return min(linearDepth(sceneDepth0(px)), 60000.0);
#else
return linearDepth(min(sceneDepth0(px), 0.999999));
#endif
}
vec3 sampleHistory(vec2 uv) {
vec2 size = viewSize();
vec2 pos = uv * size;
vec2 c = floor(pos - 0.5) + 0.5;
vec2 f = pos - c;
vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
vec2 w3 = f * f * (-0.5 + 0.5 * f);
vec2 w12 = w1 + w2;
vec2 t0 = (c - 1.0) / size;
vec2 t3 = (c + 2.0) / size;
vec2 t12 = (c + w2 / w12) / size;
vec4 acc = vec4(0.0);
acc += vec4(textureLod(colortex5, vec2(t12.x, t0.y), 0.0).rgb, 1.0) * (w12.x * w0.y);
acc += vec4(textureLod(colortex5, vec2(t0.x, t12.y), 0.0).rgb, 1.0) * (w0.x * w12.y);
acc += vec4(textureLod(colortex5, vec2(t12.x, t12.y), 0.0).rgb, 1.0) * (w12.x * w12.y);
acc += vec4(textureLod(colortex5, vec2(t3.x, t12.y), 0.0).rgb, 1.0) * (w3.x * w12.y);
acc += vec4(textureLod(colortex5, vec2(t12.x, t3.y), 0.0).rgb, 1.0) * (w12.x * w3.y);
return max(acc.rgb / acc.a, vec3(0.0));
}
void main() {
ivec2 px = ivec2(gl_FragCoord.xy);
vec3 cur = texelFetch(colortex0, px, 0).rgb;
#ifdef TAA
float depth = 2.0;
ivec2 best = ivec2(0), rim = ivec2(viewSize()) - 1;
for (int y = -1; y <= 1; y++) {
for (int x = -1; x <= 1; x++) {
float d = sceneDepth0(clamp(px + ivec2(x, y), ivec2(0), rim));
if (d < depth) { depth = d; best = ivec2(x, y); }
}
}
#ifdef GRASS_3D
if (texelFetch(colortex9, px, 0).a > 0.5 && texelFetch(colortex8, px, 0).a < 0.5) { depth = sceneDepth0(px); best = ivec2(0); }
#endif
vec2 uvC = vUv + vec2(best) * viewTexel();
vec2 histUv = vUv;
float rift = 0.0;
if (depth >= 0.56) {
vec3 viewPos = screenToView(uvC, depth);
vec3 p = viewToPlayer(viewPos);
vec4 pc;
if (depth >= SKY_DEPTH) {
pc = gbufferPreviousProjection * vec4(mat3(gbufferPreviousModelView) * p, 1.0);
} else {
pc = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(p + (cameraPosition - previousCameraPosition), 1.0));
}
vec2 prevUv = pc.xy / pc.w * 0.5 + 0.5;
histUv = prevUv + taaJitterNdc() * 0.5 - (uvC - vUv);
#if defined GRASS_3D || defined PARALLAX
if (depth < SKY_DEPTH) {
vec4 sway = texelFetch(colortex9, px + best, 0);
float far_ = length(p);
if (sway.a > 0.25 && abs(sway.b * 512.0 - far_) < 0.25 + 0.02 * far_ && texelFetch(colortex8, px + best, 0).a < 0.5) {
vec2 went = (sway.rg - 0.5) / SWAY_SCALE;
histUv += went;
if (sway.a > 0.5)
for (int k = 0; k < 4; k++) {
vec4 other = texelFetch(colortex9, px + best + ivec2[4](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1))[k], 0);
rift = max(rift, length(((other.a > 0.5 ? (other.rg - 0.5) / SWAY_SCALE : vec2(0.0)) - went) * viewSize()));
}
}
}
#endif
if (pc.w <= 0.0) histUv = vec2(-1.0);
}
vec4 waterHere = texelFetch(colortex8, px, 0);
#ifdef FAR_TERRAIN
{ float solid = texelFetch(depthtex1, px, 0).r; if (farWaterHidden(waterHere.b, solid, vUv)) waterHere = vec4(0.0); }
#endif
float stillWater = max(1.0 - nearSea, stillNight) * (1.0 - rainStrength);
float white = waterHere.a > 0.5 && waterHere.b > 0.0 ? 14.0 : 1.0;
float hush = white > 1.0 ? NIGHT_WATER_HUSH * stillNight : 0.0, brightest = 1e9;
if (hush > 0.01) {
const int LOOKS = 20;
float k = max(texelFetch(colortex4, EXPOSURE_AT, 0).r, 0.25) * 0.8, far_ = decodeWaterDist(waterHere.b);
float reach = clamp(200.0 / far_, 2.4, 11.0) * viewHeight / 1080.0, turn = TAU * fract(52.9829189 * fract(dot(vec2(px) + 5.588238 * float(frameCounter & 63), vec2(0.06711056, 0.00583715))));
vec3 tilt = decodeNormal(waterHere.rg);
vec4 s = vec4(0.0);
vec2 round_ = vec2(0.0);
for (int i = 0; i < LOOKS; i++) {
float r = sqrt((float(i) + 0.6) / float(LOOKS)), a = float(i) * 2.3999632 + turn;
ivec2 q = clamp(px + ivec2(round(vec2(0.62 * cos(a), sin(a)) * (r * reach))), ivec2(0), ivec2(viewSize()) - 1);
vec4 there = texelFetch(colortex8, q, 0);
if (there.a < 0.5 || there.b <= 0.0) continue;
vec3 c = texelFetch(colortex0, q, 0).rgb, dn = decodeNormal(there.rg) - tilt;
float dz = (decodeWaterDist(there.b) - far_) / (0.10 * far_ + 0.3), l = luminance(c), w = 1.0 / (1.0 + l * k);
s += vec4(c, 1.0) * (exp(-1.1 * r * r - dz * dz - 550.0 * dot(dn, dn)) * w);
round_ += vec2(l * w, w);
}
if (round_.y > 0.0) brightest = (2.2 * round_.x / round_.y + 0.02 / k) / hush;
vec3 own = cur * min(1.0, brightest / max(luminance(cur), 1e-6));
s += vec4(own, 1.0) / (1.0 + luminance(own) * k);
cur = mix(cur, s.rgb / s.a, hush);
}
#define PRESS(c) ((c) / (1.0 + luminance(c) / white))
#define UNPRESS(c) ((c) / max(1.0 - luminance(c) / white, 0.02))
vec3 m1 = vec3(0.0), m2 = vec3(0.0);
vec3 mn = vec3(1e9), mx = vec3(-1e9);
for (int y = -1; y <= 1; y++) {
for (int x = -1; x <= 1; x++) {
vec3 raw = texelFetch(colortex0, clamp(px + ivec2(x, y), ivec2(0), rim), 0).rgb;
vec3 c = rgbToYCoCg(PRESS(raw));
m1 += c;
m2 += c * c;
mn = min(mn, c);
mx = max(mx, c);
}
}
m1 /= 9.0;
vec3 sigma = sqrt(max(m2 / 9.0 - m1 * m1, vec3(0.0)));
vec3 lo = max(mn, m1 - sigma * 1.35);
vec3 hi = min(mx, m1 + sigma * 1.35);
if (hush > 0.01) { vec3 c = rgbToYCoCg(PRESS(cur)); lo = mix(lo, min(mn, c), hush); hi = mix(hi, max(m1 + sigma, c), hush); }
vec3 result = cur;
if (histUv.x > 0.0 && histUv.y > 0.0 && histUv.x < 1.0 && histUv.y < 1.0) {
vec3 hist = sampleHistory(histUv);
if (!any(isnan(hist)) && !any(isinf(hist))) {
vec3 h = rgbToYCoCg(PRESS(hist));
vec3 centre = 0.5 * (lo + hi);
vec3 extent = 0.5 * (hi - lo) + 1e-5;
vec3 v = h - centre;
vec3 a = abs(v / extent);
float ma = max(a.x, max(a.y, a.z));
if (ma > 1.0) h = centre + v / ma;
vec3 c = rgbToYCoCg(PRESS(cur));
float motion = length((histUv - vUv) * viewSize());
float w = mix(0.955, 0.86, saturate(motion * 0.12));
w = min(w, mix(0.95, 0.64, smoothstep(0.30, 2.2, rift)));
if (depth < 0.56) w = min(w, 0.84);
if (white > 1.0) w = min(w, mix(mix(0.80, 0.88, stillWater), 0.93, smoothstep(10.0, 90.0, decodeWaterDist(waterHere.b))));
if (snowStorm > 0.01) {
float flake = texelFetch(colortex15, px, 0).a;
flake = max(flake, 0.7 * max(max(texelFetch(colortex15, px + ivec2(1, 0), 0).a, texelFetch(colortex15, px - ivec2(1, 0), 0).a),
max(texelFetch(colortex15, px + ivec2(0, 1), 0).a, texelFetch(colortex15, px - ivec2(0, 1), 0).a)));
w = mix(w, 0.42, saturate(flake * 1.8) * min(snowStorm * 2.0, 1.0));
}
result = yCoCgToRgb(mix(c, h, w));
result = UNPRESS(result);
#ifdef LONG_EXPOSURE
if (motion < 0.02) result = mix(cur, hist, 0.985);
#endif
}
}
result = max(result, vec3(0.0));
result *= min(1.0, brightest / max(luminance(result), 1e-6));
float was = historyDepth(px);
#if defined LAND_ARRIVES && !defined NO_SKY_WORLD
if (was > 24.0 && depth < SKY_DEPTH && sceneDepth0(px) < SKY_DEPTH && minOf(min(histUv, 1.0 - histUv)) > 0.004) {
float skyZ = min(worldFar() * 1.6, 50000.0), before = 1e9;
ivec2 q = ivec2(histUv * viewSize());
bool coming = texelFetch(colortex5, q, 0).a > 60500.0;
if (!coming) for (int i = 0; i < 5; i++) before = min(before, texelFetch(colortex5, clamp(q + ivec2[5](ivec2(0), ivec2(4, 3), ivec2(-3, 4), ivec2(-4, -3), ivec2(3, -4))[i], ivec2(0), ivec2(viewSize()) - 1), 0).a);
if (before >= skyZ) {
vec3 old = textureLod(colortex5, histUv, 0.0).rgb;
if (!any(isnan(old)) && !any(isinf(old))) {
vec3 a = tmRange(old), b = tmRange(result), c = mix(b, a, exp(-frameTime * 4.5));
if (maxOf(abs(c - b)) > 0.015) { result = tmRangeInv(c); was = 61000.0; }
}
}
}
#endif
sceneOut = vec4(result, texelFetch(colortex0, px, 0).a);
historyOut = vec4(result, was);
#else
sceneOut = vec4(cur, texelFetch(colortex0, px, 0).a);
historyOut = vec4(cur, historyDepth(px));
#endif
}

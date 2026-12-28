#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_DEFERRED1
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform float viewWidth;
uniform float viewHeight;
uniform float far;
uniform int frameCounter;
#define saturate(x) clamp(x, 0.0, 1.0)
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
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
const float SKY_DEPTH = 1.9;
#if defined VOXY
uniform sampler2D vxDepthTexOpaque;
uniform mat4 vxProj;
uniform int vxRenderDistance;
#define farDepth1(p) texelFetch(vxDepthTexOpaque, p, 0).r
#define farProject vxProj
float worldFar() { return max(float(vxRenderDistance) * 16.0, far); }
#else
uniform sampler2D dhDepthTex0;
uniform mat4 dhProjection;
uniform int dhRenderDistance;
#define farDepth1(p) texelFetch(dhDepthTex0, p, 0).r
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
#define sceneDepth1(p) mergeDepth(texelFetch(depthtex1, p, 0).r, farDepth1(p))
#else
const float SKY_DEPTH = 1.0;
float worldFar() { return far; }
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
vec3 viewDirToWorld(vec3 d) { return mat3(gbufferModelViewInverse) * d; }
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
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
float edgeFadeNow(vec3 p) { return worldEdgeFade(p); }
const float CLOUD_SEA = 63.0;
const float PLANET_RADIUS = 6371000.0;
const float CLOUD_BASE_ALT = CLOUD_SEA + (CLOUD_ALTITUDE - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_TOP_ALT = CLOUD_BASE_ALT + CLOUD_THICKNESS * CLOUD_SCALE;
const float CU_TOP = 1.95;
const float CU_TOP_ALT = CLOUD_BASE_ALT + CLOUD_THICKNESS * CLOUD_SCALE * CU_TOP;
const float CLOUD_LOW_BASE_ALT = CLOUD_SEA + (max(CLOUD_ALTITUDE - 75.0, 110.0) - CLOUD_SEA) * CLOUD_SCALE;
#ifdef CLOUD_LOW_LAYER
#define CLOUD_SHELL_BASE CLOUD_LOW_BASE_ALT
#else
#define CLOUD_SHELL_BASE CLOUD_BASE_ALT
#endif
const float CLOUD_LIFT = 520.0;
const float CLOUD_JITTER = 210.0;
#define CLOUD_CAM vec3(cameraPosition.x * CLOUD_SCALE, CLOUD_SEA + (cameraPosition.y - CLOUD_SEA) * CLOUD_SCALE, cameraPosition.z * CLOUD_SCALE)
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
float cloudLayerEntry(vec3 rd) {
vec2 seg = shellSegment(rd, CLOUD_SHELL_BASE, max(CU_TOP_ALT + CLOUD_LIFT * 0.85 + CLOUD_JITTER, 3000.0));
return seg.y > seg.x ? seg.x / CLOUD_SCALE : -1.0;
}
bool cloudsHiddenBy(vec3 rd, float dist) {
float e = cloudLayerEntry(rd);
return e < 0.0 || dist <= e;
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
const float CU_THICK = CLOUD_TOP_ALT - CLOUD_BASE_ALT;
const float CU_LOW_ALT = CLOUD_BASE_ALT;
const float CU_UP_ALT = CLOUD_SEA + (CLOUD_BASE_ALT - CLOUD_SEA) * 1.95;
const float CU_UP_DEEP = CU_THICK * 0.72;
const float CU_UP_ROOF = CU_UP_ALT + CU_UP_DEEP;
ivec2 cloudSubpixel(int frame) {
#if CLOUD_UPSCALE == 1
return ivec2(0);
#elif CLOUD_UPSCALE == 2
int i = (frame + (frame >> 2)) & 3;
return ivec2((i == 1 || i == 2) ? 1 : 0, (i == 1 || i == 3) ? 1 : 0);
#elif CLOUD_UPSCALE == 3
const ivec2 order[9] = ivec2[9](
ivec2(1, 1), ivec2(0, 0), ivec2(2, 2), ivec2(2, 0), ivec2(0, 2), ivec2(1, 0), ivec2(1, 2), ivec2(0, 1), ivec2(2, 1));
return order[frame % 9];
#else
const ivec2 order[16] = ivec2[16](
ivec2(0, 0), ivec2(2, 2), ivec2(2, 0), ivec2(0, 2), ivec2(1, 1), ivec2(3, 3), ivec2(3, 1), ivec2(1, 3),
ivec2(1, 0), ivec2(3, 2), ivec2(3, 0), ivec2(1, 2), ivec2(0, 1), ivec2(2, 3), ivec2(2, 1), ivec2(0, 3));
return order[frame & 15];
#endif
}
#ifndef CLOUD_LEAK
#define CLOUD_LEAK 0.10
#endif
in vec2 vUv;
uniform sampler2D colortex6;
uniform sampler2D colortex7;
uniform sampler2D depthtex1;
/* RENDERTARGETS: 6 */
layout(location = 0) out vec4 cloudOut;
void main() {
cloudOut = vec4(0.0, 0.0, 0.0, 1.0);
#ifdef CLOUDS
ivec2 px = ivec2(gl_FragCoord.xy);
vec3 rd = viewDirToWorld(normalize(screenToView(vUv, 1.0)));
{
float depth = sceneDepth1(px);
float dist = depth < 0.56 ? 0.0 : length(screenToView(vUv, depth));
if (depth < SKY_DEPTH && (rd.y <= 0.0 || edgeFadeNow(rd * dist) <= 0.0) && cloudsHiddenBy(rd, dist)) {
cloudOut = vec4(0.0, 0.0, 0.0, -1.0);
return;
}
}
ivec2 region = ivec2(ceil(viewSize() / float(CLOUD_UPSCALE)));
ivec2 lmax = region - 1;
ivec2 lp = min(px / CLOUD_UPSCALE, lmax);
bool isFresh = (px - lp * CLOUD_UPSCALE) == cloudSubpixel(frameCounter);
vec4 fresh = texelFetch(colortex7, lp, 0);
vec4 mean = vec4(0.0), spread = vec4(0.0);
float cnt = 0.0;
vec2 g = vec2(px - cloudSubpixel(frameCounter)) / float(CLOUD_UPSCALE);
ivec2 g0 = ivec2(floor(g));
vec2 fr = g - vec2(g0);
for (int y = -1; y <= 2; y++) {
for (int x = -1; x <= 2; x++) {
vec4 s = texelFetch(colortex7, clamp(g0 + ivec2(x, y), ivec2(0), lmax), 0);
if (s.a < 0.0) continue;
vec2 d = abs(vec2(x, y) - fr);
float wgt = max(1.0 - d.x / 1.5, 0.0) * max(1.0 - d.y / 1.5, 0.0);
mean += s * wgt;
spread += s * s * wgt;
cnt += wgt;
}
}
bool haveFresh = cnt > 1e-4;
if (haveFresh) {
mean /= cnt;
spread = sqrt(max(spread / cnt - mean * mean, vec4(0.0)));
}
float mid = mix(CLOUD_BASE_ALT, CLOUD_TOP_ALT, 0.3);
vec2 r = shellRoots(rd, mid);
float t = 20000.0;
if (r.y >= r.x) {
float tc = CLOUD_CAM.y < mid ? r.y : r.x;
if (tc > 0.0) t = min(tc, 60000.0);
}
vec3 pw = rd * (t / CLOUD_SCALE) + (cameraPosition - previousCameraPosition);
vec4 pc = gbufferPreviousProjection * vec4((gbufferPreviousModelView * vec4(pw, 1.0)).xyz, 1.0);
vec2 prevUv = pc.xy / pc.w * 0.5 + 0.5;
#ifdef TAA
prevUv += jitterPixels(frameCounter + 15) / viewSize();
#endif
bool haveHist = false;
vec4 hist = vec4(0.0);
if (pc.w > 0.0 && all(greaterThan(prevUv, vec2(0.0))) && all(lessThan(prevUv, vec2(1.0)))) {
vec2 size = viewSize();
ivec2 smax = ivec2(size) - 1;
vec2 hp = prevUv * size - 0.5;
ivec2 ip = ivec2(floor(hp));
vec2 f = hp - vec2(ip);
vec4 acc = vec4(0.0);
float wsum = 0.0;
for (int i = 0; i < 4; i++) {
ivec2 o = ivec2(i & 1, i >> 1);
vec4 s = texelFetch(colortex6, clamp(ip + o, ivec2(0), smax), 0);
float wgt = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
if (s.a >= 0.0 && !any(isnan(s)) && !any(isinf(s))) { acc += s * wgt; wsum += wgt; }
}
if (wsum > 0.3 && stateFetch(STATE_EXPOSURE).b > 1.5) { hist = acc / wsum; haveHist = true; }
}
if (haveHist && haveFresh) {
vec4 room = spread * 1.6 + vec4(0.004);
hist = clamp(hist, mean - room, mean + room);
}
const float OWN = CLOUD_UPSCALE <= 2 ? 0.24 : (CLOUD_UPSCALE == 3 ? 0.38 : 0.50);
const float PULL = 0.12 / float(CLOUD_UPSCALE * CLOUD_UPSCALE);
float among = 1.0 - smoothstep(0.0, 200.0, max(CU_LOW_ALT - CLOUD_CAM.y, CLOUD_CAM.y - CU_UP_ROOF));
vec4 result;
if (isFresh && fresh.a >= 0.0) result = haveHist ? mix(hist, fresh, mix(OWN, max(OWN, 0.62), among)) : fresh;
else if (haveHist) result = haveFresh ? mix(hist, mean, mix(PULL, 0.16, among)) : hist;
else if (haveFresh) result = mean;
else result = vec4(0.0, 0.0, 0.0, 1.0);
cloudOut = vec4(max(result.rgb, vec3(0.0)), saturate(result.a));
#endif
}

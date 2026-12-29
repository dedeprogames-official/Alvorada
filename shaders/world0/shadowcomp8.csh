#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP8
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform float far;
uniform int frameCounter;
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#if defined LABPBR && defined PARALLAX && defined IRIS_FEATURE_CUSTOM_IMAGES
#define WEAR
#endif
#ifdef WEAR
ivec3 wearCell(ivec3 block, int side) { return ivec3(block.x & 127, block.y & 63, (block.z & 127) + 128 * side); }
void wearAxes(int side, out vec3 a, out vec3 b) {
a = side < 2 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
b = side == 2 || side == 3 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
}
uint wearPoseOf(uint e) { return (e >> 25) & 7u; }
void wearSteps(uint e, int side, out ivec3 across, out ivec3 down) {
vec3 a, b;
wearAxes(side, a, b);
uint pose = wearPoseOf(e);
bool turned = (pose & 1u) != 0u;
across = ivec3(turned ? b : a) * ((pose & 2u) != 0u ? -1 : 1);
down = ivec3(turned ? a : b) * ((pose & 4u) != 0u ? -1 : 1);
}
ivec2 wearCorner(uint e) { return ivec2(int(e & 2047u), int((e >> 11) & 2047u)) << 4; }
int wearSize(uint e) { return 16 << int((e >> 22) & 7u); }
bool wearSame(uint e, uint f) { return (e >> 22) == (f >> 22); }
uniform usampler3D wearTex;
uint wearAt(ivec3 block, int side) { return texelFetch(wearTex, wearCell(block, side), 0).r; }
#ifdef WEAR_WRITER
layout(r32ui) uniform writeonly uimage3D wearImg;
#endif
#endif
#if defined RELIEF && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define CARVED
#endif
#ifdef CARVED
const uint CARVE_MAGIC = 0xCA0E0000u;
const int CARVE_DIR = 1024;
const int CARVE_SLOTS = 2048;
const float CARVE_PX = 60.0;
ivec2 carveSlotAt(int slot) { return ivec2(slot & 63, slot >> 6); }
int carveShift(ivec2 atlas) { int m = max(atlas.x, atlas.y); return m > 16384 ? 5 : (m > 8192 ? 4 : (m > 4096 ? 3 : 2)); }
int carveSize(uvec4 s) { return int(s.y & 4095u); }
int carveHand(uvec4 s) { return int((s.y >> 12) & 15u); }
uint carveKnown(uvec4 s) { return (s.y >> 16) & 15u; }
const int CARVE_NONE = 0, CARVE_CUT = 1, CARVE_RUBBLE = 2, CARVE_BRICK = 3, CARVE_WOOD = 4, CARVE_BARK = 5, CARVE_SMOOTH = 6, CARVE_ROUGH = 7, CARVE_LOOSE = 8, CARVE_ORE = 9;
float carveRise(int k) {
const float D[10] = float[10](0.050, 0.030, 0.045, 0.020, 0.012, 0.050, 0.008, 0.060, 0.072, 0.030);
return D[clamp(k, 0, 9)];
}
#ifdef CARVE_ASKER
layout(r32ui) coherent uniform uimage2D carveDirImg;
layout(rgba32ui) coherent uniform uimage2D carveSlotImg;
#endif
#endif
#include "/lib/settings.glsl"
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
#define DEPTHER_ON
#endif
#define DEP_BATCH 2
#define DEP_HEAD 26
#if DEPTHER_MODEL == 16
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_CALM_GRAIN
#define DEP_GROOVES
#define DEP_STRIDE 49152
#define DEP_IN 0
#define DEP_OUT 40960
#elif DEPTHER_MODEL == 13
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_CALM_GRAIN
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#elif DEPTHER_MODEL == 14
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_CALM_GRAIN
#define DEP_STRIDE 49152
#define DEP_IN 0
#define DEP_OUT 40960
#elif DEPTHER_MODEL == 11
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#elif DEPTHER_MODEL == 12
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_STRIDE 49152
#define DEP_IN 0
#define DEP_OUT 40960
#elif DEPTHER_MODEL == 10
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#else
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_CALM_GRAIN
#define DEP_GROOVES
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#endif
#ifdef CARVED
layout(local_size_x = 16, local_size_y = 16) in;
const ivec3 workGroups = ivec3(16, 1, 1);
uniform sampler2D blockAtlas;
uniform sampler2D blockNormals;
#if defined DEPTHER_ON && defined DEPTHER_PACK_METAL
uniform sampler2D blockSpecular;
#endif
layout(rg8) uniform writeonly image2D carveImg;
layout(rgba8) uniform writeonly image2D carveHorImg;
layout(r32ui) uniform uimage2D carveDirImg;
layout(rgba32ui) uniform uimage2D carveSlotImg;
const uint MAGIC = CARVE_MAGIC;
const int G = 16;
shared uint sDeepest;
shared uint sPackMetal;
#ifdef DEPTHER_ON
layout(std430, binding = 0) readonly buffer DepActs { uvec4 depHead[DEP_HEAD]; vec4 depA[]; };
shared int sDepH, sDepHH, sDepL, sDepLL, sDepG, sDepGG, sDepS, sDepSS;
shared int sDepC, sDepCC;
shared uint sMetal;
#endif
shared float sL[256];
shared float sB[256];
shared float sJ[256];
shared float sK[256];
shared float sN[256];
shared vec3 sC[256];
shared float sH[4096];
shared uint sHist[96];
shared uvec3 sBook;
shared uint sTilt, sLow, sHigh, sNearHash, sMine;
shared uint sNear[9];
shared uint sHash, sSum, sSum2, sCoh, sJoint, sRimR, sRimG, sRimB;
int at(ivec2 p) { p = (p + 64) & 15; return p.y * G + p.x; }
float lum(ivec2 p) { return sL[at(p)]; }
float hashAt(ivec2 p, int period, float seed) { p = ivec2(mod(vec2(p), vec2(float(period)))); return fract(sin(dot(vec2(p) + seed * 17.31, vec2(127.1, 311.7))) * 43758.5453); }
float grain(vec2 p, int period, float seed) {
vec2 q = p * (float(period) / 16.0), f = fract(q);
ivec2 i = ivec2(floor(q));
f = f * f * (3.0 - 2.0 * f);
return mix(mix(hashAt(i, period, seed), hashAt(i + ivec2(1, 0), period, seed), f.x), mix(hashAt(i + ivec2(0, 1), period, seed), hashAt(i + ivec2(1, 1), period, seed), f.x), f.y);
}
float row(ivec2 p, ivec2 a, ivec2 s, int d) { p += s * d; return (lum(p) + 0.7 * lum(p + a) + 0.7 * lum(p - a)) / 2.4; }
float line(ivec2 p) {
float best = 0.0;
for (int k = 0; k < 4; k++) {
ivec2 a = k == 0 ? ivec2(1, 0) : (k == 1 ? ivec2(0, 1) : (k == 2 ? ivec2(1, 1) : ivec2(1, -1))), s = ivec2(-a.y, a.x);
best = max(best, min(max(row(p, a, s, 1), row(p, a, s, 2)), max(row(p, a, s, -1), row(p, a, s, -2))) - row(p, a, s, 0));
}
return best;
}
float around(ivec2 p) {
float n = 0.0;
for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) if (x != 0 || y != 0) n += sJ[at(p + ivec2(x, y))];
return n;
}
float soft(vec2 p, int which) {
p -= 0.5;
ivec2 i = ivec2(floor(p));
vec2 f = fract(p);
f = f * f * (3.0 - 2.0 * f);
ivec4 k = ivec4(at(i), at(i + ivec2(1, 0)), at(i + ivec2(0, 1)), at(i + ivec2(1, 1)));
vec4 v = which == 0 ? vec4(sK[k.x], sK[k.y], sK[k.z], sK[k.w]) : vec4(sN[k.x], sN[k.y], sN[k.z], sN[k.w]);
return mix(mix(v.x, v.y, f.x), mix(v.z, v.w, f.x), f.y);
}
int out_(ivec2 p) { p = ivec2(mod(vec2(p - 2), vec2(CARVE_PX))) + 2; return p.y * 64 + p.x; }
const ivec2 LOOK[8] = ivec2[8](ivec2(1, 0), ivec2(1, 1), ivec2(0, 1), ivec2(-1, 1), ivec2(-1, 0), ivec2(-1, -1), ivec2(0, -1), ivec2(1, -1));
const int REACH[14] = int[14](1, 2, 3, 4, 5, 6, 7, 9, 11, 13, 16, 19, 23, 28);
struct Hand { float inner, outer, reach, round_, rag, bump, cut, base, straight, fine; };
Hand handOf(int k) {
if (k == CARVE_CUT) return Hand(0.24, 0.74, 1.10, 0.18, 0.11, 0.07, 1.00, 1.00, 3.0, 1.0);
if (k == CARVE_RUBBLE) return Hand(0.16, 0.90, 2.80, 0.52, 0.20, 0.10, 1.00, 1.00, 2.4, 1.0);
if (k == CARVE_BRICK) return Hand(0.40, 0.76, 0.80, 0.16, 0.08, 0.03, 1.00, 1.00, 3.0, 1.0);
if (k == CARVE_WOOD) return Hand(0.12, 0.52, 0.80, 0.20, 0.03, 0.09, 1.00, 1.00, 4.0, 0.25);
if (k == CARVE_BARK) return Hand(0.14, 0.95, 1.90, 0.44, 0.17, 0.20, 1.00, 1.00, 2.0, 0.9);
if (k == CARVE_SMOOTH) return Hand(0.10, 0.46, 0.70, 0.16, 0.00, 0.02, 1.00, 1.00, 6.0, 0.08);
if (k == CARVE_LOOSE) return Hand(0.20, 1.40, 2.00, 0.10, 0.40, 0.60, 0.14, 0.72, 1.0, 0.6);
return Hand(0.15, 1.35, 2.40, 0.22, 0.42, 0.50, 0.38, 0.86, 1.0, 1.2);
}
vec2 slopeAt(vec2 p, int n, int lod) {
ivec2 d = clamp(ivec2(floor(p)), ivec2(-1), ivec2(1));
uint e = sNear[(d.y + 1) * 3 + d.x + 1];
int m = max(n >> lod, 1);
vec2 v = texelFetch(blockNormals, ((ivec2(int(e & 2047u), int((e >> 11) & 2047u)) << 4) >> lod) + clamp(ivec2((p - vec2(d)) * float(m)), ivec2(0), ivec2(m - 1)), lod).xy * 2.0 - 256.0 / 255.0;
return -v / sqrt(max(1.0 - dot(v, v), 0.08));
}
float heightOf(vec2 p, int n) {
float h = 0.0;
int first = max(findMSB(n) - 6, 0), last = textureQueryLevels(blockNormals) - 1;
for (int l = 0; l < 4; l++) {
float a = float(1 << l) / 64.0, s1 = 1.0 / (8.0 * a * a), s0 = l == 0 ? 0.0 : 4.0 * s1;
ivec2 c = ivec2(floor(p / a));
int lod = min(first + l, last);
for (int y = -6; y <= 6; y++) for (int x = -6; x <= 6; x++) {
vec2 q = (vec2(c + ivec2(x, y)) + 0.5) * a, r = p - q;
float d = dot(r, r), w = exp(-d * s1) - (l == 0 ? 0.0 : exp(-d * s0));
if (w > 0.001) h += dot(r, slopeAt(q, n, lod)) * w * a * a / (d + (l == 0 ? 1.0 / 16384.0 : 1e-9));
}
}
return h / TAU;
}
vec4 halves(float h) { uint v = uint(h * 65535.0 + 0.5); return vec4(float(v >> 8) / 255.0, float(v & 255u) / 255.0, 0.0, 0.0); }
void enter(int li, ivec2 corner, int n, int slot) {
int shift = carveShift(textureSize(blockAtlas, 0));
int wide = min((n >> shift) + 1, CARVE_DIR);
for (int k = li; k < wide * wide; k += 256) {
ivec2 cell = (corner >> shift) + ivec2(k % wide, k / wide);
vec2 mid = (vec2(cell) + 0.5) * float(1 << shift);
if (all(greaterThanEqual(mid, vec2(corner))) && all(lessThan(mid, vec2(corner + n)))) imageStore(carveDirImg, cell, uvec4(uint(slot) + 1u));
}
}
#if defined DEPTHER_ON && defined DEP_GROOVES
float netCm(int base, ivec2 q) { q &= 63; return clamp(1.0 - clamp(depA[base + (q.y * 64 + q.x) * 2].x, -4.0, 4.0), 0.0, 1.0) * 16.0; }
float acrossLine(int base, ivec2 q, ivec2 side) { float c = netCm(base, q); return max(0.0, min(c - netCm(base, q + side), c - netCm(base, q - side))); }
float grooveAt(int base, ivec2 p) {
float best = 0.0;
for (int axis = 0; axis < 2; axis++) {
ivec2 side = axis == 0 ? ivec2(0, 2) : ivec2(2, 0), run = axis == 0 ? ivec2(1, 0) : ivec2(0, 1);
float here = acrossLine(base, p, side);
if (here <= 0.0) continue;
float along = 0.0;
for (int d = -6; d <= 6; d++) along += acrossLine(base, p + run * d, side);
best = max(best, here * smoothstep(0.12, 0.30, along / 13.0));
}
return min(best * 2.5, 2.0);
}
#endif
void main() {
int li = int(gl_LocalInvocationIndex), job = int(gl_WorkGroupID.x);
ivec2 older = ivec2(1 + (frameCounter & 1), CARVE_DIR), newer = ivec2(1 + ((frameCounter + 1) & 1), CARVE_DIR);
if (li == 0) sBook = uvec3(imageLoad(carveDirImg, ivec2(0, CARVE_DIR)).r, imageLoad(carveDirImg, older).r, imageLoad(carveDirImg, ivec2(3, CARVE_DIR)).r);
barrier();
uint total = sBook.x, done = sBook.y, age = sBook.z;
if ((age & 0xFFFF0000u) != MAGIC || total > uint(CARVE_SLOTS)) {
if (li == 0 && job == 0) {
imageStore(carveDirImg, ivec2(3, CARVE_DIR), uvec4(MAGIC | (((age & 0xFFFF0000u) == MAGIC ? age + 1u : 1u) & 0xFFFFu)));
imageStore(carveDirImg, ivec2(0, CARVE_DIR), uvec4(0u));
imageStore(carveDirImg, older, uvec4(0u));
imageStore(carveDirImg, newer, uvec4(0u));
}
return;
}
if (imageLoad(carveDirImg, ivec2(4 + job, CARVE_DIR)).r != age) {
int first = (job * 256 + li) * 256;
for (int k = first; k < first + 256; k++) imageStore(carveDirImg, ivec2(k & 1023, k >> 10), uvec4(0u));
barrier();
if (li == 0) imageStore(carveDirImg, ivec2(4 + job, CARVE_DIR), uvec4(age));
return;
}
#ifdef DEPTHER_ON
uint TAKE = 0u;
for (int t = 0; t < DEP_BATCH; t++) if (depHead[t].w == done + uint(t) + 1u) TAKE = uint(t) + 1u;
#else
const uint TAKE = 16u;
#endif
if (li == 0 && job == 0) imageStore(carveDirImg, newer, uvec4(min(total, done + TAKE)));
int slot = int(done) + job;
bool fresh = slot < int(total);
if (fresh && job >= int(TAKE)) return;
if (!fresh) {
if (done == 0u) return;
slot = int((uint(frameCounter) * 16u + uint(job)) % done);
}
uvec4 s = imageLoad(carveSlotImg, carveSlotAt(slot));
ivec2 corner = ivec2(int(s.x & 65535u), int(s.x >> 16));
int n = carveSize(s), kind = carveHand(s);
if (n < 16) return;
int need = findMSB(n) - 4, lod = min(need, textureQueryLevels(blockAtlas) - 1), many = 1 << (need - lod);
if (li == 0) { sPackMetal = 0u; sTilt = 0u; sLow = 255u; sHigh = 0u; sNearHash = 0u; sMine = 0u; sHash = 0u; sSum = 0u; sSum2 = 0u; sCoh = 0u; sJoint = 0u; sRimR = 0u; sRimG = 0u; sRimB = 0u; }
if (li < 96) sHist[li] = 0u;
barrier();
ivec2 t = ivec2(li & 15, li >> 4);
vec4 c = vec4(0.0);
for (int k = 0; k < many * many; k++) c += texelFetch(blockAtlas, (corner >> lod) + t * many + ivec2(k % many, k / many), lod) / float(many * many);
atomicAdd(sHash, (uint(dot(c, vec4(251.0, 509.0, 1021.0, 127.0))) + 3u) * uint(li * 2 + 1));
float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
if (kind == CARVE_BRICK) l = (maxOf(c.rgb) - minOf(c.rgb)) / max(maxOf(c.rgb), 0.05);
if (c.a < 0.1) l = 0.0;
sL[li] = l;
sC[li] = c.rgb;
atomicAdd(sSum, uint(l * 1023.0));
atomicAdd(sSum2, uint(l * l * 1023.0));
if (t.x == 0 || t.y == 0 || t.x == 15 || t.y == 15) { atomicAdd(sRimR, uint(c.r * 1023.0)); atomicAdd(sRimG, uint(c.g * 1023.0)); atomicAdd(sRimB, uint(c.b * 1023.0)); }
bool maps = textureSize(blockNormals, 0) == textureSize(blockAtlas, 0);
#ifndef LABPBR
maps = false;
#endif
#if defined DEPTHER_ON && defined DEPTHER_PACK_METAL
if (textureSize(blockSpecular, 0) == textureSize(blockAtlas, 0))
for (int k = 0; k < 4; k++) if (texelFetch(blockSpecular, corner + (t * 2 + ivec2(k & 1, k >> 1)) * n / 32 + n / 64, 0).g > 0.849) atomicAdd(sPackMetal, 1u);
#endif
if (maps) for (int k = 0; k < 4; k++) {
vec4 m = texelFetch(blockNormals, corner + (t * 2 + ivec2(k & 1, k >> 1)) * n / 32 + n / 64, 0);
atomicAdd(sTilt, uint(length(m.xy * 2.0 - 256.0 / 255.0) * 255.0));
atomicMin(sLow, uint(m.a * 255.0 + 0.5));
atomicMax(sHigh, uint(m.a * 255.0 + 0.5));
atomicAdd(sHash, (uint(dot(m, vec4(197.0, 389.0, 71.0, 613.0))) + 5u) * uint(li * 8 + k * 2 + 1));
}
if (li < 9) {
uint own = uint(corner.x >> 4) | uint(corner.y >> 4) << 11, e = own;
#ifdef WEAR
uint place = s.z >> 8;
ivec3 block = ivec3(int(place & 127u), int((place >> 7) & 63u), int((place >> 13) & 127u)), across, down;
int side = int((place >> 20) & 7u);
uint w0 = wearAt(block, side);
if (carveKnown(s) > 0u && w0 != 0u && wearCorner(w0) == corner && wearSize(w0) == n) {
wearSteps(w0, side, across, down);
uint w = wearAt(block + across * (li % 3 - 1) + down * (li / 3 - 1), side);
if (wearSame(w, w0)) e = w & 0x3FFFFFu;
if (li == 4) sMine = 1u;
}
#endif
sNear[li] = e;
atomicAdd(sNearHash, (e + 1u) * uint(li * 2 + 1) * 7919u);
}
barrier();
int mode = !maps ? 0 : (sHigh > 1u && sHigh - sLow > 1u ? 1 : (sTilt > 3000u ? 2 : 0));
bool byNet = false;
#if defined DEPTHER_ON && defined PARALLAX
byNet = fresh && job < DEP_BATCH && depHead[job].x == uint(slot) + 1u && depHead[job].y == s.x && depHead[job].z == uint(n)
&& depHead[4 + job].x == uint(slot) + 1u;
#ifdef DEPTHER_HAND16
byNet = byNet && n > 16;
#endif
#ifdef DEPTHER_PACK_METAL
byNet = byNet && !(maps && sPackMetal > 512u);
#endif
if (byNet) mode = 2;
#endif
#ifndef PARALLAX
if (mode == 2) mode = 1;
#endif
barrier();
if (mode == 2 && li == 0) sHigh = 0u;
barrier();
uint hash = (sHash << 16) | (sMine == 1u || fresh ? sNearHash & 0xFFFFu : s.w & 0xFFFFu) | 1u;
if (!fresh && (hash == s.w || (mode != 2 && (hash >> 16) == (s.w >> 16)))) return;
if (!fresh && ((s.y >> 22) & 1u) != 0u && (hash >> 16) == (s.w >> 16)) return;
if (mode != 0) {
if (mode == 2) {
float most = carveRise(kind);
ivec2 to = carveSlotAt(slot) * 64;
if (byNet) {
#ifdef DEPTHER_ON
if (li == 0) { sDepH = 0; sDepHH = 0; sDepL = 0; sDepLL = 0; sDepG = 0; sDepGG = 0; sDepS = 0; sDepSS = 0; sDepC = 0; sDepCC = 0; sDeepest = 255u; sMetal = 0u; }
barrier();
int base = job * DEP_STRIDE + DEP_OUT, paint = job * DEP_STRIDE + DEP_IN;
const float W[5] = float[5](0.0625, 0.25, 0.375, 0.25, 0.0625);
for (int k = li; k < 4096; k += 256) {
ivec2 p = ivec2(k & 63, k >> 6);
float low = 0.0;
for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
ivec2 q = (p + ivec2(x, y)) & 63;
low += W[x + 2] * W[y + 2] * clamp(depA[base + (q.y * 64 + q.x) * 2].x, -4.0, 4.0);
}
float h = clamp(depA[base + k * 2].x, -4.0, 4.0), g = depA[paint + k * 2 + 1].y;
atomicAdd(sDepH, int(h * 4096.0));
if (depA[base + k * 2 + 1].y > 0.5) atomicAdd(sMetal, 1u);
atomicAdd(sDepHH, int(h * h * 4096.0));
atomicAdd(sDepL, int(low * 4096.0));
atomicAdd(sDepLL, int(low * low * 4096.0));
atomicAdd(sDepG, int(g * 4096.0));
atomicAdd(sDepGG, int(g * g * 4096.0));
}
barrier();
memoryBarrierShared();
const float ALL = 4096.0 * 4096.0;
float mh = float(sDepH) / ALL, ml = float(sDepL) / ALL, mg = float(sDepG) / ALL;
float vh = max(float(sDepHH) / ALL - mh * mh, 1e-6), vl = max(float(sDepLL) / ALL - ml * ml, 0.0);
float alike = max(0.6 * sqrt(max(float(sDepGG) / ALL - mg * mg, 0.0)), 0.02);
for (int k = li; k < 4096; k += 256) {
ivec2 p = ivec2(k & 63, k >> 6);
float g = depA[paint + k * 2 + 1].y, sum = 0.0, weights = 0.0;
for (int y = -3; y <= 3; y++) for (int x = -3; x <= 3; x++) {
ivec2 q = (p + ivec2(x, y)) & 63;
int at = q.y * 64 + q.x;
float d = (depA[paint + at * 2 + 1].y - g) / alike, w = exp(-float(x * x + y * y) / 12.5 - 0.5 * d * d);
sum += w * clamp(depA[base + at * 2].x, -4.0, 4.0);
weights += w;
}
#ifdef DEP_ABSOLUTE
sH[k] = mix(sum / weights, clamp(depA[base + k * 2].x, -4.0, 4.0), 0.5);
#else
sH[k] = mix(sum / weights, clamp(depA[base + k * 2].x, -4.0, 4.0), 0.1);
#endif
atomicAdd(sDepS, int(sH[k] * 4096.0));
atomicAdd(sDepSS, int(sH[k] * sH[k] * 4096.0));
#ifdef DEP_ABSOLUTE
float cm = clamp(1.0 - sH[k], 0.0, 1.0) * 16.0;
atomicAdd(sDepC, int(cm * 1024.0 + 0.5));
atomicAdd(sDepCC, int(cm * cm * 64.0 + 0.5));
#endif
}
barrier();
memoryBarrierShared();
float ms = float(sDepS) / ALL, spread = max(sqrt(vh), 0.05);
float noisy = smoothstep(0.5, 0.62, clamp(1.0 - vl / vh, 0.0, 1.0));
float amp = (kind == CARVE_SMOOTH ? 0.15 : 1.0) * smoothstep(0.02, 0.08, sqrt(vh));
float scale = max(sqrt(max(float(sDepSS) / ALL - ms * ms, 0.0)), 0.6 * spread) * (1.0 + 1.2 * noisy);
for (int k = li; k < 4096; k += 256) {
ivec2 p = ivec2(k & 63, k >> 6);
#ifdef DEP_ABSOLUTE
float mc = float(sDepC) / (1024.0 * 4096.0), sdc = sqrt(max(float(sDepCC) / (64.0 * 4096.0) - mc * mc, 0.0));
float reach = 4.0 * sdc;
#if defined DEP_CALM_GRAIN && defined DEPTHER_CALM
float stretched = smoothstep(0.4, 1.8, reach) * pow(clamp(reach / 16.0, 0.0, 1.0), 0.35);
#else
float stretched = clamp((reach - 0.2) / 0.5, 0.0, 1.0) * pow(clamp(reach / 16.0, 0.0, 1.0), 0.35);
#endif
float down = clamp((clamp(1.0 - sH[k], 0.0, 1.0) * 16.0 - (mc - sdc)) / (3.0 * sdc + 0.05), 0.0, 1.0);
float deep = DEPTHER_DEPTH * stretched * down;
#ifdef DEP_GROOVES
deep = max(deep, DEPTHER_DEPTH / 0.09 * grooveAt(base, p) / 100.0);
#endif
#else
float deep = DEPTHER_DEPTH * amp * clamp(0.5 - 0.2 * noisy - 0.35 * (sH[k] - ms) / scale, 0.0, 1.0);
#endif
sH[k] = saturate(1.0 - 4.0 * deep);
imageStore(carveImg, to + p, halves(sH[k]));
atomicMax(sHigh, uint(ceil(sH[k] * 255.0)));
atomicMin(sDeepest, uint(floor(sH[k] * 255.0)));
#ifdef DEP_MATERIALS
vec4 one = depA[base + k * 2], two = depA[base + k * 2 + 1];
imageStore(carveHorImg, to + p + ivec2(0, 2048), vec4(clamp(one.w, 0.0, 1.0) * 0.498 + (two.y > 0.5 && sMetal >= 1024u ? 0.502 : 0.0),
clamp(two.z, 0.0, 1.0), clamp(one.y, -1.0, 1.0) * 0.5 + 0.5, clamp(one.z, -1.0, 1.0) * 0.5 + 0.5));
#endif
}
#endif
} else for (int k = li; k < 4096; k += 256) {
ivec2 p = ivec2(k & 63, k >> 6);
float deep = most * (1.0 - tanh(heightOf((vec2(p) + 0.5) / 64.0, n) / most));
sH[k] = saturate(1.0 - 4.0 * deep);
imageStore(carveImg, to + p, halves(sH[k]));
atomicMax(sHigh, uint(ceil(sH[k] * 255.0)));
}
barrier();
memoryBarrierShared();
for (int k = li; k < 1024; k += 256) {
ivec2 p = ivec2(k & 31, k >> 5);
int i = p.y * 128 + p.x * 2;
imageStore(carveHorImg, to + p, halves(0.25 * (sH[i] + sH[i + 1] + sH[i + 64] + sH[i + 65])));
}
float q = 0.0;
for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) q += sH[(t.y * 4 + y) * 64 + t.x * 4 + x];
imageStore(carveHorImg, to + ivec2(32, 0) + t, halves(q / 16.0));
}
if (fresh) enter(li, corner, n, slot);
memoryBarrierShared();
if (li == 0) imageStore(carveSlotImg, carveSlotAt(slot), uvec4(s.x, (s.y & ~((7u << 20) | (255u << 23))) | uint(mode) << 20 | (byNet ? (1u << 22) | (sDeepest << 23) : 0u), (s.z & ~255u) | clamp(sHigh, 1u, 255u), hash));
return;
}
float mean = float(sSum) / (1023.0 * 256.0), sd = sqrt(max(float(sSum2) / (1023.0 * 256.0) - mean * mean, 0.0));
float b = 0.0, a3 = 0.0;
const float W5[5] = float[5](1.0, 3.0, 5.0, 3.0, 1.0);
for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) b += lum(t + ivec2(x, y)) * W5[x + 2] * W5[y + 2];
b /= 169.0;
for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) a3 += lum(t + ivec2(x, y)) * float((2 - abs(x)) * (2 - abs(y)));
a3 /= 16.0;
float r = l < b + 0.02 ? max(line(t), 0.0) : 0.0;
sB[li] = r;
sK[li] = clamp((a3 - b) / max(sd, 0.03), -1.0, 1.0);
vec3 rim = vec3(float(sRimR), float(sRimG), float(sRimB)) / (1023.0 * 60.0);
sN[li] = kind == CARVE_ORE ? smoothstep(0.17, 0.36, length(c.rgb - rim)) : 0.0;
atomicAdd(sHist[min(int(r * 190.0), 95)], 1u);
barrier();
float top = 0.0, count = 0.0;
for (int k = 95; k >= 0 && count < 31.0; k--) { float q = min(float(sHist[k]), 31.0 - count); top += q * (float(k) + 0.5) / 190.0; count += q; }
float ref = max(top / 31.0, 0.035);
sJ[li] = smoothstep(0.30, 0.75, r / ref);
barrier();
Hand h = handOf(kind);
float j = sJ[li] * smoothstep(0.7, 1.9, around(t));
barrier();
sJ[li] = j;
barrier();
{
float longest = 0.0, level = j;
if (j > 0.05) for (int k = 0; k < 4; k++) {
ivec2 a = k == 0 ? ivec2(1, 0) : (k == 1 ? ivec2(0, 1) : (k == 2 ? ivec2(1, 1) : ivec2(1, -1)));
float cnt = 1.0, sum = j;
for (int g = -1; g <= 1; g += 2) for (int m = 1; m <= 5; m++) { float v = sJ[at(t + a * g * m)]; if (v < 0.22) break; cnt += 1.0; sum += v; }
if (cnt > longest + (k > 1 ? 1.5 : 0.0)) { longest = cnt; level = sum / cnt; }
}
j = mix(j, max(level, 0.0), saturate((longest - 2.0) * 0.5)) * smoothstep(h.straight - 1.6, h.straight + 0.4, longest);
j *= smoothstep(0.22, 0.46, j);
}
barrier();
sJ[li] = j;
barrier();
atomicAdd(sCoh, uint(j * min(around(t), 3.0) * 341.0));
atomicAdd(sJoint, uint(j * 1023.0));
barrier();
float together = float(sCoh) / max(float(sJoint), 1.0);
bool rough = kind == CARVE_ROUGH || kind == CARVE_LOOSE || kind == CARVE_ORE;
float deep = rough ? clamp(sd / 0.055, 0.25, 1.0) : clamp(ref / (0.25 * max(mean, 0.09)), 0.14, 1.0) * clamp((together - 0.20) / 0.4, 0.45, 1.0);
float seed = float((corner.x * 7 + corner.y * 13) & 31);
for (int k = li; k < 4096; k += 256) {
vec2 p = (vec2(float(k & 63), float(k >> 6)) - 1.5) * (16.0 / CARVE_PX), at0 = p;
p += (vec2(grain(p + 32.0, 20, seed), grain(p + 32.0, 20, seed + 7.0)) - 0.5) * 2.0 * h.rag;
float best = 0.0, far = 9.0;
ivec2 i0 = ivec2(floor(p));
for (int y = -4; y <= 3; y++) for (int x = -4; x <= 3; x++) {
ivec2 q = i0 + ivec2(x, y);
float jq = sJ[at(q)];
if (jq < 0.12) continue;
vec2 d0 = p - (vec2(q) + 0.5);
bool alone = around(q) < 0.25;
for (int m = alone ? 0 : 1; m < 5; m++) {
ivec2 a = m == 0 ? ivec2(0) : (m == 1 ? ivec2(1, 0) : (m == 2 ? ivec2(0, 1) : (m == 3 ? ivec2(1, 1) : ivec2(-1, 1))));
float w1 = sJ[at(q + a)];
if (w1 < 0.12) { if (alone || m == 0 || m > 2) continue; }
if (m > 2 && (sJ[at(q + ivec2(a.x, 0))] > 0.4 || sJ[at(q + ivec2(0, a.y))] > 0.4)) continue;
float along = m == 0 || w1 < 0.12 ? 0.0 : clamp(dot(d0, vec2(a)) / float(a.x * a.x + a.y * a.y), 0.0, 1.0), e = length(d0 - vec2(a) * along);
float w = mix(jq, max(w1, 0.12), along);
best = max(best, w * smoothstep(h.outer, h.inner, e));
far = min(far, e + (1.0 - w) * 2.5);
}
float w4 = min(jq, min(sJ[at(q + ivec2(1, 0))], min(sJ[at(q + ivec2(0, 1))], sJ[at(q + ivec2(1, 1))])));
if (w4 > 0.25) {
float e = length(max(abs(d0 - 0.5) - 0.5, 0.0));
best = max(best, w4 * smoothstep(h.outer, h.inner, e));
far = min(far, e + (1.0 - w4) * 2.5);
}
}
best *= h.cut;
float shoulder = 1.0 - h.round_ * sqr(1.0 - saturate(far / h.reach));
float v = h.base * shoulder * (1.0 - best) + 0.09 * best;
v += h.bump * soft(at0 + 16.0, 0) * (1.0 - best) * (rough ? 0.55 : 1.0);
v += ((grain(at0, 30, seed + 3.0) - 0.5) * 0.055 + (grain(at0, 60, seed + 5.0) - 0.5) * 0.035) * h.fine;
if (kind == CARVE_ORE) v = mix(v * 0.72, 0.98, smoothstep(0.25, 0.80, soft(at0 + 16.0, 1)));
sH[k] = saturate(v);
}
barrier();
memoryBarrierShared();
ivec2 place = carveSlotAt(slot) * 64;
for (int k = li; k < 4096; k += 256) {
ivec2 p = ivec2(k & 63, k >> 6);
float open = 0.0;
for (int m = 0; m < 3; m++) {
int d = m == 0 ? 2 : (m == 1 ? 4 : 7);
float q = 0.0;
for (int g = 0; g < 8; g++) { vec2 v = vec2(cos(float(g) * 0.7854), sin(float(g) * 0.7854)) * float(d); q += sH[out_(p + ivec2(floor(v + 0.5)))]; }
open += (sH[k] - q / 8.0) * (m == 0 ? 0.30 : 0.35);
}
imageStore(carveImg, place + p, vec4(sH[k], saturate(0.5 + open * 0.5), 0.0, 0.0));
float hor[8];
for (int g = 0; g < 8; g++) {
float best = 0.0, len = (g & 1) == 1 ? 1.41421356 : 1.0;
for (int m = 0; m < 14; m++) best = max(best, (sH[out_(p + LOOK[g] * REACH[m])] - sH[k]) / (float(REACH[m]) * len));
hor[g] = sqrt(saturate(best));
}
imageStore(carveHorImg, place + p, vec4(hor[0], hor[1], hor[2], hor[3]));
imageStore(carveHorImg, place + p + ivec2(0, 2048), vec4(hor[4], hor[5], hor[6], hor[7]));
}
if (fresh) enter(li, corner, n, slot);
if (li == 0) imageStore(carveSlotImg, carveSlotAt(slot), uvec4(s.x, s.y & ~(3u << 20), (s.z & ~255u) | max(uint(deep * 255.0), 1u), hash));
}
#else
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }
#endif

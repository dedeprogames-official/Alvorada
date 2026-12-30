#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP7_H
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#if DEPTHER_MODEL == 16
#define DEP_S 64
#define DEP_MODE 0
#define DEP_ACT 0
#define DEP_SEP 0
#define DEP_CONCAT 0
#define DEP_DIL 1
#define DEP_KS 1
#define DEP_DEPTH 0
#define DEP_SRC 8192
#define DEP_SRC2 0
#define DEP_DST 40960
#define DEP_STRIDE 49152
#define DEP_IG 4
#define DEP_OG 2
#define DEP_OB 4
#define DEP_NB 1
#define DEP_W 2061780
#define DEP_BIAS 2061844
#define DEP_LAST
#define DEP_PASS
const ivec3 workGroups = ivec3(4, 4, 2);
#elif DEPTHER_MODEL == 13
#define DEP_S 16
#define DEP_MODE 0
#define DEP_ACT 1
#define DEP_SEP 0
#define DEP_CONCAT 0
#define DEP_DIL 1
#define DEP_KS 3
#define DEP_DEPTH 0
#define DEP_SRC 98304
#define DEP_SRC2 0
#define DEP_DST 57344
#define DEP_STRIDE 139264
#define DEP_IG 32
#define DEP_OG 32
#define DEP_OB 4
#define DEP_NB 8
#define DEP_W 1111904
#define DEP_BIAS 1148768
#define DEP_PASS
const ivec3 workGroups = ivec3(1, 1, 16);
#elif DEPTHER_MODEL == 14
#define DEP_S 64
#define DEP_MODE 0
#define DEP_ACT 0
#define DEP_SEP 0
#define DEP_CONCAT 0
#define DEP_DIL 1
#define DEP_KS 1
#define DEP_DEPTH 0
#define DEP_SRC 8192
#define DEP_SRC2 0
#define DEP_DST 40960
#define DEP_STRIDE 49152
#define DEP_IG 4
#define DEP_OG 2
#define DEP_OB 4
#define DEP_NB 1
#define DEP_W 1546136
#define DEP_BIAS 1546200
#define DEP_LAST
#define DEP_PASS
const ivec3 workGroups = ivec3(4, 4, 2);
#elif DEPTHER_MODEL == 11
#define DEP_S 16
#define DEP_MODE 0
#define DEP_ACT 1
#define DEP_SEP 0
#define DEP_CONCAT 0
#define DEP_DIL 1
#define DEP_KS 3
#define DEP_DEPTH 0
#define DEP_SRC 98304
#define DEP_SRC2 0
#define DEP_DST 57344
#define DEP_STRIDE 139264
#define DEP_IG 32
#define DEP_OG 32
#define DEP_OB 4
#define DEP_NB 8
#define DEP_W 596260
#define DEP_BIAS 633124
#define DEP_PASS
const ivec3 workGroups = ivec3(1, 1, 16);
#elif DEPTHER_MODEL == 12
#define DEP_S 64
#define DEP_MODE 0
#define DEP_ACT 0
#define DEP_SEP 0
#define DEP_CONCAT 0
#define DEP_DIL 1
#define DEP_KS 1
#define DEP_DEPTH 0
#define DEP_SRC 8192
#define DEP_SRC2 0
#define DEP_DST 40960
#define DEP_STRIDE 49152
#define DEP_IG 4
#define DEP_OG 2
#define DEP_OB 4
#define DEP_NB 1
#define DEP_W 1030492
#define DEP_BIAS 1030556
#define DEP_LAST
#define DEP_PASS
const ivec3 workGroups = ivec3(4, 4, 2);
#elif DEPTHER_MODEL == 10
#define DEP_S 16
#define DEP_MODE 0
#define DEP_ACT 1
#define DEP_SEP 0
#define DEP_CONCAT 0
#define DEP_DIL 1
#define DEP_KS 3
#define DEP_DEPTH 0
#define DEP_SRC 98304
#define DEP_SRC2 0
#define DEP_DST 57344
#define DEP_STRIDE 139264
#define DEP_IG 32
#define DEP_OG 32
#define DEP_OB 4
#define DEP_NB 8
#define DEP_W 81344
#define DEP_BIAS 118208
#define DEP_PASS
const ivec3 workGroups = ivec3(1, 1, 16);
#else
#define DEP_S 16
#define DEP_MODE 0
#define DEP_ACT 1
#define DEP_SEP 0
#define DEP_CONCAT 0
#define DEP_DIL 1
#define DEP_KS 3
#define DEP_DEPTH 0
#define DEP_SRC 98304
#define DEP_SRC2 0
#define DEP_DST 57344
#define DEP_STRIDE 139264
#define DEP_IG 32
#define DEP_OG 32
#define DEP_OB 4
#define DEP_NB 8
#define DEP_W 1627548
#define DEP_BIAS 1664412
#define DEP_PASS
const ivec3 workGroups = ivec3(1, 1, 16);
#endif
#ifdef DEP_PASS
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#include "/lib/settings.glsl"
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
#define DEPTHER_ON
#endif
#define DEP_HEAD 26
#if DEPTHER_MODEL == 16
#define DEP_STRIDE 49152
#elif DEPTHER_MODEL == 13
#define DEP_STRIDE 139264
#elif DEPTHER_MODEL == 14
#define DEP_STRIDE 49152
#elif DEPTHER_MODEL == 11
#define DEP_STRIDE 139264
#elif DEPTHER_MODEL == 12
#define DEP_STRIDE 49152
#elif DEPTHER_MODEL == 10
#define DEP_STRIDE 139264
#else
#define DEP_STRIDE 139264
#endif
#ifdef DEPTHER_ON
#define DEP_WEIGHTS_TEXTURE
#ifdef DEP_NOUNROLL
#pragma optionNV(unroll none)
#endif
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
#ifdef DEP_HEAD
layout(std430, binding = 0) buffer DepActs { uvec4 depHead[DEP_HEAD]; vec4 depA[]; };
#else
layout(std430, binding = 0) buffer DepActs { vec4 depA[]; };
#endif
#ifdef DEP_WEIGHTS_TEXTURE
uniform sampler2D depWeights;
vec4 wq(int q) { return texelFetch(depWeights, ivec2(q & 1023, q >> 10), 0); }
#else
layout(std430, binding = 1) readonly buffer DepWeights { vec4 depW[]; };
vec4 wq(int q) { return depW[q]; }
#endif
void main() {
const int S = DEP_S;
#if DEP_SEP
ivec2 p = ivec2(gl_GlobalInvocationID.xy);
if (p.x >= S || p.y >= S) return;
#ifdef DEP_HEAD
if (depHead[gl_GlobalInvocationID.z].x == 0u) return;
#endif
int base = int(gl_GlobalInvocationID.z) * DEP_STRIDE;
int here = p.y * S + p.x;
vec4 acc[DEP_OG];
for (int o = 0; o < DEP_OG; o++) acc[o] = wq(DEP_BIAS + o);
vec4 d[DEP_IG];
for (int i = 0; i < DEP_IG; i++) d[i] = vec4(0.0);
int k = 0;
for (int dy = -1; dy <= 1; dy++)
for (int dx = -1; dx <= 1; dx++, k++) {
ivec2 q = (p + ivec2(dx, dy) * DEP_DIL) & (S - 1);
int at = base + DEP_SRC + (q.y * S + q.x) * DEP_IG;
for (int i = 0; i < DEP_IG; i++) d[i] += wq(DEP_DEPTH + k * DEP_IG + i) * depA[at + i];
}
for (int i = 0; i < DEP_IG; i++)
for (int o = 0; o < DEP_OG; o++) {
int w = DEP_W + (o * DEP_IG + i) * 4;
acc[o] += mat4(wq(w), wq(w + 1), wq(w + 2), wq(w + 3)) * d[i];
}
for (int o = 0; o < DEP_OG; o++)
depA[base + DEP_DST + here * DEP_OG + o] = depA[base + DEP_SRC + here * DEP_IG + o] + max(acc[o], 0.1 * acc[o]);
#if defined DEP_LAST && defined DEP_HEAD
if (p == ivec2(0)) depHead[4u + gl_GlobalInvocationID.z].x = depHead[gl_GlobalInvocationID.z].x;
#endif
#else
const int R = DEP_KS / 2;
#if DEP_MODE == 1
const int STEP = 2;
#else
const int STEP = 1;
#endif
const int PW = STEP + 2 * R + 1;
ivec2 p0 = ivec2(gl_GlobalInvocationID.xy) * 2;
if (p0.x >= S || p0.y >= S) return;
int z = int(gl_GlobalInvocationID.z);
#ifdef DEP_HEAD
if (depHead[z / DEP_NB].x == 0u) return;
#endif
int base = (z / DEP_NB) * DEP_STRIDE;
int o0 = (z % DEP_NB) * DEP_OB;
int at[PW * PW];
for (int y = 0; y < PW; y++)
for (int x = 0; x < PW; x++) {
ivec2 c = STEP * p0 + ivec2(x, y) - R;
#if DEP_MODE == 1
ivec2 q = c & (2 * S - 1);
at[y * PW + x] = q.y * 2 * S + q.x;
#elif DEP_MODE == 2
ivec2 q = (c & (S - 1)) >> 1;
at[y * PW + x] = q.y * (S / 2) + q.x;
#else
ivec2 q = c & (S - 1);
at[y * PW + x] = q.y * S + q.x;
#endif
}
vec4 acc[4 * DEP_OB];
for (int o = 0; o < DEP_OB; o++) {
vec4 b = wq(DEP_BIAS + o0 + o);
acc[4 * o] = b; acc[4 * o + 1] = b; acc[4 * o + 2] = b; acc[4 * o + 3] = b;
}
for (int i = 0; i < DEP_IG; i++) {
vec4 patchIn[PW * PW];
for (int n = 0; n < PW * PW; n++) {
#if DEP_CONCAT
patchIn[n] = i < DEP_IG / 2 ? depA[base + DEP_SRC + at[n] * (DEP_IG / 2) + i]
: depA[base + DEP_SRC2 + at[n] * (DEP_IG / 2) + i - DEP_IG / 2];
#else
patchIn[n] = depA[base + DEP_SRC + at[n] * DEP_IG + i];
#endif
}
int k = 0;
for (int dy = 0; dy <= 2 * R; dy++)
for (int dx = 0; dx <= 2 * R; dx++, k++) {
int n = dy * PW + dx;
vec4 v00 = patchIn[n], v10 = patchIn[n + STEP], v01 = patchIn[n + STEP * PW], v11 = patchIn[n + STEP * PW + STEP];
for (int o = 0; o < DEP_OB; o++) {
int w = DEP_W + (((o0 + o) * DEP_KS * DEP_KS + k) * DEP_IG + i) * 4;
mat4 m = mat4(wq(w), wq(w + 1), wq(w + 2), wq(w + 3));
acc[4 * o] += m * v00;
acc[4 * o + 1] += m * v10;
acc[4 * o + 2] += m * v01;
acc[4 * o + 3] += m * v11;
}
}
}
for (int o = 0; o < DEP_OB; o++) {
if (o0 + o >= DEP_OG) break;
for (int n = 0; n < 4; n++) {
vec4 v = acc[4 * o + n];
#if DEP_ACT
v = max(v, 0.1 * v);
#endif
depA[base + DEP_DST + ((p0.y + (n >> 1)) * S + p0.x + (n & 1)) * DEP_OG + o0 + o] = v;
}
}
#if defined DEP_LAST && defined DEP_HEAD
if (p0 == ivec2(0) && o0 == 0) depHead[4 + z / DEP_NB].x = depHead[z / DEP_NB].x;
#endif
#endif
}
#else
layout(local_size_x = 1) in;
void main() { }
#endif
#else
layout(local_size_x = 1) in;
void main() { }
#endif

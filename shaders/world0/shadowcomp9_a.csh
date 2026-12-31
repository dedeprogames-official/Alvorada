#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP9_A
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
const ivec3 workGroups = ivec3(8, 8, 2);
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform int frameCounter;
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#if defined RELIEF && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define CARVED
#endif
#ifdef CARVED
const uint CARVE_MAGIC = 0xCA0E0000u;
const int CARVE_DIR = 1024;
const int CARVE_SLOTS = 2048;
ivec2 carveSlotAt(int slot) { return ivec2(slot & 63, slot >> 6); }
int carveSize(uvec4 s) { return int(s.y & 4095u); }
#ifdef CARVE_ASKER
layout(r32ui) coherent uniform uimage2D carveDirImg;
layout(rgba32ui) coherent uniform uimage2D carveSlotImg;
#endif
#endif
#include "/lib/settings.glsl"
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
#define DEPTHER_ON
#endif
#define DEP_HEAD 26
#if DEPTHER_MODEL == 16
#define DEP_STRIDE 49152
#define DEP_IN 0
#elif DEPTHER_MODEL == 13
#define DEP_STRIDE 139264
#define DEP_IN 0
#elif DEPTHER_MODEL == 14
#define DEP_STRIDE 49152
#define DEP_IN 0
#elif DEPTHER_MODEL == 11
#define DEP_STRIDE 139264
#define DEP_IN 0
#elif DEPTHER_MODEL == 12
#define DEP_STRIDE 49152
#define DEP_IN 0
#elif DEPTHER_MODEL == 10
#define DEP_STRIDE 139264
#define DEP_IN 0
#else
#define DEP_STRIDE 139264
#define DEP_IN 0
#endif
#if defined CARVED && defined DEPTHER_ON
layout(local_size_x = 8, local_size_y = 8) in;
uniform sampler2D blockAtlas;
layout(r32ui) uniform readonly uimage2D carveDirImg;
layout(rgba32ui) uniform readonly uimage2D carveSlotImg;
layout(std430, binding = 0) buffer DepActs { uvec4 depHead[DEP_HEAD]; vec4 depA[]; };
vec3 at64(ivec2 corner, int n, ivec2 p) {
if (n < 64 || (n & (n - 1)) != 0) return texelFetch(blockAtlas, corner + p * n / 64, 0).rgb;
int need = findMSB(n) - 6, lod = min(need, textureQueryLevels(blockAtlas) - 1), many = 1 << (need - lod);
vec3 sum = vec3(0.0);
for (int k = 0; k < many * many; k++) sum += texelFetch(blockAtlas, (corner >> lod) + p * many + ivec2(k % many, k / many), lod).rgb;
return sum / float(many * many);
}
void main() {
int t = int(gl_WorkGroupID.z);
ivec2 p = ivec2(gl_GlobalInvocationID.xy);
uint total = imageLoad(carveDirImg, ivec2(0, CARVE_DIR)).r;
uint age = imageLoad(carveDirImg, ivec2(3, CARVE_DIR)).r;
uint done = imageLoad(carveDirImg, ivec2(1 + ((frameCounter + 1) & 1), CARVE_DIR)).r;
bool open_ = (age & 0xFFFF0000u) == CARVE_MAGIC && total <= uint(CARVE_SLOTS) && imageLoad(carveDirImg, ivec2(4 + t, CARVE_DIR)).r == age;
int slot = int(done) + t;
uvec4 s = uvec4(0u);
if (open_ && slot < int(total)) s = imageLoad(carveSlotImg, carveSlotAt(slot));
int n = carveSize(s);
bool work = n >= 16;
#ifdef DEPTHER_HAND16
work = n > 16;
#endif
if (gl_LocalInvocationIndex == 0u && gl_WorkGroupID.xy == uvec2(0u))
depHead[t] = uvec4(work ? uint(slot) + 1u : 0u, s.x, uint(n), open_ && slot < int(total) ? uint(slot) + 1u : 0u);
if (gl_LocalInvocationIndex == 0u && gl_WorkGroupID.xy == uvec2(0u)) depHead[4 + t] = uvec4(0u);
if (!work) return;
ivec2 corner = ivec2(int(s.x & 65535u), int(s.x >> 16));
vec3 rgb = at64(corner, n, p);
const float W[5] = float[5](0.0625, 0.25, 0.375, 0.25, 0.0625);
float bright = 0.0;
for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) bright += W[x + 2] * W[y + 2] * dot(at64(corner, n, (p + ivec2(x, y)) & 63), vec3(0.299, 0.587, 0.114));
int at = t * DEP_STRIDE + DEP_IN + (p.y * 64 + p.x) * 2;
depA[at] = vec4(rgb, 1.0);
depA[at + 1] = vec4(clamp(log2(float(n) / 64.0), -2.0, 1.0), bright, 0.0, 0.0);
}
#else
layout(local_size_x = 1) in;
void main() { }
#endif

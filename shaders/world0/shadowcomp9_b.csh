#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP9_B
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
const ivec3 workGroups = ivec3(1, 1, 1);
#include "/lib/settings.glsl"
#include "/lib/settings.glsl"
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
#define DEPTHER_ON
#endif
#define DEP_BATCH 2
#define DEP_HEAD 26
#ifdef DEPTHER_ON
layout(local_size_x = 1) in;
layout(std430, binding = 0) buffer DepActs { uvec4 depHead[DEP_HEAD]; vec4 depA[]; };
void main() {
uvec3 k = uvec3(0u);
for (int t = 0; t < DEP_BATCH; t++) if (depHead[t].x != 0u) k = uvec3(1u);
#if DEPTHER_MODEL == 16
depHead[8] = uvec4(k * uvec3(4, 4, 2), 0u);
depHead[9] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[10] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[11] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[12] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[13] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[14] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[15] = uvec4(k * uvec3(4, 4, 2), 0u);
depHead[16] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[17] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[18] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[19] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[20] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[21] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[22] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[23] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[24] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[25] = uvec4(k * uvec3(0, 0, 0), 0u);
#elif DEPTHER_MODEL == 13
depHead[8] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[9] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[10] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[11] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[12] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[13] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[14] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[15] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[16] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[17] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[18] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[19] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[20] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[21] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[22] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[23] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[24] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[25] = uvec4(k * uvec3(4, 4, 2), 0u);
#elif DEPTHER_MODEL == 14
depHead[8] = uvec4(k * uvec3(4, 4, 2), 0u);
depHead[9] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[10] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[11] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[12] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[13] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[14] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[15] = uvec4(k * uvec3(4, 4, 2), 0u);
depHead[16] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[17] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[18] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[19] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[20] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[21] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[22] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[23] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[24] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[25] = uvec4(k * uvec3(0, 0, 0), 0u);
#elif DEPTHER_MODEL == 11
depHead[8] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[9] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[10] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[11] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[12] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[13] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[14] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[15] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[16] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[17] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[18] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[19] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[20] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[21] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[22] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[23] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[24] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[25] = uvec4(k * uvec3(4, 4, 2), 0u);
#elif DEPTHER_MODEL == 12
depHead[8] = uvec4(k * uvec3(4, 4, 2), 0u);
depHead[9] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[10] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[11] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[12] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[13] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[14] = uvec4(k * uvec3(8, 8, 2), 0u);
depHead[15] = uvec4(k * uvec3(4, 4, 2), 0u);
depHead[16] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[17] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[18] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[19] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[20] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[21] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[22] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[23] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[24] = uvec4(k * uvec3(0, 0, 0), 0u);
depHead[25] = uvec4(k * uvec3(0, 0, 0), 0u);
#elif DEPTHER_MODEL == 10
depHead[8] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[9] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[10] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[11] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[12] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[13] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[14] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[15] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[16] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[17] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[18] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[19] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[20] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[21] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[22] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[23] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[24] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[25] = uvec4(k * uvec3(4, 4, 2), 0u);
#else
depHead[8] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[9] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[10] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[11] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[12] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[13] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[14] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[15] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[16] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[17] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[18] = uvec4(k * uvec3(1, 1, 24), 0u);
depHead[19] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[20] = uvec4(k * uvec3(1, 1, 16), 0u);
depHead[21] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[22] = uvec4(k * uvec3(2, 2, 8), 0u);
depHead[23] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[24] = uvec4(k * uvec3(4, 4, 4), 0u);
depHead[25] = uvec4(k * uvec3(4, 4, 2), 0u);
#endif
}
#else
layout(local_size_x = 1) in;
void main() { }
#endif

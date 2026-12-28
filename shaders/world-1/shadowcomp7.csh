#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP7
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform vec3 cameraPosition;
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
const float NETHER_LAVA_Y = 31.9;
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
#if defined VOXEL_LIGHT && defined WORLD_NETHER
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(24, 24, 1);
uniform usampler3D voxelTex;
layout(rgba16f) uniform writeonly image2D lavaImg;
void main() {
ivec2 c = ivec2(gl_GlobalInvocationID.xy);
float y0 = floor(cameraPosition.y) - float(VOX_SIZE.y / 2);
int sea = int(floor(NETHER_LAVA_Y - y0));
float roof = 999.0, open = 1.0;
if (sea >= 0 && sea < VOX_SIZE.y && voxelKind(texelFetch(voxelTex, ivec3(c.x, sea, c.y), 0).r) == VOX_SOLID) {
roof = y0 + float(sea);
open = 0.0;
} else {
for (int j = max(sea + 1, 0); j < VOX_SIZE.y; j++) {
if (voxelKind(texelFetch(voxelTex, ivec3(c.x, j, c.y), 0).r) == VOX_SOLID) { roof = y0 + float(j); break; }
}
}
imageStore(lavaImg, c, vec4(roof, open, 0.0, 1.0));
}
#else
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }
#endif

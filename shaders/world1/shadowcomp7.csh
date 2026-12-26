#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP7
#define WORLD_END
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }

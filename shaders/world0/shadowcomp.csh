#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform ivec3 cameraPositionInt;
uniform ivec3 previousCameraPositionInt;
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
const uint VOX_TINT = 2u;
const uint VOX_SOLID = 4u;
const uint VOX_LIGHT = 8u;
uint voxelKind(uint v) { return v >> 28; }
float voxelLevel(uint v) { return float((v >> 24) & 15u) / 15.0; }
vec3 voxelColor(uint v) { return vec3(float((v >> 12) & 63u), float((v >> 6) & 63u), float(v & 63u)) / 63.0; }
bool voxelIsLeaf(uint v) { return (v >> 24) == ((VOX_TINT << 4) | 15u); }
vec3 voxelTint(uint v) { return voxelIsLeaf(v) ? 0.56 + 0.20 * voxelColor(v) : voxelColor(v); }
#ifdef VOXEL_LIGHT
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(24, 12, 24);
uniform usampler3D voxelTex;
uniform sampler3D floodTexA;
layout(rgba16f) uniform writeonly image3D floodImgB;
#define FLOOD_SRC floodTexA
#define FLOOD_DST floodImgB
vec3 previousLight(ivec3 p) {
if (any(lessThan(p, ivec3(0))) || any(greaterThanEqual(p, VOX_SIZE))) return vec3(0.0);
return texelFetch(FLOOD_SRC, p, 0).rgb;
}
void main() {
ivec3 p = ivec3(gl_GlobalInvocationID);
uint v = texelFetch(voxelTex, p, 0).r;
uint kind = voxelKind(v);
vec3 L = vec3(0.0);
if (kind != VOX_SOLID) {
ivec3 q = p + (cameraPositionInt - previousCameraPositionInt);
L = previousLight(q + ivec3(1, 0, 0)) + previousLight(q - ivec3(1, 0, 0))
+ previousLight(q + ivec3(0, 1, 0)) + previousLight(q - ivec3(0, 1, 0))
+ previousLight(q + ivec3(0, 0, 1)) + previousLight(q - ivec3(0, 0, 1));
L *= 0.9965 / 6.0;
if (kind == VOX_TINT) L *= voxelTint(v);
if (kind == VOX_LIGHT) {
float e = voxelLevel(v);
L = max(L, voxelColor(v) * e * e * smoothstep(0.25, 0.95, e));
}
if (any(isnan(L)) || any(isinf(L))) L = vec3(0.0);
}
imageStore(FLOOD_DST, p, vec4(L, 1.0));
}
#else
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }
#endif

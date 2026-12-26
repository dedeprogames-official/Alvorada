#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP7
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform vec3 previousCameraPosition;
uniform float frameTime;
uniform int frameCounter;
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
const uint VOX_TINT = 2u;
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
bool voxelIsLeaf(uint v) { return (v >> 24) == ((VOX_TINT << 4) | 15u); }
#if defined VOXEL_LIGHT && defined WORLD_OVERWORLD
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(3, 3, 1);
uniform usampler3D voxelTex;
layout(rg16f) uniform image2D lavaImg;
void main() {
ivec2 c = ivec2(gl_GlobalInvocationID.xy);
float y0 = float(cameraPositionInt.y - VOX_SIZE.y / 2);
if (c == ivec2(0)) {
float sum = 0.0, n = 0.0;
for (int i = 1; i < 576; i++) {
vec2 h = imageLoad(lavaImg, ivec2(i % 24, i / 24)).rg;
if (h.g > 0.5) { sum += exp(clamp((cameraPosition.y - h.r) / 4.0, -40.0, 40.0)); n += 1.0; }
}
vec4 was = imageLoad(lavaImg, ivec2(0));
bool had = was.g > 0.5 && abs(was.r) < 4096.0 && frameCounter > 8 && length(cameraPosition - previousCameraPosition) < 60.0;
float now = n > 50.0 ? cameraPosition.y - 4.0 * log(sum / n) : (had ? was.r : max(cameraPosition.y - 14.0, 63.0));
imageStore(lavaImg, c, vec4(had ? mix(was.r, now, 1.0 - exp(-min(frameTime, 0.1) * 0.7)) : now, n > 50.0 || had ? 1.0 : 0.0, 0.0, 1.0));
return;
}
if (((c.x + c.y + frameCounter) & 3) != 0 && frameCounter > 8) return;
float top = 0.0, known = 0.0;
for (int j = VOX_SIZE.y - 1; j >= 0; j--) {
uint q = texelFetch(voxelTex, ivec3(c.x * 8 + 4, j, c.y * 8 + 4), 0).r;
if (voxelKind(q) == VOX_SOLID || (voxelKind(q) == VOX_TINT && !voxelIsLeaf(q))) { top = y0 + float(j) + 1.0; known = 1.0; break; }
}
imageStore(lavaImg, c, vec4(top, known, 0.0, 1.0));
}
#else
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }
#endif

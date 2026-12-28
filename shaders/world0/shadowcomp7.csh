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
const ivec3 workGroups = ivec3(24, 24, 1);
uniform usampler3D voxelTex;
layout(rgba16f) uniform image2D lavaImg;
bool stops(uint q) { return voxelKind(q) == VOX_SOLID || (voxelKind(q) == VOX_TINT && !voxelIsLeaf(q)); }
void main() {
ivec2 c = ivec2(gl_GlobalInvocationID.xy);
float y0 = float(cameraPositionInt.y - VOX_SIZE.y / 2);
vec4 r = imageLoad(lavaImg, c);
float went = length(cameraPosition - previousCameraPosition);
bool stayed = frameCounter > 8 && went < 60.0;
if (((c.x + c.y + frameCounter) & 3) == 0 || !stayed || went > 3.5) {
ivec2 m = (c - cameraPositionInt.xz + VOX_SIZE.xz / 2 + 30720000) % VOX_SIZE.xz;
r.ba = vec2(0.0);
for (int j = VOX_SIZE.y - 1; j >= 0; j--)
if (stops(texelFetch(voxelTex, ivec3(m.x, j, m.y), 0).r)) { r.ba = vec2(y0 + float(j) + 1.0, 1.0); break; }
} else if (c != ivec2(0)) return;
if (c == ivec2(0)) {
float sum = 0.0, n = 0.0;
for (int i = 1; i < 576; i++) {
vec2 h = imageLoad(lavaImg, ivec2(i % 24, i / 24)).rg;
if (h.g > 0.5) { sum += exp(clamp((cameraPosition.y - h.r) / 4.0, -40.0, 40.0)); n += 1.0; }
}
vec4 was = imageLoad(lavaImg, ivec2(0));
bool had = was.g > 0.5 && abs(was.r) < 4096.0 && stayed;
float now = n > 50.0 ? cameraPosition.y - 4.0 * log(sum / n) : (had ? was.r : max(cameraPosition.y - 14.0, 63.0));
r.rg = vec2(had ? mix(was.r, now, 1.0 - exp(-min(frameTime, 0.1) * 0.7)) : now, n > 50.0 || had ? 1.0 : 0.0);
} else if (max(c.x, c.y) < 24) {
r.rg = vec2(0.0);
for (int j = VOX_SIZE.y - 1; j >= 0; j--)
if (stops(texelFetch(voxelTex, ivec3(c.x * 8 + 4, j, c.y * 8 + 4), 0).r)) { r.rg = vec2(y0 + float(j) + 1.0, 1.0); break; }
}
imageStore(lavaImg, c, r);
}
#else
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }
#endif

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_SHADOW_ENTITIES
#define WORLD_OVERWORLD
#define SHADOW_BODIES
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
uniform int frameCounter;
#define saturate(x) clamp(x, 0.0, 1.0)
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
vec3 srgbToLinear(vec3 c) {
return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
const int shadowMapResolution = 3072; // [1024 1536 2048 3072 4096 6144 8192]
const float shadowDistance = 192.0; // [96.0 128.0 160.0 192.0 224.0 256.0 320.0 384.0 512.0]
const float shadowDistanceRenderMul = 1.0;
const float shadowIntervalSize = 2.0;
const bool shadowHardwareFiltering = true;
const float sunPathRotation = SUN_PATH_ROTATION;
const float ambientOcclusionLevel = 1.0;
const float eyeBrightnessHalflife = 4.0;
const float wetnessHalflife = 160.0;
const float drynessHalflife = 400.0;
const float centerDepthHalflife = 1.2;
#if defined WATER_RIPPLES && defined IRIS_FEATURE_CUSTOM_IMAGES && !defined WORLD_NETHER
#define RIPPLES_ON
#endif
const int RIPPLE_N = 1024;
const int RIPPLE_MASK = RIPPLE_N - 1;
const float RIPPLE_CELLS = 8.0;
const float RIPPLE_REACH = float(RIPPLE_N / 2) / RIPPLE_CELLS - 3.0;
ivec2 rippleCell(vec2 playerXZ) {
return cameraPositionInt.xz * int(RIPPLE_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * RIPPLE_CELLS));
}
#ifdef RIPPLES_ON
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
void rippleReportBody(vec3 p, bool boat) {
if (max(abs(p.x), abs(p.z)) > RIPPLE_REACH) return;
ivec2 c = rippleCell(p.xz) & RIPPLE_MASK;
vec2 lv = imageLoad(waterLevelImg, c).rg;
float now = float(frameCounter);
if (abs(now - lv.g) > 600.0) return;
float depth = lv.r - (p.y + cameraPosition.y);
if (depth < -1.2 || depth > 0.40) return;
vec2 m = imageLoad(waterMarkImg, c).rg;
if (depth > -0.02) m.r = now + (boat ? 0.25 : 0.0); else m.g = now;
imageStore(waterMarkImg, c, vec4(m, 0.0, 0.0));
}
#endif
#if defined IRIS_FEATURE_CUSTOM_IMAGES && defined WORLD_OVERWORLD && (defined ROUND_CROWNS || defined SOFT_LAND || defined LEAVES_3D)
#define SHAPES
#endif
#if defined SHAPES && defined SHAPE_WRITER
layout(r16ui) uniform writeonly uimage3D shapeImg;
#endif
#if defined WORLD_OVERWORLD && defined GRASS_REACTS && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define GRASS_LIVING
#endif
const int GRASS_N = 512;
const int GRASS_MASK = GRASS_N - 1;
const float GRASS_CELLS = 10.0;
const float GRASS_REACH = float(GRASS_N / 2) / GRASS_CELLS - 2.0;
ivec2 grassCell(vec2 playerXZ) {
return cameraPositionInt.xz * int(GRASS_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * GRASS_CELLS));
}
#ifdef GRASS_LIVING
layout(r32ui) uniform uimage2D bodyImg;
void grassReportBody(vec3 p) {
if (max(abs(p.x), abs(p.z)) > GRASS_REACH || abs(p.y) > 90.0) return;
imageAtomicMax(bodyImg, grassCell(p.xz) & GRASS_MASK, uint(65535.0 - (p.y + cameraPositionFract.y + 100.0) * 256.0));
}
#endif
in vec2 vUv;
in vec3 vColor;
in vec3 vPlayerPos;
flat in int vMaterial;
uniform sampler2D gtexture;
uniform int entityId;
/* RENDERTARGETS: 0,1 */
layout(location = 0) out vec4 shadowColor0;
layout(location = 1) out vec4 shadowColor1;
void main() {
vec4 tex = texture(gtexture, vUv);
if (tex.a < 0.1) discard;
#if defined SHADOW_BODIES && defined GRASS_LIVING
grassReportBody(vPlayerPos);
#endif
#ifdef RIPPLES_ON
rippleReportBody(vPlayerPos, entityId == 20002);
#endif
{
vec3 lin = srgbToLinear(tex.rgb * vColor);
vec3 pigment = lin / max(maxOf(lin), 0.05);
vec3 T = mix(vec3(1.0), pigment * pigment, saturate(tex.a * 1.35)) * (1.0 - 0.35 * tex.a);
shadowColor0 = vec4(T, 1.0);
shadowColor1 = vec4(0.0, 0.0, 0.0, 1.0);
}
}

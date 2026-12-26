#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define DH_TERRAIN
#define PROGRAM_DH_TERRAIN
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform float viewWidth;
uniform float viewHeight;
uniform int frameCounter;
#define saturate(x) clamp(x, 0.0, 1.0)
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
vec2 taaJitterPixels() {
#ifdef TAA
return jitterPixels(frameCounter);
#else
return vec2(0.0);
#endif
}
vec2 taaJitterNdc() { return taaJitterPixels() * 2.0 / vec2(viewWidth, viewHeight); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#ifdef FAR_TERRAIN
#if defined VOXY
#else
uniform mat4 dhProjection;
#endif
#endif
#define MAT_DEFAULT 0
#define MAT_WATER 1
#define MAT_LAVA 2
#define MAT_LEAVES 3
#define MAT_TURF 11
#define MAT_GLOW_FULL 23
#define MAT_METAL 40
#define MAT_SNOW 43
#define MAT_SAND 44
#define MAT_WOOD 45
#define MAT_MASONRY 46
#ifndef LAKE_CALM_BIG
#define LAKE_CALM_BIG 0.55
#endif
#ifndef LAKE_CALM_SMALL
#define LAKE_CALM_SMALL 0.18
#endif
#ifndef NIGHT_CALM
#define NIGHT_CALM 0.30
#endif
#ifndef LAKE_CALM_MICRO
#define LAKE_CALM_MICRO 0.3
#endif
#ifdef SURFACE_SHORE
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
#endif
out vec2 vLight;
out vec4 vColor;
out vec3 vNormal;
out vec3 vPlayerPos;
flat out int vMaterial;
int dhMaterial(int id) {
if (id == DH_BLOCK_WATER) return MAT_WATER;
if (id == DH_BLOCK_LEAVES) return MAT_LEAVES;
if (id == DH_BLOCK_LAVA) return MAT_LAVA;
if (id == DH_BLOCK_SNOW) return MAT_SNOW;
if (id == DH_BLOCK_SAND) return MAT_SAND;
if (id == DH_BLOCK_WOOD) return MAT_WOOD;
if (id == DH_BLOCK_METAL) return MAT_METAL;
if (id == DH_BLOCK_TERRACOTTA) return MAT_MASONRY;
if (id == DH_BLOCK_ILLUMINATED) return MAT_GLOW_FULL;
if (id == DH_BLOCK_GRASS) return MAT_TURF;
return MAT_DEFAULT;
}
#ifdef VOXY
uniform mat4 dhProjection;
#endif
void main() {
vLight = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
vLight = saturate((vLight - 1.0 / 32.0) * (32.0 / 30.0));
vColor = gl_Color;
vMaterial = dhMaterial(int(dhMaterialId));
vec3 viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
vPlayerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
vNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
gl_Position = dhProjection * vec4(viewPos, 1.0);
gl_Position.xy += taaJitterNdc() * gl_Position.w;
}

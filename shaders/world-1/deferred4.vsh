#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define RIPPLE_CONTACT
#define PROGRAM_DEFERRED4
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#ifdef RIPPLES_ON
#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#endif
void main() {
gl_Position = gl_ProjectionMatrix * (gl_ModelViewMatrix * gl_Vertex);
}

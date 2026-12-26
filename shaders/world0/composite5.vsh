#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define PROGRAM_COMPOSITE5
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0
#endif
out vec2 vUv;
void main() {
gl_Position = gl_ProjectionMatrix * (gl_ModelViewMatrix * gl_Vertex);
vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
}

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define GB_SKYBASIC
#define PROGRAM_GBUFFERS_SKYBASIC
#define WORLD_OVERWORLD
/* RENDERTARGETS: 2 */
layout(location = 0) out vec4 nothing;
void main() {
discard;
}

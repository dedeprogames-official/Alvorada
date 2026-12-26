#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define GB_SKYTEXTURED
#define PROGRAM_GBUFFERS_SKYTEXTURED
#define WORLD_OVERWORLD
/* RENDERTARGETS: 2 */
layout(location = 0) out vec4 nothing;
void main() {
discard;
}

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define GB_SKYTEXTURED
#define PROGRAM_GBUFFERS_SKYTEXTURED
#define WORLD_OVERWORLD
void main() {
gl_Position = vec4(-10.0, -10.0, -10.0, 1.0);
}

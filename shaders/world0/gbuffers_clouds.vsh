#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define GB_CLOUDS
#define PROGRAM_GBUFFERS_CLOUDS
#define WORLD_OVERWORLD
void main() {
gl_Position = vec4(-10.0, -10.0, -10.0, 1.0);
}

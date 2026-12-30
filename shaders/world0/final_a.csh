#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_FINAL_A
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#if defined LOADING_SCREEN && defined IRIS_FEATURE_SSBO && defined IRIS_FEATURE_COMPUTE_SHADERS && defined IRIS_FEATURE_CUSTOM_IMAGES
#define LOADING_ON
#endif
#if defined LOADING_ON && defined RELIEF
#define LOAD_BLOCKS
#endif
#ifdef LOADING_ON
layout(std430, binding = 1) buffer LoadState {
float loadTime;
float loadReadyAt;
float loadShown;
float loadSky;
float loadLight;
uint loadFrames;
uint loadQuiet;
uint loadDone, loadTotal;
};
#endif
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
#ifdef LOADING_ON
uniform float frameTime;
uniform int frameCounter;
uniform sampler2D colortex4;
#ifdef LOAD_BLOCKS
layout(r32ui) readonly uniform uimage2D carveDirImg;
#endif
void main() {
loadTime += clamp(frameTime, 0.0, 0.1);
loadFrames++;
if (loadReadyAt > 0.0) return;
loadSky = clamp(texelFetch(colortex4, ivec2(288 + 7, 512), 0).b / 25.0, 0.0, 1.0);
#ifdef COLORED_LIGHT
loadLight = min(float(loadFrames) / 32.0, 1.0);
#else
loadLight = 1.0;
#endif
bool made = true;
float blocks = 1.0;
#ifdef LOAD_BLOCKS
uint total = imageLoad(carveDirImg, ivec2(0, 1024)).r;
uint done = min(imageLoad(carveDirImg, ivec2(1 + ((frameCounter + 1) & 1), 1024)).r, total);
loadTotal = total;
loadDone = done;
loadQuiet = total - done <= max(2u, total / 50u) ? loadQuiet + 1u : 0u;
made = loadQuiet > 20u && (total > 0u || loadFrames > 90u);
if ((imageLoad(carveDirImg, ivec2(3, 1024)).r & 0xFFFF0000u) != 0xCA0E0000u && loadFrames > 10u) made = true;
blocks = made ? 1.0 : (total > 0u ? 0.95 * float(done) / float(total) : 0.0);
#endif
float sum = 0.15 * loadSky + 0.10 * loadLight + 0.75 * blocks;
loadShown = max(loadShown, mix(loadShown, sum, 0.2));
if ((loadSky >= 1.0 && loadLight >= 1.0 && made && loadTime > 2.0) || loadTime > 40.0 || loadFrames > 4800u) {
loadReadyAt = max(loadTime, 0.001);
loadShown = 1.0;
}
}
#else
void main() { }
#endif

#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_DEFERRED5
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform ivec3 cameraPositionInt;
uniform ivec3 previousCameraPositionInt;
uniform vec3 cameraPositionFract;
uniform float frameTime;
uniform int frameCounter;
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#if defined WATER_RIPPLES && defined IRIS_FEATURE_CUSTOM_IMAGES && !defined WORLD_NETHER
#define RIPPLES_ON
#endif
const int RIPPLE_N = 1024;
const int RIPPLE_MASK = RIPPLE_N - 1;
const float RIPPLE_CELLS = 8.0;
const float RIPPLE_SPEED = 2.4;
const float RIPPLE_GRAVITY = 5.0;
const float RIPPLE_DAMPING = 0.22;
const float RIPPLE_VISCOSITY = 0.014;
const int RIPPLE_SUBSTEPS = 4;
ivec2 rippleCell(vec2 playerXZ) {
return cameraPositionInt.xz * int(RIPPLE_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * RIPPLE_CELLS));
}
#ifdef RIPPLES_ON
#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#ifdef RIPPLE_READER
uniform sampler2D colortex14;
#endif
#endif
uniform sampler2D colortex13;
uniform sampler2D colortex14;
/* RENDERTARGETS: 13,14 */
layout(location = 0) out vec4 stateOut;
layout(location = 1) out vec4 surfOut;
#ifdef RIPPLES_ON
vec4 stateAt(ivec2 t) {
return texelFetch(colortex13, t & RIPPLE_MASK, 0);
}
#endif
void main() {
stateOut = vec4(0.0);
surfOut = vec4(0.0, 0.0, 0.0, 9.0);
#ifdef RIPPLES_ON
ivec2 t = ivec2(gl_FragCoord.xy);
ivec2 rel = ((t - rippleCell(vec2(0.0)) + RIPPLE_N / 2) & RIPPLE_MASK) - RIPPLE_N / 2;
float edge = float(max(abs(rel.x), abs(rel.y)));
float rim = float(RIPPLE_N / 2);
if (edge > rim - 3.0 || frameCounter < 4 || length(vec3(cameraPositionInt - previousCameraPositionInt)) > 24.0) return;
float keep = 1.0 - smoothstep(rim - 40.0, rim - 6.0, edge);
vec4 s = texelFetch(colortex13, t, 0);
if (any(isnan(s)) || any(isinf(s))) s = vec4(0.0);
float h = s.r;
float v = s.g;
float spd = s.b;
float age = s.a;
vec4 surfPrev = texelFetch(colortex14, t, 0);
float hover = surfPrev.b;
float gap = surfPrev.a;
vec4 sl = stateAt(t + ivec2(-1, 0));
vec4 sr = stateAt(t + ivec2(1, 0));
vec4 sd = stateAt(t + ivec2(0, -1));
vec4 su = stateAt(t + ivec2(0, 1));
float diag = stateAt(t + ivec2(-1, -1)).r + stateAt(t + ivec2(1, -1)).r + stateAt(t + ivec2(-1, 1)).r + stateAt(t + ivec2(1, 1)).r;
float lap = (4.0 * (sl.r + sr.r + sd.r + su.r) + diag - 20.0 * h) * (1.0 / 6.0);
float dt = clamp(frameTime, 0.001, 0.13) / float(RIPPLE_SUBSTEPS);
float cellsPerSecond = RIPPLE_SPEED * RIPPLE_CELLS;
float lapV = sl.g + sr.g + sd.g + su.g - 4.0 * v;
v += (lap * cellsPerSecond * cellsPerSecond - h * RIPPLE_GRAVITY) * dt
+ lapV * min(RIPPLE_VISCOSITY * RIPPLE_CELLS * RIPPLE_CELLS * dt, 0.2);
v *= exp(-dt * RIPPLE_DAMPING);
h += v * dt;
h = clamp(h, -0.35, 0.35) * keep;
v *= keep;
stateOut = vec4(h, v, spd, age);
surfOut = vec4(vec2(sr.r - sl.r, su.r - sd.r) * (0.5 * RIPPLE_CELLS) * keep, hover, gap);
#endif
}

#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP6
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
#if defined WORLD_OVERWORLD && defined GRASS_REACTS && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define GRASS_LIVING
#endif
const int GRASS_N = 512;
const int GRASS_MASK = GRASS_N - 1;
const float GRASS_CELLS = 10.0;
ivec2 grassCell(vec2 playerXZ) {
return cameraPositionInt.xz * int(GRASS_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * GRASS_CELLS));
}
#ifdef GRASS_LIVING
#ifdef GRASS_WRITER
layout(r32ui) uniform uimage2D bodyImg;
#endif
#endif
#ifdef GRASS_LIVING
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(64, 64, 1);
uniform usampler2D bodyTex;
layout(rgba16f) uniform image2D grassImg;
const int REACH = 3;
void main() {
ivec2 c = ivec2(gl_GlobalInvocationID.xy), d = c + ivec2(0, GRASS_N);
ivec2 rel = ((c - grassCell(vec2(0.0)) + GRASS_N / 2) & GRASS_MASK) - GRASS_N / 2;
vec4 s = imageLoad(grassImg, c), b = imageLoad(grassImg, d);
if (max(abs(rel.x), abs(rel.y)) > GRASS_N / 2 - 4 || frameCounter < 3 || length(vec3(cameraPositionInt - previousCameraPositionInt)) > 24.0 || any(isnan(s)) || any(isnan(b))) {
imageStore(grassImg, c, vec4(0.0));
imageStore(grassImg, d, vec4(0.0));
return;
}
b.g += float(previousCameraPositionInt.y - cameraPositionInt.y);
vec2 away = vec2(0.0);
float hold = 0.0, low = 1e3;
for (int j = -REACH; j <= REACH; j++) {
for (int i = -REACH; i <= REACH; i++) {
int r2 = i * i + j * j;
if (r2 > REACH * REACH) continue;
uint v = texelFetch(bodyTex, (c + ivec2(i, j)) & GRASS_MASK, 0).r;
if (v == 0u) continue;
float r = sqrt(float(r2)), w = 1.0 - r / (float(REACH) + 0.6);
away -= vec2(float(i), float(j)) / max(r, 0.8) * w;
hold = max(hold, w);
low = min(low, (65535.0 - float(v)) / 256.0 - 100.0);
}
}
float dt = clamp(frameTime, 0.001, 0.05);
if (hold > 0.0) {
float press = smoothstep(0.08, 0.74, hold), l = length(away);
vec2 to = l > 0.12 ? away / l : b.ba;
if (b.r < 0.12 || dot(b.ba, b.ba) < 0.01) b.ba = to;
else { vec2 t = mix(b.ba, to, 1.0 - exp(-dt * 2.2)); b.ba = t / max(length(t), 1e-3); }
if (press > b.r) {
s.ba += b.ba * (press - b.r) * 5.0;
b.r += (press - b.r) * (1.0 - exp(-dt * 18.0));
} else b.r = max(press, b.r * exp(-dt * 0.3));
b.g = low;
} else {
b.r *= exp(-dt * (0.07 + 0.62 * (1.0 - b.r)));
if (b.r < 0.004) b = vec4(0.0, b.g, 0.0, 0.0);
}
vec2 mean = vec2(0.0);
for (int k = 0; k < 4; k++) mean += imageLoad(grassImg, (c + ivec2(k == 0 ? 1 : (k == 1 ? -1 : 0), k == 2 ? 1 : (k == 3 ? -1 : 0))) & GRASS_MASK).rg * 0.25;
vec2 goal = b.ba * b.r;
for (int k = 0; k < 2; k++) {
s.ba += ((goal - s.rg) * 92.0 + (mean - s.rg) * 46.0 - s.ba * 6.4) * dt * 0.5;
s.rg += s.ba * dt * 0.5;
}
imageStore(grassImg, c, clamp(s, vec4(-12.0), vec4(12.0)));
imageStore(grassImg, d, b);
}
#else
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }
#endif

#version 430 compatibility
#define STAGE_COMPUTE
#define SHORE_BACK
#define PROGRAM_SHADOWCOMP5
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform ivec3 cameraPositionInt;
#define saturate(x) clamp(x, 0.0, 1.0)
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
#if defined WATER_RIPPLES && defined IRIS_FEATURE_CUSTOM_IMAGES && !defined WORLD_NETHER
#define RIPPLES_ON
#endif
#ifdef RIPPLES_ON
#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#endif
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
const int SHORE_N = 192;
const float SHORE_LAMBDA = 6.0;
const vec2 SWELL_DIR[3] = vec2[3](vec2(0.967180, 0.254090), vec2(-0.688559, 0.725184), vec2(-0.260522, -0.965466));
#ifdef SHORE_ON
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(24, 24, 1);
uniform usampler3D voxelTex;
uniform sampler2D shoreTexB;
layout(rgba32f) uniform writeonly image2D shoreImgA;
#define SHORE_SRC shoreTexB
#define SHORE_DST shoreImgA
const ivec2 HI = ivec2(SHORE_N - 1);
vec4 cell(ivec2 p, int page) { return texelFetch(SHORE_SRC, ivec2(p.x, p.y + page * SHORE_N), 0); }
void put(ivec2 p, int page, vec4 v) { imageStore(SHORE_DST, ivec2(p.x, p.y + page * SHORE_N), v); }
bool inside(ivec2 p) { return all(greaterThanEqual(p, ivec2(0))) && all(lessThanEqual(p, HI)); }
uint block(ivec2 p, int y) { return y < 0 || y >= VOX_SIZE.y ? 0u : texelFetch(voxelTex, ivec3(p.x, y, p.y), 0).r; }
float upstream(vec2 q, int k) {
ivec2 i = ivec2(floor(q));
vec2 f = q - vec2(i);
float r = 0.0;
for (int j = 0; j < 4; j++) {
ivec2 o = ivec2(j & 1, j >> 1);
vec2 w = mix(1.0 - f, f, vec2(o));
r += w.x * w.y * (inside(i + o) ? cell(i + o, 1)[k] : 1.0);
}
return r;
}
void main() {
ivec2 p = ivec2(gl_GlobalInvocationID.xy);
ivec2 from = p;
bool known = inside(from);
vec4 own = known ? cell(from, 0) : vec4(0.0);
vec4 sea = known ? cell(from, 1) : vec4(0.0);
vec4 bed = known ? cell(from, 2) : vec4(0.0);
bool water = own.b > 0.0;
float level = abs(own.b);
int base = cameraPositionInt.y - VOX_SIZE.y / 2;
if (known && bed.a > 0.5) {
ivec2 q = clamp(from + ivec2(sign(vec2(SHORE_N / 2) - vec2(p) - 0.5)), ivec2(0), HI);
vec4 n = cell(q, 0);
put(p, 0, n);
put(p, 1, vec4(vec3(n.b > 0.0 ? 1.0 : 0.0), cell(q, 1).a));
put(p, 2, vec4(cell(q, 2).r, 0.0, 0.0, 1.0));
return;
}
float heat = 0.0, open = 0.0, beach = 0.0, bw = 0.0, near_ = -1.0, best = 0.0, deep = 0.0, dw = 0.0, calm = 0.0;
for (int k = 0; k < 9; k++) {
if (k == 4) continue;
ivec2 o = ivec2(k % 3 - 1, k / 3 - 1);
ivec2 q = from + o;
if (!inside(q)) q = clamp(from, ivec2(0), HI);
vec4 n = cell(q, 0);
bool corner = o.x != 0 && o.y != 0;
float w = corner ? 1.0 : 4.0;
bool nWater = n.b > 0.0;
bool other = nWater != water || (water && abs(n.b - level) > 0.5);
float u = n.b == 0.0 && !water ? 0.0 : (other ? 1.0 : exp(-abs(n.r) / SHORE_LAMBDA));
heat += w * u;
if (!other || !water) open = max(open, n.g - (corner ? 0.17 : 0.12));
beach += w * n.a; bw += w;
if (u > near_ && n.b != 0.0) { near_ = u; best = abs(n.b); }
float z = cell(q, 1).a;
if (z > 0.0) { deep += w * z; dw += w; }
calm = max(calm, cell(q, 2).g - (corner ? 0.155 : 0.11));
}
float u = heat / (20.0 + 6.0 / (SHORE_LAMBDA * SHORE_LAMBDA));
float d = min(-log(max(u, 1e-30)) * SHORE_LAMBDA, 160.0);
vec4 r;
r.r = water ? d : -d;
r.g = water ? max(open, d) : max(open - 0.30, 0.0);
r.a = beach / max(bw, 1.0);
if (!water) {
level = near_ >= 0.0 ? best : 0.0;
if (level > 0.0 && d < 3.0) {
int y = int(level) - 1000 - base;
if (voxelKind(block(p, y + 1)) == VOX_SOLID) r.a = 0.0;
else if (voxelKind(block(p, y)) == VOX_SOLID) r.a = 1.0;
}
}
r.b = water ? level : -level;
if (any(isnan(r)) || any(isinf(r))) r = vec4(0.0);
put(p, 0, r);
vec4 s = vec4(0.0);
if (water) {
for (int k = 0; k < 3; k++) {
vec2 dir = SWELL_DIR[k], side = vec2(-dir.y, dir.x), q = vec2(from) - dir;
float x = 0.50 * upstream(q, k) + 0.25 * upstream(q + side * 1.2, k) + 0.25 * upstream(q - side * 1.2, k);
s[k] = 1.0 - (1.0 - x) * exp(-1.0 / 42.0);
}
float z = dw > 0.0 ? deep / dw : bed.r;
s.a = sea.a > 0.0 ? mix(z, bed.r, 0.045) : bed.r;
} else if (dw > 0.0 && d < 4.0) {
s.a = deep / dw;
}
if (any(isnan(s)) || any(isinf(s))) s = vec4(0.0);
put(p, 1, s);
calm = saturate(calm);
put(p, 2, vec4(bed.r, calm, bed.b, 0.0));
}
#else
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
void main() { }
#endif

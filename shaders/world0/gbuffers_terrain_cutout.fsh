#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define GB_GRASS
#define PROGRAM_GBUFFERS_TERRAIN_CUTOUT
#define WORLD_OVERWORLD
#define GB_TERRAIN
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
vec3 eyePlace() { return vec3(((cameraPositionInt + 8192) & 16383) - 8192) + cameraPositionFract; }
uniform vec3 previousCameraPosition;
#define SWAY_SCALE 32.0
uniform vec3 shadowLightPosition;
uniform float viewHeight;
uniform float near;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform int frameCounter;
uniform float soak;
uniform float puddleFill;
uniform float snowCover;
uniform float snowStorm;
uniform float yearNow;
uniform float winterSnow;
const float PI = 3.14159265358979;
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 srgbToLinear(vec3 c) {
return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
vec3 linearToSrgb(vec3 c) {
c = max(c, 0.0);
return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
float hash11(float p) {
p = fract(p * 0.1031);
p *= p + 33.33;
p *= p + p;
return fract(p);
}
vec3 hash33(vec3 p3) {
p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
p3 += dot(p3, p3.yxz + 33.33);
return fract((p3.xxy + p3.yxx) * p3.zyx);
}
vec2 octSign(vec2 v) { return vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0); }
vec2 encodeNormal(vec3 n) {
vec2 p = n.xy / (abs(n.x) + abs(n.y) + abs(n.z));
p = n.z <= 0.0 ? (1.0 - abs(p.yx)) * octSign(p) : p;
return p * 0.5 + 0.5;
}
float pack2x8(vec2 v) {
vec2 q = floor(saturate(v) * 255.0 + 0.5);
return (q.x * 256.0 + q.y) / 65535.0;
}
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
#ifndef VOXY_PATCH
uniform sampler2D noisetex;
uniform sampler2D bluenoisetex;
#endif
float noise2(vec2 x) {
vec2 i = floor(x);
vec2 f = fract(x);
f = f * f * (3.0 - 2.0 * f);
#ifdef VOXY_PATCH
ivec2 p = ivec2(i);
return mix(mix(texelFetch(noisetex, p & 255, 0).r, texelFetch(noisetex, (p + ivec2(1, 0)) & 255, 0).r, f.x),
mix(texelFetch(noisetex, (p + ivec2(0, 1)) & 255, 0).r, texelFetch(noisetex, (p + ivec2(1, 1)) & 255, 0).r, f.x), f.y);
#else
vec4 g = textureGather(noisetex, (i + 1.0) / 256.0, 0);
return mix(mix(g.w, g.z, f.x), mix(g.x, g.y, f.x), f.y);
#endif
}
vec2 noise2v(vec2 x) {
vec2 i = floor(x);
vec2 f = fract(x);
f = f * f * (3.0 - 2.0 * f);
#ifdef VOXY_PATCH
ivec2 p = ivec2(i);
return mix(mix(texelFetch(noisetex, p & 255, 0).gb, texelFetch(noisetex, (p + ivec2(1, 0)) & 255, 0).gb, f.x),
mix(texelFetch(noisetex, (p + ivec2(0, 1)) & 255, 0).gb, texelFetch(noisetex, (p + ivec2(1, 1)) & 255, 0).gb, f.x), f.y);
#else
vec4 g = textureGather(noisetex, (i + 1.0) / 256.0, 1), b = textureGather(noisetex, (i + 1.0) / 256.0, 2);
return mix(mix(vec2(g.w, b.w), vec2(g.z, b.z), f.x), mix(vec2(g.x, b.x), vec2(g.y, b.y), f.x), f.y);
#endif
}
vec4 blueNoise(vec2 fragCoord) {
vec4 n = texelFetch(bluenoisetex, ivec2(fragCoord) & 127, 0);
#ifdef TAA
n = fract(n + float(frameCounter % 64) * vec4(0.61803399, 0.75487767, 0.56984029, 0.41421356));
#endif
return n;
}
#define MAT_DEFAULT 0
#define MAT_LAVA 2
#define MAT_LEAVES 3
#define MAT_PLANT 4
#define MAT_PLANT_UPPER 6
#define MAT_VINE 7
#define MAT_WATER_PLANT 8
#define MAT_STEM 10
#define MAT_FIRE 20
#define MAT_TORCH 21
#define MAT_LANTERN 22
#define MAT_GLOW_FULL 23
#define MAT_SOUL 24
#define MAT_REDSTONE 25
#define MAT_MAGMA 26
#define MAT_GLOW_PARTIAL 27
#define MAT_PORTAL 28
#define MAT_END_PORTAL 29
#define MAT_GLASS 30
#define MAT_ICE 31
#define MAT_SLIME 32
#define MAT_PAVED 33
#define MAT_COPPER_FIRE 34
#define MAT_METAL 40
#define MAT_GEM 41
#define MAT_POLISHED 42
#define MAT_SNOW 43
#define MAT_SAND 44
#define MAT_WOOD 45
#define MAT_MASONRY 46
#define MAT_CLOTH 47
#define MAT_GLAZED 48
#define MAT_ORE 49
#define MAT_UNLIT 60
bool matIsFoliage(int m) { return m >= MAT_LEAVES && m <= MAT_STEM; }
float matEmission(int m, vec3 albedo, float lightLevel) {
float lum = luminance(albedo);
float mx = maxOf(albedo);
float sat = mx > 1e-4 ? (mx - minOf(albedo)) / mx : 0.0;
if (m == MAT_LAVA) return 0.50 + 0.50 * smoothstep(0.40, 0.80, lum);
if (m == MAT_FIRE) return 1.0;
if (m == MAT_SOUL) return smoothstep(0.30, 0.75, mx) * smoothstep(-0.14, 0.02, albedo.b - albedo.r);
if (m == MAT_COPPER_FIRE) return smoothstep(0.66, 0.92, mx) * smoothstep(0.02, 0.20, max(albedo.g - albedo.r, minOf(albedo) - 0.70));
if (m == MAT_TORCH) return smoothstep(0.55, 0.92, mx) * smoothstep(0.25, 0.6, albedo.r - albedo.b * 0.6);
if (m == MAT_LANTERN) return smoothstep(0.55, 0.95, mx) * smoothstep(0.15, 0.5, albedo.r - albedo.b);
if (m == MAT_GLOW_FULL) return 0.35 + 0.65 * smoothstep(0.3, 0.9, lum);
if (m == MAT_REDSTONE) return smoothstep(0.45, 0.9, albedo.r) * smoothstep(0.25, 0.6, albedo.r - albedo.g);
if (m == MAT_MAGMA) return smoothstep(0.35, 0.85, albedo.r) * smoothstep(0.1, 0.45, albedo.r - albedo.b) * 0.8;
if (m == MAT_GLOW_PARTIAL) return smoothstep(0.45, 0.95, mx) * smoothstep(0.25, 0.7, sat) * 0.8;
if (m == MAT_PORTAL || m == MAT_END_PORTAL) return 0.9;
if (m == MAT_UNLIT) return 1.0;
#ifdef GLOWING_ORES
if (m == MAT_ORE) return smoothstep(0.24, 0.55, sat) * smoothstep(0.25, 0.75, mx) * 0.40;
#endif
if (lightLevel > 0.3 && (m == MAT_DEFAULT || m == MAT_VINE))
return lightLevel * smoothstep(0.5, 0.95, mx) * 0.8;
return 0.0;
}
vec2 matSpecular(int m, vec3 albedo) {
if (m == MAT_METAL) return vec2(0.78, 1.00);
if (m == MAT_GEM) return vec2(0.86, 0.08);
if (m == MAT_POLISHED) return vec2(0.70, 0.04);
if (m == MAT_PAVED) return vec2(0.57, 0.045);
if (m == MAT_GLASS) return vec2(0.95, 0.04);
if (m == MAT_ICE) return vec2(0.88, 0.02);
if (m == MAT_SLIME) return vec2(0.80, 0.04);
if (m == MAT_SNOW) return vec2(0.30, 0.02);
if (m == MAT_LEAVES) return vec2(0.40, 0.03);
if (m == MAT_LAVA) return vec2(0.0, 0.0);
if (m == MAT_GLAZED) return vec2(0.80, 0.05);
if (m == MAT_WOOD) return vec2(0.30, 0.035);
if (m == MAT_MASONRY) return vec2(0.22, 0.035);
if (m == MAT_CLOTH) return vec2(0.0, 0.02);
return vec2(0.12, 0.03);
}
float matRelief(int m) {
if (m == MAT_MASONRY) return 1.20;
if (m == MAT_WOOD) return 0.75;
if (m == MAT_CLOTH) return 0.70;
if (m == MAT_LEAVES) return 0.70;
if (m == MAT_SAND) return 0.60;
if (m == MAT_POLISHED || m == MAT_GEM) return 0.35;
if (m == MAT_PAVED) return 0.55;
if (m == MAT_METAL || m == MAT_GLAZED) return 0.22;
if (m == MAT_SNOW) return 0.30;
if (m == MAT_TORCH || m == MAT_LANTERN || m == MAT_COPPER_FIRE || m == MAT_REDSTONE || m == MAT_MAGMA || m == MAT_GLOW_PARTIAL) return 0.60;
if (m != MAT_DEFAULT && m != MAT_ORE) return 0.0;
return 1.0;
}
struct GBufferData {
vec3 albedo;
vec3 normal;
vec3 flatNormal;
float blockLight;
float skyLight;
float ao;
float smoothness;
float f0;
float emission;
int material;
int shade;
};
void encodeGBuffer(GBufferData g, vec3 albedoSrgb, out vec4 o1, out vec4 o2, out vec4 o3) {
o1 = vec4(encodeNormal(g.normal), pack2x8(encodeNormal(g.flatNormal)), pack2x8(vec2(g.blockLight, g.skyLight)));
o2 = vec4(albedoSrgb, g.ao);
o3 = vec4(g.smoothness, g.f0, g.emission, (float(g.material + 64 * g.shade) + 0.25) / 255.0);
}
#if defined WATER_RIPPLES && defined IRIS_FEATURE_CUSTOM_IMAGES && !defined WORLD_NETHER
#define RIPPLES_ON
#endif
#ifdef RIPPLES_ON
#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#endif
#ifndef VOXY_PATCH
uniform float nearSea;
#endif
#ifndef LAKE_CALM_BIG
#define LAKE_CALM_BIG 0.55
#endif
#ifndef LAKE_CALM_SMALL
#define LAKE_CALM_SMALL 0.18
#endif
#ifndef NIGHT_CALM
#define NIGHT_CALM 0.30
#endif
#ifndef LAKE_CALM_MICRO
#define LAKE_CALM_MICRO 0.3
#endif
const float WATER_WRAP = 320.0;
vec2 waterCoord(vec3 playerPos) {
vec2 base = mod(vec2(cameraPositionInt.xz), WATER_WRAP) + cameraPositionFract.xz;
return base + playerPos.xz;
}
vec2 waterRainRipples(vec2 xz, float t) {
vec2 sum = vec2(0.0);
for (int l = 0; l < 2; l++) {
vec2 q = xz * (l == 0 ? 1.45 : 2.60) + float(l) * 17.3;
vec2 cell = floor(q);
vec2 f = fract(q);
for (int b = -1; b <= 1; b++) {
for (int a = -1; a <= 1; a++) {
vec2 g = vec2(float(a), float(b));
vec3 h = hash33(vec3(cell + g, float(l) * 5.0 + 1.0));
float life = fract(t * (0.9 + 0.6 * h.z) + h.x * 9.0);
vec2 c = g + 0.15 + 0.7 * h.xy - f;
float d = length(c);
float x = (d - life * 0.85) * 26.0;
float ring = sin(x) * exp(-x * x * 0.22) * (1.0 - life) * (1.0 - life);
sum += c / max(d, 1e-4) * ring;
}
}
}
return sum * 0.11;
}
#define SURFACE_RIPPLES
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
bool insideVoxels(vec3 c) { return all(greaterThanEqual(c, vec3(1.0))) && all(lessThan(c, vec3(VOX_SIZE - 1))); }
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
#if defined IRIS_FEATURE_CUSTOM_IMAGES && defined WORLD_OVERWORLD && (defined ROUND_CROWNS || defined SOFT_LAND || defined LEAVES_3D)
#define SHAPES
#endif
#if defined SHAPES && defined SHAPE_WRITER
layout(r16ui) uniform writeonly uimage3D shapeImg;
#endif
#define SURFACE_SHORE
#if defined WORLD_OVERWORLD && defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && !defined VOXY_PATCH
uniform sampler2D lavaTex;
float rainRoof(vec3 p) {
if (max(abs(p.x), abs(p.z)) > 92.0) return 0.0;
ivec2 w = cameraPositionInt.xz + ivec2(floor(p.xz + cameraPositionFract.xz));
vec2 r = texelFetch(lavaTex, (w + 30720000) % 192, 0).ba;
return r.y > 0.5 && r.x > p.y + cameraPosition.y + 1.5 ? 1.0 - smoothstep(78.0, 92.0, max(abs(p.x), abs(p.z))) : 0.0;
}
#else
float rainRoof(vec3 p) { return 0.0; }
#endif
vec2 flameAt(float x, float y, float t, bool lone, float seed, float grow) {
float up = y * (0.75 + 0.45 * y);
float sway = (noise2(vec2(x * 1.10 + seed, up * 0.9 - t * 0.75)) - 0.5) * 0.85 * y + (noise2(vec2(x * 3.4 + seed + 7.0, up * 2.0 - t * 1.9)) - 0.5) * 0.24 * sqrt(max(y, 0.0));
float u = x + sway;
float n = 0.50 * noise2(vec2(u * 2.7 + seed, up * 1.15 - t * 1.55)) + 0.31 * noise2(vec2(u * 6.3 + 13.0, up * 2.5 - t * 2.7)) + 0.19 * noise2(vec2(u * 13.7 + 29.0, up * 5.2 - t * 4.4));
float reach = mix(0.42, 1.04, noise2(vec2(u * 1.55 + seed + 3.0, t * 0.62))) * mix(1.0, 0.86 + 0.28 * noise2(vec2(t * 2.3 + seed, 5.0)), 0.7);
if (lone) reach *= grow * (1.0 - 0.92 * smoothstep(0.10 * grow, 0.52 + 0.06 * (grow - 1.0), abs(u)));
float v = y / max(reach, 0.05);
float body = n - mix(0.10, 0.86, pow(saturate(v), 1.2)) - max(v - 1.0, 0.0) * 1.6;
float cover = smoothstep(0.0, 0.17, body) * (1.0 - smoothstep(0.90, 1.0, y));
if (lone) cover *= 1.0 - smoothstep(0.33, 0.49, abs(x));
float heat = saturate(body * 1.75 + 0.30 * (1.0 - saturate(v)) * smoothstep(0.02, 0.20, body));
return vec2(heat, cover * mix(0.55, 1.0, smoothstep(0.05, 0.45, heat)));
}
vec4 flameLight(float heat, bool blue) {
vec3 c = blue ? mix(mix(vec3(0.010, 0.11, 0.42), vec3(0.045, 0.50, 0.85), smoothstep(0.0, 0.45, heat)), vec3(0.50, 0.95, 1.00), smoothstep(0.45, 1.0, heat))
: mix(mix(vec3(0.72, 0.050, 0.004), vec3(1.00, 0.215, 0.014), smoothstep(0.0, 0.42, heat)), vec3(1.00, 0.50, 0.085), smoothstep(0.42, 1.0, heat));
return vec4(c, mix(0.05, 0.24, heat * heat * (1.6 - 0.6 * heat)));
}
float lavaSwell(vec2 p, float t) {
p += (noise2v(p * 0.023 + t * 0.0030) - 0.5) * 15.0;
return sin(dot(p, vec2( 0.172, 0.071)) + t * 0.50) * 0.42
+ sin(dot(p, vec2(-0.118, 0.262)) + t * 0.69 + 1.7) * 0.30
+ sin(dot(p, vec2( 0.430, -0.310)) + t * 0.95 + 4.1) * 0.18
+ sin(dot(p, vec2( 0.360, 0.720)) - t * 1.22 + 0.6) * 0.10;
}
float lavaHeight(vec2 p, float t, float amp, bool sea) {
float h = lavaSwell(p, t) * amp;
return h;
}
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
const int SHORE_N = 192;
const int SHORE_PAGES = 3;
const vec2 SWELL_K[3] = vec2[3](vec2(118.0, 31.0), vec2(-94.0, 99.0), vec2(-34.0, -126.0));
const vec2 SWELL_DIR[3] = vec2[3](vec2(0.967180, 0.254090), vec2(-0.688559, 0.725184), vec2(-0.260522, -0.965466));
const float SWELL_P[3] = float[3](6.1042, 5.4552, 5.7064);
const float SURF_C0 = 5.5;
const float SURF_CS = 2.6;
const float SURF_K = 0.55;
const float SURF_DEEP = (SURF_C0 * SURF_C0 - SURF_CS * SURF_CS) / (2.0 * SURF_K);
#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D shoreTexA;
uniform sampler2D colortex4;
vec3 swellShare() { return texelFetch(colortex4, ivec2(297, 512), 0).rgb; }
bool surfNear() { return texelFetch(colortex4, ivec2(297, 512), 0).a > 0.9; }
vec4 shoreTexel(vec2 xz) { return texelFetch(shoreTexA, clamp(ivec2(floor(xz + cameraPositionFract.xz)) + SHORE_N / 2, ivec2(0), ivec2(SHORE_N - 1)), 0); }
vec4 shorePage(vec2 xz, int page) {
vec2 p = clamp((xz + cameraPositionFract.xz) / float(SHORE_N) + 0.5, 0.5 / float(SHORE_N), 1.0 - 0.5 / float(SHORE_N));
return textureLod(shoreTexA, vec2(p.x, (p.y + float(page)) / float(SHORE_PAGES)), 0.0);
}
float shoreDistance(vec2 xz) {
vec2 p = clamp(xz + cameraPositionFract.xz + float(SHORE_N / 2) - 0.5, vec2(2.0), vec2(float(SHORE_N) - 4.0));
vec2 i = floor(p), f = p - i, f2 = f * f, f3 = f2 * f;
vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0, w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0, w3 = f3 / 6.0, w2 = 1.0 - w0 - w1 - w3;
vec2 g0 = w0 + w1, g1 = w2 + w3;
const vec2 S = 1.0 / vec2(float(SHORE_N), float(SHORE_N * SHORE_PAGES));
vec2 c0 = (i - 0.5 + w1 / g0) * S, c1 = (i + 1.5 + w3 / g1) * S;
return g0.y * (g0.x * textureLod(shoreTexA, vec2(c0.x, c0.y), 0.0).r + g1.x * textureLod(shoreTexA, vec2(c1.x, c0.y), 0.0).r)
+ g1.y * (g0.x * textureLod(shoreTexA, vec2(c0.x, c1.y), 0.0).r + g1.x * textureLod(shoreTexA, vec2(c1.x, c1.y), 0.0).r);
}
float shoreFade(vec2 xz) { return 1.0 - smoothstep(float(SHORE_N / 2) - 26.0, float(SHORE_N / 2) - 6.0, maxOf(abs(xz))); }
vec2 shoreWorld(vec2 xz) { return eyePlace().xz + xz; }
float surfSize(float open) {
open = max(open, 44.0 * nearSea * smoothstep(13.0, 24.0, open));
return smoothstep(9.0, 40.0, open);
}
float surfTall(float size) {
return mix(0.16, 1.25, size * size) * (1.0 + 0.30 * rainStrength + 0.35 * thunderStrength * rainStrength) * SHORE_WAVE_HEIGHT;
}
struct Shore {
float d;
vec2 n;
float size;
float beach;
float depth;
vec3 swell;
vec2 w;
};
Shore shoreAt(vec2 xz) {
Shore s;
s.d = shoreDistance(xz) - 0.5;
vec2 g = 0.5 * vec2(shoreDistance(xz + vec2(1.0, 0.0)) - shoreDistance(xz - vec2(1.0, 0.0)), shoreDistance(xz + vec2(0.0, 1.0)) - shoreDistance(xz - vec2(0.0, 1.0)));
s.n = -g / max(length(g), 0.5);
vec4 c = shorePage(xz + s.n * min(s.d, 0.0), 0);
s.size = surfSize(c.g);
s.beach = smoothstep(0.35, 0.80, c.a);
vec4 q = shorePage(xz - s.n * max(2.2 - s.d, 0.0), 1);
s.swell = q.rgb;
s.depth = q.a;
s.w = shoreWorld(xz);
return s;
}
float surfSpeed(float d) { return min(sqrt(SURF_CS * SURF_CS + 2.0 * SURF_K * max(d, 0.0)), SURF_C0); }
float swellDelay(float d, float a) {
if (d >= SURF_DEEP) return 0.0;
d = max(d, 0.0);
float s = sqrt(max(1.0 - a * a, 1e-3)), c = surfSpeed(d), q = s * c / SURF_C0;
float out_ = 0.5 * SURF_C0 * (sqrt(max(1.0 - s * s, 0.0)) + asin(min(s, 0.99999)) / s);
float here = 0.5 * (c * sqrt(1.0 - q * q) + asin(q) * SURF_C0 / s);
return (out_ - here) / SURF_K - a * (SURF_DEEP - d) / SURF_C0;
}
vec2 swellCrest(int k, float i, vec2 w) {
vec2 o = vec2(hash11(i * 0.317 + float(k) * 7.1 + 5.0), hash11(i * 0.731 + float(k) * 3.3 + 9.0)) * 251.0;
float set = 0.80 + 0.20 * sin(i * 0.86 + float(k) * 2.0);
float part = noise2(w * 0.026 + o) * 0.82 + noise2(w * 0.071 + o.yx) * 0.18;
return vec2(set * mix(0.34, 1.22, smoothstep(0.22, 0.64, part)),
(noise2(w * 0.034 + o.yx + 31.0) - 0.5) * 0.19 + (noise2(w * 0.12 + o) - 0.5) * 0.03);
}
vec3 surfRun(float R) {
float v = clamp(sqrt(2.3 * R), 1.3, 3.3), up = 2.0 * R / v;
return vec3(v, up, 1.05 * up + 0.4);
}
float surfCrest(float tau, float R, vec3 run) {
if (tau <= 0.0) return (SURF_CS - 0.5 * SURF_K * tau) * -tau;
if (tau < run.y) return -run.x * tau * (1.0 - tau / (2.0 * run.y));
return -R * (1.0 - pow(min((tau - run.y) / run.z, 1.0), 1.7));
}
float surfReach(Shore s, float strength, float i) {
vec2 q = s.w + fract(i * 0.137) * 97.0;
float tongue = (noise2(q * 0.55 + 3.0) - 0.5) * 0.80 + (noise2(q * 1.7 + 8.0) - 0.5) * 0.30;
return mix(0.40, 4.4, s.size) * smoothstep(0.35, 0.85, length(s.n)) * strength * (1.0 + tongue) * min(SHORE_WAVE_HEIGHT, 1.5) * s.beach;
}
float swellHere(Shore s, int k, vec3 share, float a) { return s.swell[k] * share[k] * smoothstep(-0.45, 0.70, a); }
float swellAtShore(Shore s, int k, float a, float t) {
return (t - swellDelay(0.0, a)) / SWELL_P[k] - dot(s.w + s.n * s.d, SWELL_K[k]) / 4096.0;
}
float surfWet(vec2 xz, float d, float t) {
Shore s = shoreAt(xz);
if (s.size <= 0.0 || s.beach <= 0.0) return 0.0;
vec3 share = swellShare();
float r = 0.0, H = surfTall(s.size), calm = 1.0 - smoothstep(0.04, 0.60, shorePage(xz, 2).b);
for (int k = 0; k < 3; k++) {
float a = dot(s.n, SWELL_DIR[k]), amp = swellHere(s, k, share, a) * calm, P = SWELL_P[k];
if (amp < 0.03) continue;
float at = swellAtShore(s, k, a, t), i1 = floor(at) + 1.0;
for (int j = 0; j < 4; j++) {
float i = i1 - float(j);
vec2 m = swellCrest(k, i, s.w);
float tau = (at - i - m.y) * P, R = surfReach(s, amp * m.x, i);
if (tau < -0.4 || R < 0.05) continue;
vec3 run = surfRun(R);
float toe = 1.5 * mix(0.20 + 0.30 * H * amp * m.x, 0.16, saturate(tau / max(run.y, 0.3))), far_ = R + 0.24;
float there = tau < run.y ? smoothstep(-0.05, 0.12, toe - surfCrest(tau, R, run) - d) : (1.0 - smoothstep(far_ - 0.22, far_ + 0.06, d));
float gone = tau - run.y - run.z * pow(saturate(1.0 - max(d, 0.0) / far_), 0.59);
r = max(r, there * exp(-max(gone, 0.0) / 3.6));
}
}
return r;
}
#endif
#if SEASONS > 0
vec3 seasonColor(vec3 lin, vec3 wp, bool leaves) {
float tree = noise2(wp.xz * 0.085 + 31.0);
float early = noise2(wp.xz * 0.060 + 77.0) - 0.5;
float y = yearNow + early * 0.5;
float spring = max(1.0 - abs(y - 0.5) * 1.25, 0.0) + max(1.0 - abs(y - 4.5) * 1.25, 0.0);
float autumn = smoothstep(2.0, 2.45, y) * (1.0 - smoothstep(3.0, 3.4, y));
float round_ = y < 2.0 ? y + 4.0 : y, winter = smoothstep(3.0, 3.4, round_) * (1.0 - smoothstep(4.0, 4.25, round_));
float l = luminance(lin);
vec3 springC = vec3(0.86, 1.08, 0.30), autumnC, winterC;
if (leaves) {
autumnC = mix(vec3(1.62, 1.00, 0.16), vec3(2.10, 0.78, 0.10), smoothstep(0.30, 0.52, tree));
autumnC = mix(autumnC, vec3(2.75, 0.50, 0.16), smoothstep(0.55, 0.75, tree));
winterC = vec3(1.18, 0.98, 0.72);
} else {
autumnC = vec3(1.42, 1.00, 0.34);
winterC = vec3(1.30, 0.98, 0.56);
}
lin = mix(lin, l * springC, 0.45 * spring);
lin = mix(lin, l * autumnC, autumn * (leaves ? 0.94 : 0.55));
lin = mix(lin, l * winterC * 0.95, winter * (leaves ? 0.82 : 0.70));
return lin;
}
#endif
vec3 surfaceFoliage(vec3 srgb, vec3 tint, vec3 wp, int mat) {
#ifdef NATURAL_FOLIAGE
if (tint.g > tint.b * 1.12 && tint.g >= tint.r * 0.96 && srgb.g > srgb.b) {
vec3 lin = srgbToLinear(srgb);
vec3 leaf = vec3(max(lin.r, lin.g * 0.24), lin.g * 0.97, max(lin.b, lin.g * 0.12));
lin = mix(lin, leaf, mat == MAT_LEAVES ? 0.15 : 0.30) * (matIsFoliage(mat) ? 1.04 : 0.96);
{
float y0 = luminance(lin), g = max(lin.g, 1e-5);
vec2 rb = lin.rb / g, lo = mat == MAT_LEAVES ? vec2(0.42, 0.18) : vec2(0.55, 0.215), hi = mat == MAT_LEAVES ? vec2(0.68, 0.34) : vec2(0.68, 0.32);
rb = mix(clamp(rb, lo, hi), rb, 0.22);
lin = g * vec3(rb.x, 1.0, rb.y);
lin *= y0 / max(luminance(lin), 1e-6);
}
{
bool crown = mat == MAT_LEAVES;
float tree = noise2(wp.xz * 0.075 + wp.y * 0.012 + 12.0) - 0.5;
float branch = noise2(wp.xz * 0.46 + wp.y * vec2(0.37, -0.31) + 40.0) - 0.5;
lin *= 1.0 + tree * (crown ? 0.34 : 0.22) + branch * (crown ? 0.46 : 0.15);
lin.r *= 1.0 + (noise2(wp.xz * 0.051 + 77.0) - 0.5) * (crown ? 0.34 : 0.20);
}
#if SEASONS > 0
bool evergreen = abs(tint.r - tint.b) < 0.03 && mat == MAT_LEAVES;
if (!evergreen) lin = seasonColor(lin, wp, mat == MAT_LEAVES);
#endif
srgb = linearToSrgb(max(lin, vec3(0.0)));
} else if (mat >= MAT_PLANT && mat <= MAT_PLANT_UPPER && srgb.g > max(srgb.r, srgb.b) * 1.12) {
vec3 lin = srgbToLinear(srgb);
float l = luminance(lin);
srgb = linearToSrgb(mix(lin, vec3(max(lin.r, lin.g * 0.50), lin.g * 0.86, max(lin.b, lin.g * 0.22)) * 0.5 + l * vec3(0.66, 1.18, 0.30) * 0.42, 0.72));
} else if (mat == MAT_LEAVES) {
float branch = noise2(wp.xz * 0.46 + wp.y * vec2(0.37, -0.31) + 40.0) - 0.5;
srgb *= 1.0 + branch * 0.16;
}
#endif
return srgb;
}
float lavaUpwell(vec2 x, float t) {
vec2 i = floor(x), f = fract(x);
float s = 0.0;
for (int b = -1; b <= 1; b++) {
for (int a = -1; a <= 1; a++) {
vec2 g = vec2(float(a), float(b));
float clock = t / 34.0 + hash33(vec3(i + g, 7.0)).z, k = floor(clock);
vec3 r = hash33(vec3(i + g + k * 13.0, 19.0));
vec2 d = g + 0.15 + 0.70 * r.xy - f;
float life = sin(3.14159265 * fract(clock));
s += life * life * (0.55 + 0.45 * r.z) * exp(-dot(d, d) * 9.0);
}
}
return s;
}
vec3 surfaceLava(vec3 texel, vec3 n, vec3 wp, float amp, out float molten, out vec3 N) {
vec3 an = abs(n);
float t = frameTimeCounter;
bool level = an.y > 0.5;
vec2 q = level ? wp.xz : vec2(an.x > an.z ? wp.z : wp.x, (wp.y + t * 0.75) * 0.40);
vec2 drift = vec2(t * 0.016, -t * 0.011);
vec2 p = q + (noise2v(mat2(0.80, -0.60, 0.60, 0.80) * q * 0.021 + drift * 0.5) - 0.5) * 22.0;
p += (noise2v(mat2(0.36, 0.93, -0.93, 0.36) * p * 0.067 - drift * 0.9 + 5.0) - 0.5) * 7.0;
float broad = noise2(mat2(0.96, 0.28, -0.28, 0.96) * p * 0.047 + drift) * 0.56
+ noise2(mat2(0.53, -0.85, 0.85, 0.53) * p * 0.109 - drift * 1.4 + 3.0) * 0.30
+ noise2(mat2(-0.17, 0.99, -0.99, -0.17) * p * 0.263 + drift * 2.0 + 8.0) * 0.14;
float well = lavaUpwell(mat2(0.70, 0.71, -0.71, 0.70) * p * (1.0 / 9.0) + drift * 0.9, t);
float fine = noise2(mat2(0.85, -0.53, 0.53, 0.85) * p * 1.37 + drift * 7.0) * 0.6
+ noise2(mat2(0.42, 0.91, -0.91, 0.42) * p * 3.11 - drift * 11.0 + 9.0) * 0.4;
fine = (fine - 0.5) * (1.0 - smoothstep(8.0, 40.0, length(wp - cameraPosition)));
molten = 0.32 + (broad - 0.50) * 1.45 + well * 0.30 + fine * 0.22;
if (!level) {
float u = q.x, y = wp.y, near = 1.0 - smoothstep(10.0, 60.0, length(wp - cameraPosition));
u += (noise2(vec2(u * 0.55 + 7.0, (y + t * 1.3) * 0.13)) - 0.5) * 1.3 + (noise2(vec2(u * 1.7 + 31.0, (y + t * 1.9) * 0.31)) - 0.5) * 0.42;
float ropes = noise2(vec2(u * 1.35, (y + t * 2.1) * 0.085 + 3.0)) * 0.50 + noise2(vec2(u * 3.40 + 17.0, (y + t * 2.9) * 0.150)) * 0.32 + noise2(vec2(u * 8.10 + 5.0, (y + t * 3.7) * 0.270)) * 0.18 * near + 0.09 * (1.0 - near);
molten = 0.40 + (ropes - 0.50) * 1.75 + (broad - 0.50) * 0.45;
}
N = n;
#ifdef LAVA_WAVES
if (level && n.y > 0.0) {
const float e = 0.35;
bool sea = abs(wp.y - 31.9) < 1.4;
float h = lavaHeight(wp.xz, t, amp, sea);
vec2 slope = vec2(lavaHeight(wp.xz + vec2(e, 0.0), t, amp, sea) - h, lavaHeight(wp.xz + vec2(0.0, e), t, amp, sea) - h) / e;
N = normalize(vec3(-slope.x, 1.0, -slope.y));
vec3 V = normalize(cameraPosition - wp);
float lean = dot(normalize(vec3(-slope.x * 2.4, 1.0, -slope.y * 2.4)), V) - V.y;
molten += (lean * 0.40 - clamp(h, -0.6, 0.6) * 0.22) * smoothstep(0.02, 0.15, amp);
}
#endif
molten = saturate(molten);
vec3 c = mix(vec3(0.40, 0.030, 0.002), vec3(1.0, 0.190, 0.008), smoothstep(0.0, 0.50, molten));
c = mix(c, vec3(1.0, 0.52, 0.055), smoothstep(0.55, 1.0, molten));
return linearToSrgb(c);
}
void surfaceMaterial(inout GBufferData g, inout vec3 srgb, float molten, float lightLevel) {
vec2 sp = matSpecular(g.material, srgbToLinear(srgb));
g.smoothness = sp.x;
g.f0 = sp.y;
g.emission = matEmission(g.material, srgb, lightLevel);
if (molten >= 0.0) g.emission = 0.05 + 0.44 * molten * sqrt(molten);
}
float snowHeight(vec2 p) {
vec2 q = vec2(dot(p, vec2(0.88, 0.47)) * 0.60, dot(p, vec2(-0.47, 0.88)) * 0.30);
return noise2(q) * 0.30 + noise2(p * 1.35 + 7.0) * 0.060 + noise2(p * 3.7 + 21.0) * 0.016;
}
vec2 snowDrift(vec2 p, float dist) {
const float E = 0.06;
float h = snowHeight(p);
return vec2(snowHeight(p + vec2(E, 0.0)) - h, snowHeight(p + vec2(0.0, E)) - h) / E
* (1.0 - smoothstep(30.0, 110.0, dist));
}
#if defined RAIN_PUDDLES && defined SURFACE_RIPPLES
float rainCrowns(vec3 wp, vec3 rel) {
float flatDist = max(length(rel.xz), 0.05), dist = length(rel);
vec2 away = rel.xz / flatDist, side = vec2(-away.y, away.x);
float slope = max(-rel.y, 0.05) / flatDist;
float px = dist * 2.0 * gbufferProjectionInverse[1][1] / viewHeight, sum = 0.0;
const float CELL = 0.27;
vec2 last = vec2(1e9);
for (int i = 0; i < 3; i++) {
float back = float(i) * 0.5 * min(0.105 / slope, CELL * 2.0);
vec2 cell = floor((wp.xz - away * back) / CELL);
if (cell == last) continue;
last = cell;
vec3 h = hash33(vec3(cell, 3.0));
float beat = frameTimeCounter * mix(1.7, 2.7, h.x) + h.y * 11.0;
vec3 q = hash33(vec3(cell, floor(beat) * 7.0 + 1.0));
float life = fract(beat) * 2.4;
if (life >= 1.0) continue;
vec2 d = wp.xz - (cell + 0.18 + 0.64 * q.xy) * CELL;
float a = dot(d, away), b = dot(d, side), z = a * slope;
float tall = mix(0.030, 0.095, q.z * q.z) * 4.0 * life * (1.0 - life) + 0.004, wide = mix(0.012, 0.040, q.z) * (0.35 + 0.65 * life);
if (z < -px || z > tall * 1.5 + px || abs(b) > wide * 1.4 + px * 2.0) continue;
float one = 0.0;
for (int j = 0; j < 5; j++) {
float r1 = fract(q.x * 7.3 + float(j) * 0.618), r2 = fract(q.y * 11.7 + float(j) * 0.382), high = tall * mix(0.45, 1.0, r1);
float at = wide * cos((float(j) + 0.15 + 0.7 * r2) * 0.6283), up = saturate(z / high);
float t = sqrt(sqr(mix(0.0038, 0.0016, up)) + px * px * 0.28);
float jet = exp(-sqr((b - at * (0.40 + 0.60 * up)) / t)) * smoothstep(-px, px, z) * (1.0 - smoothstep(high - px, high + px, z)) * mix(0.0038, 0.0016, up) / t;
float tb = sqrt(0.0034 * 0.0034 + px * px * 0.28);
float bead = exp(-(sqr(b - at * 1.12) + sqr(z - high * 1.18)) / (tb * tb)) * sqr(0.0034 / tb) * 1.3;
one = max(one, max(jet * 0.75, bead));
}
one += 0.16 * exp(-sqr(b / (wide * 0.8 + px))) * smoothstep(-px, px, z) * (1.0 - smoothstep(tall * 0.2, tall * 0.8 + px, z));
sum = max(sum, one * (1.0 - life * 0.5));
}
return sum;
}
#endif
void surfaceWeather(inout GBufferData g, inout vec3 srgb, vec3 tint, vec3 wp, float reliefDeep, bool ownRelief) {
int mat = g.material;
float dist = length(wp - cameraPosition);
float dry = 0.0;
if (max(soak, snowCover) > 0.005 && g.skyLight > 0.93) dry = rainRoof(wp - cameraPosition + g.flatNormal * 0.3);
#if defined RAIN_PUDDLES
if (soak > 0.01 && g.skyLight > 0.93 && dry < 0.5 && mat != MAT_LAVA) {
float open = smoothstep(0.935, 0.985, g.skyLight);
if (matIsFoliage(mat)) {
float damp = soak * open;
g.smoothness = mix(g.smoothness, mat == MAT_LEAVES ? 0.50 : 0.36, damp * 0.8);
srgb = max(mix(vec3(luminance(srgb)), srgb, 1.0 + 0.04 * damp), vec3(0.0)) * (1.0 - (reliefDeep < 0.0 ? 0.12 : 0.18) * damp);
} else {
float up = smoothstep(0.55, 0.95, g.flatNormal.y);
float wet = soak * open * mix(0.45, 1.0, up);
float n = noise2(wp.xz * 0.19) * 0.52 + noise2(wp.xz * 0.47 + 5.0) * 0.30 + noise2(wp.xz * 1.6 + 11.0) * 0.18;
bool turf = tint.g > tint.b * 1.12 && tint.g > 0.02 && mat == MAT_DEFAULT;
float level = mix(0.80, turf ? 0.575 : 0.50, puddleFill);
n += saturate(reliefDeep * 3.2) * 0.17 - 0.035 * smoothstep(0.0, 0.06, reliefDeep);
float puddle = smoothstep(level, level + 0.035, n) * up * open * smoothstep(0.02, 0.25, puddleFill);
float shore = smoothstep(level - 0.07, level, n) * up * open * puddleFill;
float dull = 1.0 - saturate(g.emission), porous = (1.0 - smoothstep(0.25, 0.60, g.smoothness)) * dull;
float l = luminance(srgb);
srgb = mix(vec3(l), srgb, 1.0 + 0.16 * wet * porous);
srgb *= mix(1.0, turf ? 0.74 : 0.62, saturate(wet * 0.70 + shore * 0.35) * mix(0.3 * dull, 1.0, porous)) * mix(1.0, 0.66, puddle * dull);
srgb = max(srgb, vec3(0.0));
g.smoothness = mix(g.smoothness, mix(max(g.smoothness, turf ? 0.54 : 0.68), 0.975, puddle), wet);
g.f0 = max(g.f0, mix(0.045 * wet, 0.075, puddle));
g.normal = normalize(mix(g.normal, g.flatNormal, max(puddle, (mat == MAT_PAVED || porous < 0.5 ? 0.86 : 0.45) * wet)));
if (puddle > 0.05 && rainStrength > 0.05 && dist < 28.0) {
vec2 rs = waterRainRipples(waterCoord(wp - cameraPosition), frameTimeCounter) * rainStrength * puddle * (1.0 - smoothstep(14.0, 28.0, dist));
g.normal = normalize(g.normal + vec3(-rs.x, 0.0, -rs.y) * 0.40);
}
if (!turf && up > 0.5 && rainStrength > 0.05 && dist < 22.0 && wp.y < cameraPosition.y && g.emission < 0.2) {
float crown = rainCrowns(wp, wp - cameraPosition) * rainStrength * (1.0 - snowStorm) * open * (1.0 - smoothstep(11.0, 22.0, dist));
srgb = mix(srgb, vec3(0.90, 0.93, 0.96), saturate(crown * 1.5));
g.normal = normalize(mix(g.normal, g.flatNormal, crown));
g.smoothness = mix(g.smoothness, 0.30, crown);
}
}
}
#endif
#if defined SNOW_COVER
if (snowCover > 0.005 && g.skyLight > 0.93 && dry < 0.5 && mat != MAT_SNOW && mat != MAT_WATER_PLANT && mat != MAT_LAVA && g.emission < 0.2) {
float open = smoothstep(0.935, 0.985, g.skyLight);
open *= mix(1.0, smoothstep(72.0, 92.0, wp.y), smoothstep(112.0, 150.0, cameraPosition.y) * (1.0 - winterSnow));
open *= 1.0 - smoothstep(0.74, 0.90, g.blockLight);
vec3 an = abs(g.flatNormal);
vec2 sc = an.y > 0.5 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
bool leaf = mat == MAT_LEAVES;
bool lip = an.y < 0.5 && mat == MAT_DEFAULT && tint.g > tint.b * 1.12 && tint.g > 0.02;
float catches = lip ? 1.0 : smoothstep(0.35, 0.80, g.flatNormal.y);
if (leaf) catches = mix(0.50, 1.0, saturate(g.flatNormal.y));
else if (mat == MAT_VINE) catches = 0.40;
else if (matIsFoliage(mat)) catches = reliefDeep < 0.0 ? mix(0.42, 1.0, -reliefDeep) : mix(0.34, 0.72, fract(wp.y + 0.001));
float n = noise2(sc * 1.7 + 3.0) * 0.40 + noise2(sc * 5.3 + 9.0) * 0.32 + noise2(sc * 0.21) * 0.28;
n -= saturate(reliefDeep * 3.0) * 0.30 * step(0.5, an.y);
float cover = smoothstep(0.0, 0.20, snowCover * 1.30 * catches * mix(0.40, 1.0, open) - n) * smoothstep(0.0, 0.30, open);
if (cover > 0.0) {
float grain = 0.955 + 0.045 * noise2(sc * 31.0);
srgb = mix(srgb, vec3(0.885, 0.912, 0.950) * grain, cover);
g.smoothness = mix(g.smoothness, 0.30, cover);
g.normal = normalize(mix(g.normal, g.flatNormal, cover * 0.8));
g.ao = mix(g.ao, 1.0, cover * 0.4);
if (an.y > 0.5 && !matIsFoliage(mat)) {
vec2 wave = snowDrift(wp.xz, dist) * cover;
g.normal = normalize(g.normal - vec3(wave.x, 0.0, wave.y));
}
if (cover > 0.5) { g.material = MAT_SNOW; g.f0 = 0.02; }
}
}
#endif
if (mat == MAT_SNOW && !ownRelief && g.flatNormal.y > 0.5) {
vec2 wave = snowDrift(wp.xz, dist);
g.normal = normalize(g.normal - vec3(wave.x, 0.0, wave.y));
}
}
#if defined SHORE_ON && defined SURFACE_SHORE
void surfaceShore(inout GBufferData g, inout vec3 srgb, vec3 wp) {
vec3 p = wp - cameraPosition;
float fade = shoreFade(p.xz);
if (fade <= 0.0 || g.skyLight < 0.5 || !surfNear()) return;
float level = abs(shoreTexel(p.xz - g.flatNormal.xz * 0.3).b) - 1000.0;
if (level < -900.0 || abs(wp.y - (level + 1.0)) > 2.5) return;
float d = 0.5 - shoreDistance(p.xz - g.flatNormal.xz * 0.3);
if (d < -1.2 || d > 14.0) return;
float size = surfSize(shorePage(p.xz, 0).g);
if (size <= 0.0) return;
float over = wp.y - (level + 1.0);
float wet = 0.0;
if (g.flatNormal.y > 0.6) {
if (abs(over) > 0.14) return;
wet = surfWet(p.xz, d, frameTimeCounter) * fade;
} else if (g.flatNormal.y > -0.3 && over < 1.6) {
float climb = (0.12 + 0.75 * surfTall(size)) * (0.75 + 0.5 * noise2(vec2(wp.x + wp.z, 3.0) * 0.9)) - 0.1;
Shore s = shoreAt(p.xz - g.flatNormal.xz * 0.3);
vec3 share = swellShare();
float most = 0.0;
for (int k = 0; k < 3; k++) most = max(most, swellHere(s, k, share, dot(s.n, SWELL_DIR[k])));
climb *= mix(0.25, 1.0, most);
wet = fade * (1.0 - smoothstep(climb - 0.25, climb, over)) * (1.0 - smoothstep(0.5, 1.4, d)) * 0.9;
}
if (wet <= 0.0) return;
float porous = 1.0 - smoothstep(0.25, 0.60, g.smoothness);
float l = luminance(srgb);
srgb = max(mix(vec3(l), srgb, 1.0 + 0.22 * wet * porous), vec3(0.0)) * mix(1.0, 0.76, wet * mix(0.3, 1.0, porous));
g.smoothness = mix(g.smoothness, max(g.smoothness, 0.80), smoothstep(0.35, 1.0, wet));
g.f0 = max(g.f0, 0.030 * wet);
g.normal = normalize(mix(g.normal, g.flatNormal, 0.65 * wet));
}
#endif
uniform sampler2D gtexture;
#if defined WORLD_OVERWORLD && defined GRASS_REACTS && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define GRASS_LIVING
#endif
#ifdef GRASS_LIVING
#ifdef GRASS_WRITER
layout(r32ui) uniform uimage2D bodyImg;
#endif
#endif
uniform sampler3D turfTex;
const float TURF_DEEP = 0.11;
vec4 grassTurf(vec2 p, vec3 v, vec3 sun, float pixel, out float lit) {
float z = (clamp(log2(max(pixel * 150.0, 1.0)), 0.0, 3.0) + 0.5) * 0.25;
vec2 slide = v.xz / max(-v.y, 0.20) * TURF_DEEP;
float lo = 0.0, hi = 1.0;
int n = pixel < 0.0075 ? 9 : 4;
for (int i = 0; i < n; i++) {
float d = (float(i) + 0.5) / float(n);
if (textureLod(turfTex, vec3((p + slide * d) * 0.5, z), 0.0).r > 1.0 - d) { hi = d; break; }
lo = d;
}
for (int i = 0; i < 2; i++) {
float d = 0.5 * (lo + hi);
if (textureLod(turfTex, vec3((p + slide * d) * 0.5, z), 0.0).r > 1.0 - d) hi = d; else lo = d;
}
p += slide * hi;
vec4 q = textureLod(turfTex, vec3(p * 0.5, z), 0.0);
float over = textureLod(turfTex, vec3((p + sun.xz / max(sun.y, 0.30) * TURF_DEEP * 0.30) * 0.5, z), 0.0).r - q.r - 0.22;
lit = 1.0 - 0.75 * smoothstep(0.0, 0.40, over);
return q;
}
#define CARVE_READER
#if defined LABPBR && defined PARALLAX && defined IRIS_FEATURE_CUSTOM_IMAGES
#define WEAR
#endif
#ifdef WEAR
const float WEAR_REACH = 60.0;
int wearSide(vec3 n) {
vec3 a = abs(n);
return a.x > max(a.y, a.z) ? (n.x > 0.0 ? 0 : 1) : (a.y > a.z ? (n.y > 0.0 ? 2 : 3) : (n.z > 0.0 ? 4 : 5));
}
ivec3 wearCell(ivec3 block, int side) { return ivec3(block.x & 127, block.y & 63, (block.z & 127) + 128 * side); }
void wearAxes(int side, out vec3 a, out vec3 b) {
a = side < 2 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
b = side == 2 || side == 3 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
}
uint wearPose(int side, vec3 T, vec3 B) {
vec3 a, b;
wearAxes(side, a, b);
bool turned = abs(dot(T, b)) > abs(dot(T, a));
return (turned ? 1u : 0u) | (dot(T, turned ? b : a) < 0.0 ? 2u : 0u) | (dot(B, turned ? a : b) < 0.0 ? 4u : 0u);
}
uint wearPoseOf(uint e) { return (e >> 25) & 7u; }
void wearSteps(uint e, int side, out ivec3 across, out ivec3 down) {
vec3 a, b;
wearAxes(side, a, b);
uint pose = wearPoseOf(e);
bool turned = (pose & 1u) != 0u;
across = ivec3(turned ? b : a) * ((pose & 2u) != 0u ? -1 : 1);
down = ivec3(turned ? a : b) * ((pose & 4u) != 0u ? -1 : 1);
}
ivec2 wearCorner(uint e) { return ivec2(int(e & 2047u), int((e >> 11) & 2047u)) << 4; }
int wearSize(uint e) { return 16 << int((e >> 22) & 7u); }
bool wearSame(uint e, uint f) { return (e >> 22) == (f >> 22); }
uniform usampler3D wearTex;
uint wearAt(ivec3 block, int side) { return texelFetch(wearTex, wearCell(block, side), 0).r; }
#ifdef WEAR_WRITER
layout(r32ui) uniform writeonly uimage3D wearImg;
#endif
#endif
#if defined RELIEF && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define CARVED
#endif
#ifdef CARVED
const int CARVE_DIR = 1024;
const int CARVE_SLOTS = 2048;
const float CARVE_PX = 60.0;
const vec2 CARVE_SHEET = vec2(4096.0, 2048.0);
ivec2 carveSlotAt(int slot) { return ivec2(slot & 63, slot >> 6); }
int carveShift(ivec2 atlas) { int m = max(atlas.x, atlas.y); return m > 16384 ? 5 : (m > 8192 ? 4 : (m > 4096 ? 3 : 2)); }
int carveSize(uvec4 s) { return int(s.y & 4095u); }
int carveHand(uvec4 s) { return int((s.y >> 12) & 15u); }
uint carveMode(uvec4 s) { return (s.y >> 20) & 3u; }
const int CARVE_NONE = 0, CARVE_CUT = 1, CARVE_RUBBLE = 2, CARVE_BRICK = 3, CARVE_WOOD = 4, CARVE_BARK = 5, CARVE_SMOOTH = 6, CARVE_ROUGH = 7, CARVE_LOOSE = 8, CARVE_ORE = 9;
int carveKind(float id, int m) {
int i = int(id + 0.5);
if (i == 10246) return CARVE_RUBBLE;
if (i == 10247) return CARVE_BRICK;
if (i == 10121) return CARVE_BARK;
if (m == MAT_MASONRY) return CARVE_CUT;
if (m == MAT_WOOD) return CARVE_WOOD;
if (m == MAT_POLISHED || m == MAT_METAL || m == MAT_GEM) return CARVE_SMOOTH;
if (m == MAT_SAND || m == MAT_SNOW || m == MAT_CLOTH || m == MAT_PAVED) return CARVE_LOOSE;
if (m == MAT_ORE) return CARVE_ORE;
if (m == MAT_DEFAULT) return CARVE_ROUGH;
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
if (m == MAT_MAGMA) return CARVE_SMOOTH;
#endif
return CARVE_NONE;
}
float carveDepth(int k) {
const float D[10] = float[10](0.0, 0.056, 0.074, 0.050, 0.030, 0.064, 0.018, 0.040, 0.018, 0.044);
return D[clamp(k, 0, 9)];
}
uniform usampler2D carveDirTex;
uniform usampler2D carveSlotTex;
#ifdef CARVE_ASKER
layout(r32ui) coherent uniform uimage2D carveDirImg;
layout(rgba32ui) coherent uniform uimage2D carveSlotImg;
#endif
uniform sampler2D carveTex;
int carveBook(ivec2 atlas, ivec2 corner, int n, out int slot, out float top) {
slot = -1;
top = 1.0;
ivec2 cell = (corner + n / 2) >> carveShift(atlas);
if (any(greaterThanEqual(cell, ivec2(CARVE_DIR)))) return -1;
uint e = texelFetch(carveDirTex, cell, 0).r;
if (e == 0u || e > uint(CARVE_SLOTS)) return -1;
uvec4 s = texelFetch(carveSlotTex, carveSlotAt(int(e) - 1), 0);
if ((s.z & 255u) == 0u || carveSize(s) != n || s.x != (uint(corner.x) | uint(corner.y) << 16)) return -1;
slot = int(e) - 1;
top = float(s.z & 255u) / 255.0;
return int(carveMode(s));
}
int carveOfNormals(ivec2 atlas, ivec2 corner, int n) {
int slot;
float top;
return carveBook(atlas, corner, n, slot, top) == 2 ? slot : -1;
}
void carveFind(ivec2 atlas, vec4 sprite, out vec4 at, out vec4 rect) {
at = vec4(0.0);
rect = vec4(0.0, 0.0, 1.0, 1.0);
vec2 size = vec2(atlas), lo = sprite.xy * size, hi = sprite.zw * size;
ivec2 cell = ivec2(0.5 * (lo + hi)) >> carveShift(atlas);
if (any(greaterThanEqual(cell, ivec2(CARVE_DIR)))) return;
uint e = texelFetch(carveDirTex, cell, 0).r;
if (e == 0u || e > texelFetch(carveDirTex, ivec2(1 + ((frameCounter + 1) & 1), CARVE_DIR), 0).r) return;
uvec4 s = texelFetch(carveSlotTex, carveSlotAt(int(e) - 1), 0);
vec2 corner = vec2(float(s.x & 65535u), float(s.x >> 16));
float n = float(carveSize(s));
if ((s.z & 255u) == 0u || carveMode(s) != 0u || any(lessThan(lo, corner - 0.4)) || any(greaterThan(hi, corner + n + 0.4))) return;
int kind = carveHand(s);
at = vec4((vec2(carveSlotAt(int(e) - 1)) * 64.0 + 2.0) / CARVE_SHEET, carveDepth(kind) * float(s.z & 255u) / 255.0, 1.0 + float(kind));
rect = vec4(corner, corner + n) / size.xyxy;
}
uniform sampler2D carveHor;
float carveAt(vec2 slot, vec2 q) { return textureLod(carveTex, slot + fract(q) * (CARVE_PX / CARVE_SHEET), 0.0).r; }
float carveRay(vec2 slot, vec2 q, vec2 slide) {
vec2 P = fract(q) * CARVE_PX - 0.5;
ivec2 c = ivec2(floor(P));
vec2 f = P - vec2(c), dir = slide * CARVE_PX, inv = 1.0 / max(abs(dir), vec2(1e-6));
c = (c + 60) % 60;
ivec2 way = ivec2(dir.x >= 0.0 ? 1 : -1, dir.y >= 0.0 ? 1 : -1);
float d = 0.0;
int cells = int(min(abs(dir.x) + abs(dir.y) + 3.0, 64.0));
for (int i = 0; i < cells; i++) {
vec4 g = textureGather(carveTex, slot + (vec2(c) + 1.0) / CARVE_SHEET, 0);
float A = g.w, B = g.z - g.w, C = g.x - g.w, E = g.y - g.z - g.x + g.w;
float p0 = A + B * f.x + C * f.y + E * f.x * f.y - (1.0 - d);
if (p0 >= 0.0) return d;
float p1 = B * dir.x + C * dir.y + E * (f.x * dir.y + f.y * dir.x) + 1.0, p2 = E * dir.x * dir.y;
vec2 te = mix(f, 1.0 - f, step(vec2(0.0), dir)) * inv;
float leave = max(min(te.x, te.y), 0.0), left = 1.0 - d, t = min(leave, left), disc = p1 * p1 - 4.0 * p2 * p0;
if (disc >= 0.0) {
float s = sqrt(disc), k = -0.5 * (p1 + (p1 >= 0.0 ? s : -s)), r = 1e9;
if (abs(p2) > 1e-8 && k / p2 >= 0.0) r = k / p2;
if (abs(k) > 1e-12 && p0 / k >= 0.0) r = min(r, p0 / k);
if (r <= t * 1.0001 + 1e-6) return min(d + r, 1.0);
}
if (left <= leave) return 1.0;
d += t;
if (te.x < te.y) { c.x = (c.x + way.x + 60) % 60; f = vec2(way.x > 0 ? 0.0 : 1.0, f.y + dir.y * t); }
else { c.y = (c.y + way.y + 60) % 60; f = vec2(f.x + dir.x * t, way.y > 0 ? 0.0 : 1.0); }
}
return d;
}
vec2 carveLight(vec2 slot, vec2 q, vec3 l, float D) {
vec2 at = slot + fract(q) * (CARVE_PX / CARVE_SHEET);
vec4 a = textureLod(carveHor, vec2(at.x, 0.5 * at.y), 0.0), b = textureLod(carveHor, vec2(at.x, 0.5 * at.y + 0.5), 0.0);
a *= a;
b *= b;
float s[8] = float[8](a.x, a.y, a.z, a.w, b.x, b.y, b.z, b.w), k = CARVE_PX * D;
vec4 u = 1.0 / (1.0 + k * k * a * a), v = 1.0 / (1.0 + k * k * b * b);
float sky = (dot(u, vec4(1.0)) + dot(v, vec4(1.0))) * 0.125, sun = 1.0;
if (l.z > 0.02) {
float f = atan(l.y, l.x) * (4.0 / PI);
f += f < 0.0 ? 8.0 : 0.0;
int i = int(f) & 7;
float edge = k * mix(s[i], s[(i + 1) & 7], fract(f)), high = l.z / max(length(l.xy), 1e-3);
sun = smoothstep(0.75 * edge - 0.02, 1.30 * edge + 0.04, high);
}
return vec2(sun, sky);
}
vec2 carveSlope(vec2 slot, vec2 q, float wide) {
float e = max(wide, 0.85) / CARVE_PX;
vec2 a = vec2(carveAt(slot, q + vec2(e, 0.0)) - carveAt(slot, q - vec2(e, 0.0)), carveAt(slot, q + vec2(0.0, e)) - carveAt(slot, q - vec2(0.0, e)));
return a / (2.0 * e);
}
float carveOpen(vec2 slot, vec2 q) { return textureLod(carveTex, slot + fract(q) * (CARVE_PX / CARVE_SHEET), 0.0).g; }
#endif
#ifdef CARVED
#define CARVED_FACES
#endif
in vec4 vUvLight;
in vec4 vTint;
in vec4 vBladeTurf;
in vec4 vNormalMove;
in vec4 vPlaceMove;
in vec4 vGreenMove;
flat in vec4 vWhoWhat;
#define vUv vUvLight.xy
#define vLight vUvLight.zw
#define vColor vTint
#define vBlade vBladeTurf.xy
#define vTurf vBladeTurf.zw
#define vNormal vNormalMove.xyz
#define vWorldPos vPlaceMove.xyz
#define vGreen vGreenMove.xyz
#define vMove vec3(vNormalMove.w, vPlaceMove.w, vGreenMove.w)
#define vWho vWhoWhat.xy
#define vMaterial int(vWhoWhat.z + 0.5)
#define vLightLevel vWhoWhat.w
vec4 vTangent;
flat in vec4 vSprite;
#ifdef GB_PIECES
vec4 gSprite;
#define vSprite gSprite
#endif
#ifdef LABPBR
uniform sampler2D normals;
uniform sampler2D specular;
float mapShine(float a, vec2 uv) {
if (a <= 0.004 || a >= 0.998) return 0.0;
vec4 e = textureGather(specular, uv, 3);
e *= vec4(lessThan(e, vec4(0.998)));
vec2 q = fract(uv * vec2(textureSize(specular, 0)) - 0.5);
return mix(mix(e.w, e.z, q.x), mix(e.x, e.y, q.x), q.y);
}
#endif
uniform float alphaTestRef;
#if defined GB_ALBEDO_ONLY
/* RENDERTARGETS: 2 */
layout(location = 0) out vec4 out2;
#else
/* RENDERTARGETS: 1,2,3,9 */
layout(location = 0) out vec4 out1;
layout(location = 1) out vec4 out2;
layout(location = 2) out vec4 out3;
layout(location = 3) out vec4 out9;
vec4 swayCode() {
if (dot(vMove, vMove) < 1e-12) return vec4(0.0);
vec3 p = vWorldPos - cameraPosition, q = p + (cameraPosition - previousCameraPosition);
vec4 a = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(q, 1.0)), b = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(q - vMove, 1.0));
if (min(a.w, b.w) < 0.05) return vec4(0.0);
return vec4(saturate((b.xy / b.w - a.xy / a.w) * (0.5 * SWAY_SCALE) + 0.5), saturate(length(p) / 512.0), 1.0);
}
#endif
#if defined GB_TERRAIN && defined PARALLAX
#define BEHIND
#ifndef BEHIND_LEAST
#define BEHIND_LEAST 1e-7
#endif
vec4 behindCode(vec3 behind) {
if (dot(behind, behind) < BEHIND_LEAST) return vec4(0.0);
vec3 p = vWorldPos - cameraPosition, q = p + (cameraPosition - previousCameraPosition);
vec4 a = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(q, 1.0)), b = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(q + behind, 1.0));
if (min(a.w, b.w) < 0.05) return vec4(0.0);
return vec4(saturate((b.xy / b.w - a.xy / a.w) * (0.5 * SWAY_SCALE) + 0.5), saturate(length(p) / 512.0), 0.4);
}
#endif
float finerBy(int mat) {
#ifdef TAA
return matIsFoliage(mat) ? 0.50 : 0.66;
#else
return 1.0;
#endif
}
#if defined GB_TERRAIN && defined LABPBR && defined PARALLAX
#define USE_PARALLAX
#ifdef VOXEL_LIGHT
uniform usampler3D voxelTex;
#endif
#include "/lib/settings.glsl"
#if DEPTHER_MODEL == 16
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#elif DEPTHER_MODEL == 13
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 1.50
#define DEP_NET_METAL
#elif DEPTHER_MODEL == 14
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#elif DEPTHER_MODEL == 11
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#elif DEPTHER_MODEL == 12
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#elif DEPTHER_MODEL == 10
#else
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 1.50
#define DEP_NET_METAL
#endif
#ifndef PACK_GRID
#define PACK_GRID 64.0
#endif
#ifndef PACK_SEEN
#define PACK_SEEN 0.25
#endif
#ifndef PACK_NEAR
#define PACK_NEAR 1.0
#endif
#ifndef PACK_CELLS
#define PACK_CELLS 96
#endif
struct Worn {
ivec2 corner, size;
uint entry;
ivec3 block, across, down;
int side;
};
struct Relief {
ivec2 ext;
int level;
int slot;
float start;
Worn w;
};
Worn wornHere(vec4 sprite, vec2 atlas, vec3 p, vec3 n, vec3 T, vec3 B) {
Worn w;
w.corner = ivec2(sprite.xy * atlas + 0.5);
w.size = max(ivec2((sprite.zw - sprite.xy) * atlas + 0.5), ivec2(1));
w.entry = 0u;
w.block = w.across = w.down = ivec3(0);
w.side = 0;
#ifdef WEAR
if (dot(p, p) < sqr(WEAR_REACH) && maxOf(abs(n)) > 0.999) {
w.side = wearSide(n);
w.block = cameraPositionInt + ivec3(floor(p + cameraPositionFract - n * 0.03));
uint e = wearAt(w.block, w.side);
if (e != 0u && wearCorner(e) == w.corner && wearSize(e) == w.size.x && w.size.x == w.size.y && wearPoseOf(e) == wearPose(w.side, T, B)) {
w.entry = e;
wearSteps(e, w.side, w.across, w.down);
}
}
#endif
return w;
}
ivec2 wornTexel(Worn w, ivec2 c, ivec2 ext, out ivec2 corner) {
corner = w.corner;
if (all(greaterThanEqual(c, ivec2(0))) && all(lessThan(c, ext))) return c;
ivec2 d = ivec2(floor(vec2(c) / vec2(ext)));
#ifdef WEAR
if (w.entry != 0u) {
uint e = wearAt(w.block + w.across * d.x + w.down * d.y, w.side);
if (!wearSame(e, w.entry)) {
c = ivec2(c.x < 0 ? -1 - c.x : (c.x >= ext.x ? 2 * ext.x - 1 - c.x : c.x), c.y < 0 ? -1 - c.y : (c.y >= ext.y ? 2 * ext.y - 1 - c.y : c.y));
return clamp(c, ivec2(0), ext - 1);
}
corner = wearCorner(e);
}
#endif
return c - d * ext;
}
Relief packRelief(Worn w, float fine, float lot, bool own, int slot, float top) {
Relief r;
r.w = w;
r.start = 1.0 - top;
r.slot = -1;
r.level = 0;
if (own) {
float least = log2(max(float(max(w.size.x, w.size.y)) / PACK_GRID, 1.0));
r.level = int(clamp(max(least, log2(max(fine, 1e-4))) + lot, least, max(least, 4.0)));
while (r.level > 0 && (min(w.size.x, w.size.y) >> r.level) < 4) r.level--;
if (r.level > 0 && textureSize(normals, r.level).x == 0) r.level = 0;
r.ext = w.size >> r.level;
} else {
r.level = int(clamp(log2(max(fine * 64.0 / float(w.size.x), 1e-4)) + lot, 0.0, 2.0));
r.ext = ivec2(64 >> r.level);
r.slot = slot;
}
return r;
}
float packTexel(Relief r, ivec2 c) {
ivec2 at;
c = wornTexel(r.w, c, r.ext, at);
if (r.slot < 0) return texelFetch(normals, (at >> r.level) + c, r.level).a;
#if defined CARVED && defined CARVE_READER
int s = at == r.w.corner ? r.slot : carveOfNormals(textureSize(gtexture, 0), at, r.w.size.x);
c += carveSlotAt(s < 0 ? r.slot : s) * 64;
vec2 v = r.level == 0 ? texelFetch(carveTex, c, 0).rg : texelFetch(carveHor, r.level == 1 ? c : c + ivec2(32, 0), 0).rg;
return (v.x * 256.0 + v.y) / 257.0;
#else
return 1.0;
#endif
}
vec2 packSlope(Relief r, vec2 q, vec2 e) {
vec2 slope = vec2(0.0);
for (int k = 0; k < 16; k++) {
float side = (k & 4) == 0 ? 1.0 : -1.0;
bool u = (k & 8) == 0;
vec2 p = (q + (u ? vec2(e.x * side, 0.0) : vec2(0.0, e.y * side))) * vec2(r.ext) - 0.5, i = floor(p), f = p - i;
ivec2 o = ivec2(k & 1, (k >> 1) & 1);
float h = packTexel(r, ivec2(i) + o) * (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) * side;
if (u) slope.x += h; else slope.y += h;
}
return slope / (2.0 * e);
}
struct NetSpot { float rough, metal, glow; vec2 n; };
#if defined CARVED && defined CARVE_READER
void netTexel(Relief r, ivec2 c, float w, inout NetSpot s) {
ivec2 at;
c = wornTexel(r.w, c, ivec2(64), at);
int slot = at == r.w.corner ? r.slot : carveOfNormals(textureSize(gtexture, 0), at, r.w.size.x);
if (slot < 0 || (slot != r.slot && ((texelFetch(carveSlotTex, carveSlotAt(slot), 0).y >> 22) & 1u) == 0u)) slot = r.slot;
vec4 v = texelFetch(carveHor, c + carveSlotAt(slot) * 64 + ivec2(0, 2048), 0);
float metal = step(0.501, v.r);
s.rough += w * clamp((v.r - 0.502 * metal) / 0.498, 0.0, 1.0);
s.metal += w * metal;
s.glow += w * v.g;
s.n += w * (v.ba * 2.0 - 1.0);
}
NetSpot netSpot(Relief r, vec2 q) {
NetSpot s = NetSpot(0.0, 0.0, 0.0, vec2(0.0));
vec2 p = q * 64.0 - 0.5, i = floor(p), f = p - i;
ivec2 c = ivec2(i);
netTexel(r, c, (1.0 - f.x) * (1.0 - f.y), s);
netTexel(r, c + ivec2(1, 0), f.x * (1.0 - f.y), s);
netTexel(r, c + ivec2(0, 1), (1.0 - f.x) * f.y, s);
netTexel(r, c + ivec2(1, 1), f.x * f.y, s);
return s;
}
#endif
float packLot(Relief r, vec2 q, vec2 lot) { return packTexel(r, ivec2(floor(q * vec2(r.ext) - 0.5 + lot))); }
#define PACK_STEP(g, r, c, acrossU, way) { ivec2 on = acrossU ? ivec2(way.x > 0 ? 1 : 0, 0) : ivec2(0, way.y > 0 ? 1 : 0), by = acrossU ? ivec2(0, 1) : ivec2(1, 0); float g0 = packTexel(r, c + on), g1 = packTexel(r, c + on + by); g = acrossU ? (way.x > 0 ? vec4(g.y, g0, g.w, g1) : vec4(g0, g.x, g1, g.z)) : (way.y > 0 ? vec4(g.z, g.w, g0, g1) : vec4(g0, g1, g.x, g.y)); }
float packRay(Relief r, vec2 q, vec2 slide) {
vec2 n = vec2(r.ext), dir = slide * n, P = q * n - 0.5 + dir * r.start, inv = 1.0 / max(abs(dir), vec2(1e-6));
ivec2 c = ivec2(floor(P)), way = ivec2(dir.x >= 0.0 ? 1 : -1, dir.y >= 0.0 ? 1 : -1);
vec2 f = P - vec2(c);
vec4 g = vec4(0.0);
float d = r.start;
int cells = int(min((abs(dir.x) + abs(dir.y)) * (1.0 - d) + 3.0, float(PACK_CELLS)));
c.x -= 2 * way.x;
bool acrossU = true;
for (int i = -2; ; i++) {
if (i < 0) c.x += way.x;
else {
float B = g.y - g.x, C = g.z - g.x, E = g.w - g.y - g.z + g.x;
float p0 = g.x + B * f.x + C * f.y + E * f.x * f.y - (1.0 - d);
if (p0 >= 0.0) return d;
float p1 = B * dir.x + C * dir.y + E * (f.x * dir.y + f.y * dir.x) + 1.0, p2 = E * dir.x * dir.y;
vec2 te = mix(f, 1.0 - f, step(vec2(0.0), dir)) * inv;
float leave = max(min(te.x, te.y), 0.0), left = 1.0 - d, t = min(leave, left), disc = p1 * p1 - 4.0 * p2 * p0;
if (disc >= 0.0) {
float s = sqrt(disc), k = -0.5 * (p1 + (p1 >= 0.0 ? s : -s)), e = 1e9;
if (abs(p2) > 1e-8 && k / p2 >= 0.0) e = k / p2;
if (abs(k) > 1e-12 && p0 / k >= 0.0) e = min(e, p0 / k);
if (e <= t * 1.0001 + 1e-6) return min(d + e, 1.0);
}
if (left <= leave) return 1.0;
d += t;
if (i + 1 >= cells) break;
acrossU = te.x < te.y;
if (acrossU) { f = vec2(way.x > 0 ? 0.0 : 1.0, f.y + dir.y * t); c.x += way.x; }
else { f = vec2(f.x + dir.x * t, way.y > 0 ? 0.0 : 1.0); c.y += way.y; }
}
PACK_STEP(g, r, c, acrossU, way)
}
return d;
}
float packSun(Relief r, vec2 q, float deep, vec2 run, float D) {
vec2 n = vec2(r.ext), P = q * n - 0.5, dir = run * n, inv = 1.0 / max(abs(dir), vec2(1e-6));
ivec2 c = ivec2(floor(P)), way = ivec2(dir.x >= 0.0 ? 1 : -1, dir.y >= 0.0 ? 1 : -1);
vec2 f = P - vec2(c);
vec4 g = vec4(0.0);
float h0 = 1.0 - r.start - deep, up = 0.0, lit = 1.0, far_ = length(run);
int cells = int(min(abs(dir.x) + abs(dir.y) + 2.0, 28.0));
c.x -= 2 * way.x;
bool acrossU = true;
for (int i = -2; i < cells; i++) {
if (i < 0) c.x += way.x;
else {
vec2 te = mix(f, 1.0 - f, step(vec2(0.0), dir)) * inv;
float t = max(min(te.x, te.y), 0.0);
up += t;
if (up >= 1.0) break;
acrossU = te.x < te.y;
f = acrossU ? vec2(way.x > 0 ? 1.0 : 0.0, f.y + dir.y * t) : vec2(f.x + dir.x * t, way.y > 0 ? 1.0 : 0.0);
float over = (mix(mix(g.x, g.y, f.x), mix(g.z, g.w, f.x), f.y) - h0 - deep * up) * D;
lit = min(lit, 1.0 - over / (0.0030 + 0.10 * far_ * up));
if (lit <= 0.0) return 0.0;
if (acrossU) { f.x = 1.0 - f.x; c.x += way.x; } else { f.y = 1.0 - f.y; c.y += way.y; }
}
PACK_STEP(g, r, c, acrossU, way)
}
return min(lit, 1.0);
}
vec2 packLight(Relief r, vec2 q, float deep, vec3 l, float D, vec2 lot) {
float h0 = 1.0 - deep, sky = 0.0;
float sun = l.z > 0.02 && deep - r.start > 0.004 ? packSun(r, q, deep - r.start, l.xy / max(l.z, 0.09) * (D * (deep - r.start)), D) : 1.0;
for (int i = 0; i < 5; i++) {
float a = (float(i) + lot.y) * (TAU / 5.0);
vec2 o = vec2(cos(a), sin(a)), k = fract(lot.yx + float(i) * vec2(0.5698, 0.7549));
float up = 0.0;
for (int j = 0; j < 2; j++) { float w = j == 0 ? 0.020 : 0.065; up = max(up, (packLot(r, q + o * w, j == 0 ? k : k.yx) - h0) / w); }
sky += 1.0 / (1.0 + sqr(up * D));
}
return vec2(sun, sky * 0.2);
}
const float PACK_PHOTO = 48.0;
vec4 packSmooth(sampler2D s, Worn w, vec2 q) {
vec2 p = q * vec2(w.size) - 0.5, i = floor(p), f = p - i;
vec4 wx = vec4(((-0.5 * f.x + 1.0) * f.x - 0.5) * f.x, (1.5 * f.x - 2.5) * f.x * f.x + 1.0, ((-1.5 * f.x + 2.0) * f.x + 0.5) * f.x, (0.5 * f.x - 0.5) * f.x * f.x);
vec4 wy = vec4(((-0.5 * f.y + 1.0) * f.y - 0.5) * f.y, (1.5 * f.y - 2.5) * f.y * f.y + 1.0, ((-1.5 * f.y + 2.0) * f.y + 0.5) * f.y, (0.5 * f.y - 0.5) * f.y * f.y);
vec4 c = vec4(0.0), lowest = vec4(1.0), highest = vec4(0.0);
for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) {
ivec2 at, k = wornTexel(w, ivec2(i) + ivec2(x - 1, y - 1), w.size, at);
vec4 t = texelFetch(s, at + k, 0);
c += t * (wx[x] * wy[y]);
if ((x == 1 || x == 2) && (y == 1 || y == 2)) { lowest = min(lowest, t); highest = max(highest, t); }
}
return clamp(c, lowest, highest);
}
vec4 packEven(sampler2D s, Worn w, vec2 q) {
vec2 p = q * vec2(w.size) - 0.5, i = floor(p), f = p - i;
vec4 c = vec4(0.0);
for (int k = 0; k < 4; k++) {
ivec2 o = ivec2(k & 1, k >> 1), at, t = wornTexel(w, ivec2(i) + o, w.size, at);
c += texelFetch(s, at + t, 0) * ((o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y));
}
return c;
}
bool faceEnds(Worn w, vec3 p, vec3 n, vec3 side) {
#if defined VOXEL_LIGHT && defined WEAR
if (w.entry == 0u) return false;
ivec3 s = ivec3(round(side)), o = ivec3(round(n));
if (wearAt(w.block + s, w.side) != 0u) return false;
vec3 c = voxelCoord(p - n * 0.03);
ivec3 here = ivec3(floor(c));
if (!insideVoxels(c - 2.0) || !insideVoxels(c + 2.0) || voxelKind(texelFetch(voxelTex, here, 0).r) < VOX_SOLID) return false;
return voxelKind(texelFetch(voxelTex, here + s, 0).r) < VOX_SOLID && voxelKind(texelFetch(voxelTex, here + s + o, 0).r) < VOX_SOLID;
#else
return false;
#endif
}
#endif
vec2 gSpan = vec2(1.0);
vec4 faceTangent() {
vec3 a = dFdx(vWorldPos - cameraPosition), b = dFdy(vWorldPos - cameraPosition);
vec2 c = dFdx(vUv), d = dFdy(vUv);
vec3 T = a * d.y - b * c.y, B = b * c.x - a * d.x;
float e = c.x * d.y - d.x * c.y, s = e < 0.0 ? -1.0 : 1.0;
gSpan = vec2(length(T), length(B)) / max(abs(e), 1e-20);
return vec4(T * s / max(length(T), 1e-12), dot(cross(vNormal, T), B) < 0.0 ? -1.0 : 1.0);
}
#if defined GB_TERRAIN && defined RELIEF
float reliefHeight(ivec2 t, float hole) {
vec4 c = texelFetch(gtexture, t, 0);
return c.a < 0.1 ? hole : dot(c.rgb, vec3(0.299, 0.587, 0.114));
}
vec3 textureRelief(vec2 uv) {
vec2 size = vec2(textureSize(gtexture, 0));
vec2 p = uv * size;
float footprint = maxOf(max(abs(dFdx(p)), abs(dFdy(p))));
float fade = 1.0 - smoothstep(0.30, 0.85, footprint);
if (fade <= 0.0) return vec3(0.0);
ivec2 lo = ivec2(floor(vSprite.xy * size + 0.01));
ivec2 hi = ivec2(ceil(vSprite.zw * size - 0.01)) - 1;
ivec2 t = clamp(ivec2(floor(p)), lo, hi);
vec2 f = p - vec2(t);
float h0 = reliefHeight(t, 0.5);
float hole = h0 - 0.22;
ivec2 far_ = ivec2(hi.x - lo.x >= 15 ? hi.x : t.x, hi.y - lo.y >= 15 ? hi.y : t.y), near_ = ivec2(hi.x - lo.x >= 15 ? lo.x : t.x, hi.y - lo.y >= 15 ? lo.y : t.y);
float hl = reliefHeight(ivec2(t.x > lo.x ? t.x - 1 : far_.x, t.y), hole);
float hr = reliefHeight(ivec2(t.x < hi.x ? t.x + 1 : near_.x, t.y), hole);
float hu = reliefHeight(ivec2(t.x, t.y > lo.y ? t.y - 1 : far_.y), hole);
float hd = reliefHeight(ivec2(t.x, t.y < hi.y ? t.y + 1 : near_.y), hole);
const float B = 0.46;
vec2 a = smoothstep(vec2(B), vec2(0.0), f);
vec2 b = smoothstep(vec2(1.0 - B), vec2(1.0), f);
vec2 slope = vec2((h0 - hr) * b.x - (h0 - hl) * a.x, (h0 - hd) * b.y - (h0 - hu) * a.y);
slope = clamp(slope * 4.2, vec2(-0.95), vec2(0.95));
vec2 wallA = max(vec2(hl, hu) - h0, 0.0) * (0.35 + 0.65 * smoothstep(vec2(0.75), vec2(0.0), f));
vec2 wallB = max(vec2(hr, hd) - h0, 0.0) * (0.35 + 0.65 * smoothstep(vec2(0.25), vec2(1.0), f));
float sunk = saturate((wallA.x + wallA.y + wallB.x + wallB.y) * 2.4);
return vec3(slope, sunk) * fade;
}
#endif
float leafCover(float u, float v, float slim, float s) {
float w = slim * pow(max(u, 0.0), 0.62) * max(1.0 - u, 0.0) * 2.55;
return smoothstep(-s, s, w - abs(v)) * step(-0.02, u) * step(u, 1.02);
}
float leafShade(float u, float v, float s) {
float a = abs(v), rib = 1.0 - smoothstep(0.008, 0.030 + s, a), vein = smoothstep(0.70, 0.98, abs(fract((u - a * 0.9) * 7.0) - 0.5) * 2.0) * (1.0 - smoothstep(0.02, 0.07, s));
return (1.0 + 0.13 * smoothstep(-0.03 - s, 0.03 + s, v) - 0.07) * (1.0 + 0.30 * rib * (1.0 - smoothstep(0.03, 0.12, s))) * (1.0 + 0.10 * vein);
}
float leafHash(float a, float b, float c) { return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453); }
vec3 twigShape(float x, float y, float px, float seed, float slim) {
const float FIRST = 0.06, STEP = 0.205;
float side = x < 0.0 ? 0.0 : 1.0, ax = abs(x), off = FIRST + side * STEP * 0.5;
vec3 best = vec3(smoothstep(-px, px, 0.010 - ax) * step(y, 0.80), 0.62, 0.5);
float guess = (y - ax * 0.78 - off) / STEP;
for (int k = 0; k < 2; k++) {
float i = floor(guess) + float(k);
if (i < 0.0 || i > 3.5) continue;
float h = leafHash(i, side, seed), g = leafHash(i + 7.0, side, seed);
float a = mix(0.72, 1.18, h) - 0.07 * i, l = mix(0.34, 0.50, g) * (1.0 - 0.05 * i), dy = y - off - i * STEP;
vec2 q = vec2(ax * sin(a) + dy * cos(a), dy * sin(a) - ax * cos(a)) / l;
float f = leafCover(q.x, q.y, slim, px / l);
if (f > best.x) best = vec3(f, leafShade(q.x, q.y, px / l), h);
}
if (y > 0.59) {
const float l = 0.40;
float f = leafCover((y - 0.60) / l, x / l, slim, px / l);
if (f > best.x) best = vec3(f, leafShade((y - 0.60) / l, x / l, px / l), leafHash(9.0, 1.0, seed));
}
return best;
}
vec3 frondShape(float x, float y, float px, float seed) {
const float STEP = 0.118;
float side = x < 0.0 ? 0.0 : 1.0, ax = abs(x), off = 0.03 + side * STEP * 0.5, open = 1.0 - smoothstep(0.0025, 0.0085, px);
vec3 best = vec3(smoothstep(-px, px, 0.013 - ax) * step(y, 0.93), 0.50, 0.5);
float guess = (y - ax * 0.95 - off) / STEP;
for (int k = 0; k < 2; k++) {
float i = floor(guess) + float(k);
if (i < 0.0 || i > 7.5) continue;
float h = leafHash(i, side, seed), a = mix(0.68, 0.92, h), l = 0.46 * (1.0 - 0.092 * i) * mix(0.80, 1.12, leafHash(i + 3.0, side, seed)), dy = y - off - i * STEP;
vec2 q = vec2(ax * sin(a) + dy * cos(a), dy * sin(a) - ax * cos(a));
float ruffle = leafHash(floor((q.x - abs(q.y) * 0.85) * 78.0) + 40.0 * i, side + (q.y < 0.0 ? 2.0 : 0.0), seed + 5.0);
float u = q.x / l, v = abs(q.y), w = 0.050 * mix(1.0, mix(0.62, 1.08, ruffle), open) * smoothstep(-0.02, 0.10, u) * (1.0 - 0.50 * u) * step(u, 1.0);
float comb = abs(fract((q.x - v * 0.85) * 78.0) - 0.5) * 2.0, needles = mix(0.70, (1.0 - smoothstep(0.52, 0.86, comb)), open);
float c = smoothstep(-px, px, w - v) * max(needles, 1.0 - smoothstep(0.004, 0.010 + px, v));
if (c > best.x) best = vec3(c, 0.86 + 0.34 * saturate(v / 0.036), h);
}
return best;
}
vec3 blossomShape(float x, float y, float px, float seed) {
vec3 best = vec3(0.0);
for (int k = 0; k < 6; k++) {
float fk = float(k), h = leafHash(fk, 3.0, seed), g = leafHash(fk, 11.0, seed);
vec2 c = vec2((h - 0.5) * 0.52, 0.16 + 0.135 * fk + (g - 0.5) * 0.08), d = vec2(x, y) - c;
float R = mix(0.115, 0.175, leafHash(fk, 5.0, seed)), r = length(d) / R, a = atan(d.y, d.x) + h * 6.283;
float rim = 0.66 + 0.34 * sqrt(abs(cos(a * 2.5))), cover = smoothstep(-px / R, px / R, rim - r);
if (cover > best.x) best = vec3(cover, mix(0.74, 1.10, smoothstep(0.08, 0.55, r)) * (0.94 + 0.12 * abs(cos(a * 2.5))), h);
}
return best;
}
vec3 earShape(float x, float y, float px, float seed) {
float ax = abs(x), side = x < 0.0 ? 0.0 : 0.5, open = 1.0 - smoothstep(0.10, 0.34, px);
float t = y / 0.72, w = 0.46 * smoothstep(-0.03, 0.10, t) * (1.0 - smoothstep(0.55, 1.02, t) * 0.78);
float g = fract(t * 7.0 + side - ax * 1.1), body = smoothstep(-px, px, w * mix(1.0, 0.80 + 0.34 * sin(g * 3.1416), open) - ax) * step(t, 1.03);
float shade = mix(0.93, mix(0.62, 1.22, smoothstep(0.02, 0.55, g)) * (1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.10, ax))), open);
float fan = ax / max(0.22 + 0.78 * y, 0.2), hair = abs(fract(fan * 4.2 + leafHash(1.0, side, seed) * 0.6 + y * 0.35) - 0.5) * 2.0;
float beard = mix(0.05, smoothstep(0.24 + px * 2.4, 0.04, hair), open) * smoothstep(0.10, 0.34, y) * smoothstep(1.02, 0.96 - 0.16 * fract(fan * 4.2), y) * step(fan, 0.98);
return body > beard ? vec3(body, shade, 1.0) : vec3(beard, 1.12, 0.0);
}
vec3 fernShape(float x, float y, float px, float seed) {
float side = x < 0.0 ? 0.0 : 1.0, ax = abs(x), N = 15.0, t = (y - ax * 0.055) * N + side * 0.5, i = floor(t), h = leafHash(i, side, seed), open = 1.0 - smoothstep(0.06, 0.20, px);
float reach = smoothstep(0.02, 0.24, y) * pow(max(1.0 - y, 0.0), 0.72) * 1.12 * mix(0.86, 1.05, h), u = ax / max(reach, 1e-3), v = abs(fract(t) - 0.5) * 2.0;
float tooth = 0.14 * abs(fract(ax * 11.0) - 0.5) * 2.0, w = (0.90 - tooth) * sqrt(max(1.0 - u, 0.0)) * smoothstep(-0.01, 0.05, u);
float cover = mix(step(u, 1.0) * 0.72, smoothstep(-px * 2.0, px * 2.0, w - v), open), rib = smoothstep(-px, px, 0.028 - ax) * step(y, 0.97);
return rib > cover ? vec3(rib, 0.66, h) : vec3(cover, (0.86 + 0.22 * v) * (fract(t) > 0.5 ? 1.06 : 0.94), h);
}
vec4 flowerShape(vec2 p, float px, int species, float seed) {
float r = length(p), a = atan(p.y, p.x), s = px + 0.02, far_ = smoothstep(0.10, 0.45, px);
if (species == 0) {
float k = a + seed * 0.7, rim = 0.87 + 0.07 * cos(4.0 * k) + 0.030 * sin(11.0 * k + seed) + 0.018 * sin(23.0 * k), fold = 0.5 + 0.5 * sin(k * 31.0 + 5.0 * sin(k * 7.0));
float over = abs(fract(k * 4.0 / TAU) - 0.5) * 2.0;
return vec4(smoothstep(-s, s, rim - r), mix((0.80 + 0.22 * fold * r) * mix(0.80, 1.0, smoothstep(0.0, 0.22, 1.0 - over)) * mix(0.82, 1.08, r), 0.95, far_), 1.0 - smoothstep(0.17, 0.33, r + 0.03 * sin(k * 17.0)), floor(k * 4.0 / TAU));
}
if (species == 1) {
const float N = 9.0;
float k = a * N / TAU + seed, i = floor(k), f = (fract(k) - 0.5) * 2.0, rim = 0.80 + 0.16 * leafHash(mod(i + 90.0, N), 2.0, seed) - 0.13 * abs(fract((f + 1.0) * 1.5) - 0.5) * 2.0;
float w = mix(0.24, 0.92, smoothstep(0.30, 0.80, r));
float c = smoothstep(-s, s, rim - r) * smoothstep(-s * 2.0, s * 2.0, w - abs(f)), tuft_ = smoothstep(-s, s, 0.34 + 0.05 * sin(a * 21.0) - r);
return vec4(max(mix(c, step(r, 0.88) * 0.75, far_), tuft_), 0.80 + 0.30 * r - 0.14 * abs(f), tuft_, leafHash(i, 4.0, seed));
}
if (species == 2) {
float ring = floor(r * 4.0), k = a * (12.0 + ring * 5.0) / TAU + ring * 0.37 + seed, f = abs(fract(k) - 0.5) * 2.0, rim = 0.92 - 0.10 * f;
return vec4(smoothstep(-s, s, rim - r), mix(mix(1.06, 0.72, f * f) * mix(0.84, 1.06, fract(r * 4.0)), 0.92, far_), 1.0 - smoothstep(0.10, 0.42, r), leafHash(floor(k), ring, seed));
}
if (species == 3) {
const float N = 19.0;
float k = a * N / TAU + seed, i = floor(k), f = (fract(k) - 0.5) * 2.0, h = leafHash(mod(i + 190.0, N), 6.0, seed), rim = mix(0.86, 0.98, h) - 0.10 * f * f;
float c = smoothstep(-s, s, rim - r) * mix(smoothstep(-s * 3.0, s * 3.0, 0.86 - 0.30 * (1.0 - smoothstep(0.20, 0.50, r)) - abs(f)), 0.85, far_), heart = smoothstep(-s, s, 0.285 - r);
return vec4(max(c, heart), mix(mix(0.90, 1.0, h) * (1.0 - 0.13 * f * f) * mix(0.84, 1.0, r), 0.80 + 0.30 * (1.0 - smoothstep(0.0, 0.28, r + 0.02 * sin(a * 13.0 + r * 60.0))), heart), heart, h);
}
if (species == 4 || species == 7) {
float N = species == 4 ? 4.0 : 5.0, k = a * N / TAU + seed, f = (fract(k) - 0.5) * 2.0, rim = mix(0.52, 0.94, sqrt(max(1.0 - f * f, 0.0))), heart = smoothstep(-s, s, (species == 4 ? 0.17 : 0.13) - r);
return vec4(smoothstep(-s, s, rim - r), mix(0.84, 1.04, r) * (1.0 - 0.10 * f * f), heart, leafHash(floor(k), 8.0, seed));
}
if (species == 5) {
vec2 q = p * 5.2 + seed, c = floor(q), f = fract(q) - 0.5;
float star = length(f) - 0.26 - 0.16 * abs(cos(atan(f.y, f.x) * 3.0)), ball = smoothstep(-s, s, 0.93 + 0.05 * sin(a * 17.0) - r);
return vec4(ball * mix(mix(0.55, 1.0, (1.0 - smoothstep(-0.06, 0.06, star))), 0.9, max(far_, (1.0 - smoothstep(0.2, 0.75, r)))), mix(mix(0.62, 1.08, (1.0 - smoothstep(-0.12, 0.12, star))), 0.90, far_), 0.0, leafHash(c.x, c.y, seed));
}
if (species == 6) {
float y = p.y * 0.5 + 0.5, w = 0.74 * pow(max(y, 0.0) * 1.35, 0.42) * (1.0 - 0.30 * smoothstep(0.55, 1.0, y)), front = w * 0.62 * (1.0 - 0.35 * smoothstep(0.45, 0.95, y));
float top = 0.93 - 0.15 * abs(sin(p.x * 4.4)), cup = smoothstep(-s, s, w - abs(p.x)) * smoothstep(-s, s, top - y) * smoothstep(-s, s, y - 0.02);
return vec4(cup, abs(p.x) < front && y < 0.90 ? 1.02 - 0.22 * sqr(p.x / max(front, 0.05)) : 0.74, 0.0, seed);
}
float side = floor(p.y * 3.0 + 3.0), up = fract(p.y * 3.0 + 3.0), x0 = (mod(side, 2.0) * 2.0 - 1.0) * 0.40;
vec2 q = vec2((p.x - x0) / 0.42, (up - 0.45) * 0.95);
float bell = smoothstep(-s, s, 0.62 + 0.18 * (1.0 - smoothstep(-0.4, 0.0, q.y)) - length(q * vec2(1.0, 1.25)));
return vec4(max(bell, smoothstep(-s, s, 0.05 - abs(p.x))), 0.80 + 0.25 * up, bell > 0.5 ? 0.0 : 1.0, side);
}
vec3 flowerColor(int species, vec4 f, vec3 own) {
float h = fract(f.w * 0.37 + 0.13);
if (species == 0) return mix(mix(vec3(0.80, 0.105, 0.045), vec3(0.86, 0.20, 0.055), h), vec3(0.060, 0.035, 0.050), f.z);
if (species == 1) return mix(mix(vec3(0.200, 0.285, 0.800), vec3(0.300, 0.360, 0.880), h), vec3(0.270, 0.120, 0.420), f.z);
if (species == 2) return mix(vec3(0.920, 0.725, 0.075), vec3(0.870, 0.560, 0.040), f.z);
if (species == 3) return mix(vec3(0.850, 0.850, 0.810), vec3(0.850, 0.590, 0.090), f.z);
if (species == 4) return mix(vec3(0.760, 0.800, 0.860), vec3(0.840, 0.700, 0.200), f.z);
if (species == 5) return mix(vec3(0.560, 0.330, 0.700), vec3(0.690, 0.480, 0.790), h);
if (species == 8) return mix(vec3(0.860, 0.880, 0.830), vec3(0.330, 0.480, 0.200), f.z);
return mix(own, species == 7 ? vec3(0.160, 0.560, 0.780) : own, 0.5) * (species == 7 ? mix(vec3(1.0), vec3(1.3, 1.2, 0.6), f.z) : vec3(1.0));
}
#ifndef TWIG_CUT
#define TWIG_CUT 0.22
#endif
void shadeTwig(out vec3 col, inout GBufferData g) {
vec2 q = vec2(vBlade.x * (vWho.y > 4.5 && vWho.y < 5.5 ? 0.38 : 0.43), vBlade.y);
float px = max(length(vec2(dFdx(q.x), dFdy(q.x))), length(vec2(dFdx(q.y), dFdy(q.y)))) * 0.75, seed = floor(vWho.x * 97.0);
vec3 shape = vWho.y < 4.5 ? twigShape(q.x, q.y, px, seed, 0.34) : (vWho.y < 5.5 ? frondShape(q.x, q.y, px, seed) : blossomShape(q.x, q.y, px, seed));
float lot = blueNoise(gl_FragCoord.xy).r;
if (shape.x < mix(lot * 0.94 + 0.03, TWIG_CUT + 0.10 * lot, smoothstep(0.0035, 0.0120, px))) discard;
col = vGreen * (shape.y * mix(0.80, 1.20, shape.z) * mix(0.90, 1.10, fract(vWho.x * 5.3)) * 1.10);
if (vWho.y < 4.5) col *= mix(vec3(1.0), vec3(1.16, 1.07, 0.86), smoothstep(0.55, 1.0, q.y) * (0.4 + 0.6 * fract(shape.z * 7.7)));
col *= mix(vec3(0.86, 1.0, 0.88), vec3(1.0), vTurf.x) * vTurf.x;
g.material = MAT_LEAVES;
g.flatNormal = g.normal;
g.ao = vColor.a * mix(0.70, 1.0, vTurf.x);
}
void shadeFlower(out vec3 col, inout GBufferData g) {
vec2 p = vec2(vBlade.x, vBlade.y * 2.0 - 1.0);
float px = max(length(vec2(dFdx(p.x), dFdy(p.x))), length(vec2(dFdx(p.y), dFdy(p.y)))) * 0.75, cover;
if (vWho.y < 7.5) {
vec3 f = fernShape(p.x, vBlade.y, length(vec2(dFdx(p.x), dFdy(p.x))) * 0.75, floor(vWho.x * 97.0));
cover = f.x;
col = vGreen * (f.y * mix(0.86, 1.14, f.z) * mix(1.12, 1.42, vBlade.y)) * mix(vec3(0.62, 0.74, 0.56), vec3(1.0), vTurf.x);
} else {
int species = int(vWho.y - 7.5);
vec4 f = flowerShape(p, px, species, floor(vWho.x));
cover = f.x;
col = flowerColor(species, f, vGreen) * (f.y * mix(0.90, 1.06, fract(vWho.x * 0.71)));
}
float lot = blueNoise(gl_FragCoord.xy).r;
if (cover < mix(lot * 0.94 + 0.03, 0.30 + 0.12 * lot, smoothstep(0.012, 0.045, px))) discard;
g.ao = vColor.a * mix(0.65, 1.0, vTurf.x);
}
void shadeBlade(out vec3 col, inout GBufferData g) {
float s = vBlade.y, who = vWho.x;
bool wheat = vWho.y > 1.5;
vec2 head = vec2(1.0, 0.0);
if (wheat && s > 0.801) {
float px = length(vec2(dFdx(vBlade.x), dFdy(vBlade.x))) * 0.75;
vec3 e = earShape(vBlade.x, (s - 0.802) / 0.198, px, floor(who * 97.0));
if (e.x < mix(0.5, blueNoise(gl_FragCoord.xy).r * 0.94 + 0.03, smoothstep(0.16, 0.42, px))) discard;
head = vec2(e.y, 1.0 + (1.0 - e.z));
}
float open = vTurf.x;
col = vGreen * (mix(1.00, 1.50, s * s * s) * mix(0.88, 1.13, fract(who * 7.31)));
col *= mix(vec3(1.04, 1.0, 1.04), vec3(1.14, 1.02, 0.95), s * s * 0.9);
col *= open * mix(vec3(0.88, 1.0, 0.76), vec3(1.0), open);
col *= 1.0 + 0.16 * (min(vTurf.y, 1.6) - 0.55) * open;
vec3 straw = vec3(0.80, 0.70, 0.43) * luminance(col);
if (fract(who * 13.7) > 0.986) col = mix(col, straw * 1.5, 0.20 + 0.40 * s);
if (vWho.y > 0.5 && !wheat) col = mix(col, straw * 1.75, smoothstep(0.55, 0.86, s) * 0.85);
if (wheat) {
col = vGreen * (head.x * mix(0.86, 1.06, fract(who * 7.31))) * mix(vec3(0.42, 0.44, 0.38), vec3(1.0), open);
if (vWho.y < 2.5) col *= head.y > 1.5 ? vec3(1.08, 1.07, 1.02) : (head.y > 0.5 ? vec3(1.0, 0.94, 0.80) : vec3(1.0));
else col = mix(col, vec3(0.62, 0.66, 0.36) * head.x, head.y > 0.5 ? 0.35 : 0.0);
}
g.ao = vColor.a * mix(0.60, 1.0, sqrt(s));
}
GBufferData sG;
vec3 sCol;
float sDeep;
bool sOwn = false, sGreen = false;
void shadeGrown() {
bool twig = vWho.y > 3.5 && vWho.y < 6.5, blade = vWho.y < 3.5;
vec3 col;
GBufferData g;
g.material = MAT_PLANT;
g.shade = 0;
g.normal = normalize(vNormal);
g.flatNormal = vec3(0.0, 1.0, 0.0);
g.blockLight = vLight.x;
g.skyLight = vLight.y;
if (twig) shadeTwig(col, g); else if (blade) shadeBlade(col, g); else shadeFlower(col, g);
surfaceMaterial(g, col, -1.0, -1.0);
if (!twig) { g.smoothness = blade ? 0.38 : (vWho.y < 7.5 ? 0.36 : 0.22); g.f0 = 0.036; }
else if (vWho.y > 4.5 && vWho.y < 5.5) g.f0 = 0.020;
sG = g; sCol = col; sDeep = blade ? -max(vBlade.y, 0.01) : -1.0;
}
void shadeBlock() {
bool green = vWho.x == 1.0 && vBlade.x > blueNoise(gl_FragCoord.xy).r * 0.98 + 0.01;
float crowned = vWho.x == 3.0 ? vBlade.x : 0.0;
vTangent = faceTangent();
vec2 uvP = vUv;
vec3 behind = vec3(0.0);
int reliefShade = 0;
float reliefDeep = 0.0;
#ifdef CARVED_FACES
vec3 carveN = vec3(0.0, 0.0, 1.0);
float carveO = 0.5;
float carveNear = 0.0;
float carveSky = 1.0;
#endif
#if defined USE_PARALLAX || defined CARVED_FACES
vec2 gradX = dFdx(vUv) * finerBy(vMaterial), gradY = dFdy(vUv) * finerBy(vMaterial);
#endif
#if defined LABPBR && defined GB_TERRAIN
int packMode = 0, packSlot = -1;
float packTop = 1.0;
if (textureSize(normals, 0).x > 1) {
vec2 size = vec2(textureSize(normals, 0)), ext = (vSprite.zw - vSprite.xy) * size;
packMode = -1;
#ifdef CARVED_FACES
if (abs(ext.x - ext.y) < 0.6) packMode = carveBook(ivec2(size), ivec2(vSprite.xy * size + 0.5), int(ext.x + 0.5), packSlot, packTop);
#endif
if (packMode < 0) {
vec4 low = vec4(1.0), high = vec4(0.0);
for (int i = 0; i < 16; i++) {
ivec2 k = ivec2(i & 3, i >> 2);
vec4 m = textureLod(normals, mix(vSprite.xy, vSprite.zw, (vec2(k * 2 + (k.yx & 1)) + 0.5) / 8.0), 4.0);
low = min(low, m);
high = max(high, m);
}
packMode = high.a > 0.004 && high.a - low.a > 0.006 ? 1 : (maxOf(max(abs(low.xy - 0.5), abs(high.xy - 0.5))) > 0.012 || low.z < 0.98 ? 2 : 0);
}
}
#ifdef CARVED_FACES
else {
vec2 size = vec2(textureSize(gtexture, 0)), ext = (vSprite.zw - vSprite.xy) * size;
if (abs(ext.x - ext.y) < 0.6 && carveBook(ivec2(size), ivec2(vSprite.xy * size + 0.5), int(ext.x + 0.5), packSlot, packTop) == 2
&& ((texelFetch(carveSlotTex, carveSlotAt(packSlot), 0).y >> 22) & 1u) == 1u) packMode = 2;
else packSlot = -1;
}
#endif
#endif
#ifdef CARVED_FACES
bool ownMaps = false;
#ifdef LABPBR
{
ownMaps = packMode > 0;
}
#endif
vec4 vCarve = vec4(0.0), vRect = vec4(0.0, 0.0, 1.0, 1.0);
bool carvable = !ownMaps && carveKind(0.0, vMaterial) != CARVE_NONE;
carvable = carvable && vWho.x < 0.5;
if (carvable) carveFind(textureSize(gtexture, 0), vSprite, vCarve, vRect);
if (vCarve.w > 0.5) {
vec2 q = (vUv - vRect.xy) / (vRect.zw - vRect.xy), dx = dFdx(q), dy = dFdy(q);
float wide = maxOf(max(abs(dx), abs(dy))) * CARVE_PX, area = sqrt(abs(dx.x * dy.y - dx.y * dy.x)) * CARVE_PX;
float deep = 1.0 - smoothstep(1.8, 4.8, area);
carveNear = 1.0 - smoothstep(1.3, 4.6, wide);
if (max(deep, carveNear) > 0.0) {
vec3 pN = normalize(vNormal), pT = normalize(vTangent.xyz - pN * dot(vTangent.xyz, pN));
vec3 pB = cross(pN, pT) * (vTangent.w < 0.0 ? -1.0 : 1.0);
vec3 v = normalize(vWorldPos - cameraPosition);
float D = vCarve.z * RELIEF_STRENGTH;
#ifdef PARALLAX
vec2 slide = vec2(dot(v, pT), dot(v, pB)) / max(-dot(v, pN), 0.02) * (D * deep);
float x = length(slide) / 0.85;
slide *= inversesqrt(sqrt(1.0 + x * x * x * x));
#else
vec2 slide = vec2(0.0);
#endif
reliefDeep = carveRay(vCarve.xy, q, slide);
q += slide * reliefDeep;
#ifdef PARALLAX
uvP = vRect.xy + fract(q) * (vRect.zw - vRect.xy);
behind = v * (length(slide) * reliefDeep / max(length(vec2(dot(v, pT), dot(v, pB))), 0.02));
#endif
carveN = normalize(vec3(-carveSlope(vCarve.xy, q, max(wide * 0.9, 1.5)) * D * carveNear, 1.0));
carveO = mix(0.5, carveOpen(vCarve.xy, q), carveNear);
vec3 L = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
vec2 lit = carveLight(vCarve.xy, q, vec3(dot(L, pT), dot(L, pB), dot(L, pN)), D * carveNear);
carveSky = lit.y;
if (vLight.y > 0.05 && rainStrength < 0.9) reliefShade = int(clamp((1.0 - lit.x) * 3.0 + blueNoise(gl_FragCoord.xy).a, 0.0, 3.0));
}
}
#endif
#ifdef USE_PARALLAX
float eyeDist = length(vWorldPos - cameraPosition), packSky = 1.0, packFlank = 0.0;
vec3 packN = vec3(0.0, 0.0, 1.0);
vec2 flankShift = vec2(0.0);
vec2 sheet = vec2(textureSize(normals, 0).x > 1 ? textureSize(normals, 0) : textureSize(gtexture, 0)), whole = max(vSprite.zw - vSprite.xy, vec2(1e-7)), packQ = (vUv - vSprite.xy) / whole;
float packFine = maxOf(max(abs(gradX), abs(gradY)) * sheet);
bool photo = textureSize(normals, 0).x > 1 && packFine < PACK_NEAR && minOf(whole * sheet) >= PACK_PHOTO, deepHere = packMode == 1 || (packMode == 2 && packSlot >= 0);
if (vMaterial == MAT_LAVA) photo = deepHere = false;
bool netMade = false;
#ifdef DEP_MATERIALS
bool netSeen = false;
NetSpot net = NetSpot(0.8, 0.0, 0.0, vec2(0.0));
#endif
#ifdef CARVED_FACES
netMade = packMode == 2 && packSlot >= 0 && ((texelFetch(carveSlotTex, carveSlotAt(packSlot), 0).y >> 22) & 1u) == 1u;
#endif
Worn worn;
worn.corner = worn.size = ivec2(1);
worn.entry = 0u;
photo = photo && !green;
if (!green)
if (photo || (eyeDist < 72.0 && !matIsFoliage(vMaterial) && deepHere)) {
vec3 pN = normalize(vNormal), pT = normalize(vTangent.xyz - pN * dot(vTangent.xyz, pN));
vec3 pB = cross(pN, pT) * (vTangent.w < 0.0 ? -1.0 : 1.0), v = (vWorldPos - cameraPosition) / max(eyeDist, 1e-3);
vec3 dir = vec3(dot(v, pT), dot(v, pB), dot(v, pN));
worn = wornHere(vSprite, sheet, vWorldPos - cameraPosition, pN, pT, pB);
vec2 span = max(gSpan * whole, vec2(0.03));
span = mix(span, round(span * 16.0) / 16.0, lessThan(abs(span * 16.0 - round(span * 16.0)), vec2(0.35)));
float pixel = 2.0 * gbufferProjectionInverse[1][1] / viewHeight * eyeDist;
float D = PARALLAX_DEPTH * smoothstep(0.35, 0.9, PARALLAX_DEPTH * 0.24 / pixel) * (1.0 - smoothstep(56.0, 72.0, eyeDist));
if (D > 0.0 && dir.z < -1e-3 && deepHere) {
vec4 bn = blueNoise(gl_FragCoord.xy);
float area = sqrt(abs(gradX.x * gradY.y - gradX.y * gradY.x) * sheet.x * sheet.y);
Relief r = packRelief(worn, area, bn.b * 0.999, packMode == 1, packSlot, packTop);
{
vec2 slide = dir.xy / max(-dir.z, 0.01) * D;
float x = length(slide) / 0.9, held = inversesqrt(sqrt(1.0 + x * x * x * x));
slide *= held / span;
reliefDeep = packRay(r, packQ, slide);
vec2 hit = packQ + slide * reliefDeep;
#ifdef PACK_EDGES
if (any(notEqual(floor(hit), vec2(0.0))) && all(greaterThan(span, vec2(0.98)))) {
vec2 past = mix(max(-hit, 0.0), max(hit - 1.0, 0.0), greaterThan(slide, vec2(0.0))) / max(abs(slide), vec2(1e-6));
vec3 rel = vWorldPos - cameraPosition, first = past.x > past.y ? pT * sign(slide.x) : pB * sign(slide.y);
if (faceEnds(worn, rel, pN, first)) discard;
if (past.x > 0.0 && past.y > 0.0) {
Worn next = worn;
next.block += ivec3(round(first));
if (faceEnds(next, rel + first, pN, past.x > past.y ? pB * sign(slide.y) : pT * sign(slide.x))) discard;
}
}
#endif
behind = v * (reliefDeep * D * held / max(-dir.z, 0.01));
#if defined DEP_MATERIALS && defined CARVED && defined CARVE_READER
if (netMade) { net = netSpot(r, hit); netSeen = true; }
#endif
float seen = reliefDeep * D / pixel;
if (seen > PACK_SEEN) {
vec3 L = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
float near = smoothstep(0.25, 1.5, seen);
vec2 lit = packLight(r, hit, reliefDeep, vec3(dot(L, pT), dot(L, pB), dot(L, pN)), D, bn.rg);
packSky = mix(1.0, lit.y, near);
if (vLight.y > 0.05 && rainStrength < 0.9) reliefShade = int(clamp((1.0 - lit.x) * near * 3.0 + bn.a, 0.0, 3.0));
if (packMode == 1 || netMade) {
vec2 e = 1.25 / vec2(r.ext);
vec2 slope = packSlope(r, hit, e) * D / span;
packFlank = (netMade ? smoothstep(0.15, 1.1, length(slope)) : smoothstep(0.8, 2.2, length(slope))) * near;
packN = normalize(vec3(-slope, 1.0));
if (netMade) flankShift = slope / max(length(slope), 1e-4) * min(reliefDeep * D, 0.14) * packFlank;
}
}
packQ = hit + flankShift / span;
ivec2 at, k = wornTexel(worn, ivec2(floor(packQ * vec2(worn.size))), worn.size, at);
uvP = (vec2(at + k) + clamp(fract(packQ * vec2(worn.size)), 0.02, 0.98)) / sheet;
}
}
}
vec4 tex = photo ? packSmooth(gtexture, worn, packQ) : textureGrad(gtexture, uvP, gradX, gradY);
#elif defined CARVED_FACES
vec4 tex = textureGrad(gtexture, uvP, gradX, gradY);
#else
vec4 tex = texture(gtexture, vUv, log2(finerBy(vMaterial)));
#endif
#ifdef BEHIND
if (out9.a < 0.5)
out9 = behindCode(behind);
#endif
#ifdef GB_ALBEDO_ONLY
vec3 charm = tex.rgb * vColor.rgb * tex.a;
out2 = vec4(charm * 0.95, 0.0);
out3 = vec4(0.0, 0.0, maxOf(charm) * 0.50, 0.0);
#else
vec4 col = tex;
col.rgb *= vColor.rgb;
float ao = 1.0;
ao = vColor.a;
#if AO_QUALITY > 0
if (vMaterial < MAT_PLANT || vMaterial > MAT_PLANT_UPPER) ao = mix(1.0, ao, 0.55);
#endif
bool ownLight = false;
float burning = -1.0;
vec3 turfN = vec3(0.0, 1.0, 0.0);
if (green) {
vec3 rel = vWorldPos - cameraPosition, sun = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
float eye = max(length(rel), 1e-3), pixel = eye * 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
float lit;
vec4 q = grassTurf(vTurf, rel / eye, sun, pixel / sqrt(clamp(-rel.y / eye, 0.10, 1.0)), lit);
col.rgb = vGreen * (mix(0.66, 1.15, q.x * q.x * (1.6 - 0.6 * q.x)) * mix(0.70, 1.30, q.y) * lit);
col.rgb *= mix(vec3(1.0), vec3(0.50, 0.62, 0.42), vWho.y);
turfN = normalize(normalize(vNormal) + vec3((q.z * 2.0 - 1.0) * 0.9, 0.0, (q.w * 2.0 - 1.0) * 0.9));
col.a = 1.0;
ao *= mix(0.75, 1.0, q.x);
} else {
if (vBlade.y < -1.5 && blueNoise(gl_FragCoord.xy).b > -2.0 - vBlade.y) discard;
}
vec3 inner = vec3(0.0);
{
bool edge = vWho.x == 2.0 && vBlade.x > 0.0, crown = vMaterial == MAT_LEAVES && (crowned > 0.0 || col.a < 0.5);
vec3 was = col.rgb;
int first = green ? 1 : 0;
#ifndef NATURAL_FOLIAGE
first = 1; edge = false;
#endif
for (int k = first; k < (edge || crown ? 2 : 1); k++) {
vec3 got = surfaceFoliage(k == 0 || edge ? was : textureLod(gtexture, 0.5 * (vSprite.xy + vSprite.zw), 3.0).rgb * vColor.rgb, vColor.rgb, vWorldPos, k == 1 && edge ? MAT_PLANT : vMaterial);
if (k == 0) col.rgb = got; else inner = got;
}
if (edge) col.rgb = mix(col.rgb, inner * vec3(1.06, 1.14, 1.02), vBlade.x);
}
if (vMaterial == MAT_LEAVES && crowned > 0.0) {
vec3 an = abs(vNormal), heart = inner;
if (heart.g < max(heart.r, heart.b) && maxOf(vColor.rgb) - minOf(vColor.rgb) < 0.02) heart = mix(heart, luminance(heart) * vec3(1.62, 0.96, 1.16), 0.88 * smoothstep(0.0, 0.06, max(heart.r, heart.b) - heart.g));
vec2 q = an.y > 0.5 ? vWorldPos.xz : (an.x > an.z ? vWorldPos.zy : vWorldPos.xy);
float leafy = noise2(q * 7.3) * 0.5 + noise2(q * vec2(17.0, 19.0) + 7.0) * 0.5;
col.rgb = mix(col.rgb, heart * mix(0.42, 1.22, smoothstep(0.18, 0.82, leafy)), crowned);
}
col.rgb *= mix(vec3(1.0), vec3(0.50, 0.58, 0.50), crowned);
float molten = -1.0;
#ifdef REAL_FIRE
if (vMaterial == MAT_FIRE || ((vMaterial == MAT_TORCH || vMaterial == MAT_SOUL) && min(abs(vNormal.x), abs(vNormal.z)) > 0.3)) {
vec2 s = saturate((vUv - vSprite.xy) / max(vSprite.zw - vSprite.xy, vec2(1e-6)));
bool lone = vMaterial != MAT_FIRE;
vec3 along = normalize(vec3(vNormal.z, 1e-4, -vNormal.x)), place = floor(vWorldPos - vNormal * 0.02);
vec2 f = flameAt(lone ? s.x - 0.5 : dot(vWorldPos, along), 1.0 - s.y, frameTimeCounter, lone, lone ? fract(dot(place, vec3(0.31, 0.17, 0.53))) * 40.0 : abs(vNormal.x) * 17.0 + fract(dot(place, abs(vNormal)) * 0.37) * 23.0, 1.45);
if (f.y < blueNoise(gl_FragCoord.xy).r * 0.95 + 0.03) discard;
vec3 mean = textureLod(gtexture, 0.5 * (vSprite.xy + vSprite.zw), 2.0).rgb;
vec4 glow = flameLight(f.x, mean.b > mean.r);
col = vec4(linearToSrgb(glow.rgb), 1.0);
burning = glow.a;
}
#endif
vec3 lavaN = vNormal;
if (vMaterial == MAT_LAVA) col.rgb = surfaceLava(tex.rgb, vNormal, vWorldPos, vColor.r, molten, lavaN);
if (vMaterial != MAT_LEAVES)
if (col.a < max(alphaTestRef, 0.004)) discard;
#if defined GB_TERRAIN && defined GRASS_3D
if (vMaterial == MAT_LEAVES && col.a < 0.5) {
float shut = vWho.x == 3.0 ? vWho.y * smoothstep(0.02, 0.50, dot(normalize(vGreen + vec3(1e-4)), normalize(cameraPosition - vWorldPos))) : 0.0;
if (max(crowned, shut) < blueNoise(gl_FragCoord.xy).b * 0.96 + 0.02) discard;
vec3 deep = inner * vec3(0.30, 0.36, 0.30);
col = vec4(mix(deep, col.rgb * 0.80, crowned), 1.0);
}
#endif
GBufferData g;
g.material = vMaterial;
g.shade = reliefShade;
g.flatNormal = normalize(vNormal);
#if defined GB_TERRAIN && (defined SOFT_LAND || defined ROUND_CROWNS)
{
vec3 e = normalize(cameraPosition - vWorldPos);
float d = dot(g.flatNormal, e);
if (d < 0.14) g.flatNormal = normalize(g.flatNormal + e * (0.14 - d));
}
#endif
g.normal = g.flatNormal;
if (green) {
g.material = MAT_PLANT;
g.normal = turfN;
ownLight = true;
}
g.blockLight = vMaterial == MAT_TORCH || vMaterial == MAT_SOUL || vMaterial == MAT_COPPER_FIRE ? vLight.x * 0.72 : vLight.x;
g.skyLight = vLight.y;
g.ao = ao;
if (vMaterial >= MAT_PLANT && vMaterial <= MAT_PLANT_UPPER) {
float off = smoothstep(32.0, 110.0, length(vWorldPos - cameraPosition));
g.ao *= 1.0 - 0.34 * off;
if (vColor.g > vColor.b * 1.10) col.rgb *= mix(1.0, 0.79, smoothstep(24.0, 64.0, length(vWorldPos - cameraPosition)));
g.shade = int(clamp(0.38 * off * 3.0 + blueNoise(gl_FragCoord.xy).a, 0.0, 3.0));
}
if (molten >= 0.0) g.normal = lavaN;
if (vWho.x == 3.0) { g.normal = normalize(mix(g.flatNormal, vGreen, 0.80)); vec3 e = normalize(cameraPosition - vWorldPos); g.normal = normalize(g.normal + e * max(0.14 - dot(g.normal, e), 0.0)); }
surfaceMaterial(g, col.rgb, molten, vLightLevel);
if (vMaterial == MAT_METAL && vNormal.y > 0.9 && maxOf(vColor.rgb) - minOf(vColor.rgb) > 0.12 * maxOf(vColor.rgb)) { g.material = MAT_DEFAULT; g.f0 = 0.03; g.smoothness = 0.95; col.rgb *= 0.42; }
if (!green)
if (ownLight) g.emission = 1.0;
if (burning >= 0.0) { g.emission = burning; g.ao = 1.0; g.blockLight = 0.0; g.skyLight = 0.0; }
bool hasNormalMap = false, ownSpec = false;
#if defined LABPBR && !defined GB_BASIC && !defined GB_UNLIT
if (!ownLight && burning < 0.0 && vMaterial != MAT_LAVA) {
#ifdef USE_PARALLAX
vec4 nt = photo ? packEven(normals, worn, packQ) : textureGrad(normals, uvP, gradX, gradY);
vec4 st = photo ? packEven(specular, worn, packQ) : textureGrad(specular, uvP, gradX, gradY);
g.ao *= packSky;
#else
vec4 nt = texture(normals, vUv);
vec4 st = texture(specular, vUv);
#endif
bool alone = false;
#if defined USE_PARALLAX && defined DEP_MATERIALS
alone = netMade && netSeen;
#endif
if (!alone && abs(nt.x - 0.5) + abs(nt.y - 0.5) > 0.004) {
vec3 n;
n.xy = nt.xy * 2.0 - 1.0;
n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
vec3 T = normalize(vTangent.xyz);
vec3 B = normalize(cross(T, g.flatNormal) * (vTangent.w < 0.0 ? 1.0 : -1.0));
#ifdef USE_PARALLAX
n = normalize(mix(n, packN, 0.75 * packFlank));
#endif
vec3 lie = g.flatNormal;
if (vWho.x == 3.0) lie = g.normal;
g.normal = normalize(T * n.x + B * n.y + lie * n.z);
g.ao *= nt.z > 0.0 ? nt.z : 1.0;
hasNormalMap = true;
if (nt.a > 0.004) reliefDeep = max(reliefDeep, 1.0 - nt.a);
}
#ifdef USE_PARALLAX
else if (!alone && netMade && packN.z < 0.999) {
vec3 T = normalize(vTangent.xyz);
vec3 B = normalize(cross(T, g.flatNormal) * (vTangent.w < 0.0 ? 1.0 : -1.0));
g.normal = normalize(T * packN.x + B * packN.y + g.flatNormal * packN.z);
hasNormalMap = true;
}
#endif
if (st.r + st.g + st.b > 0.004 || (st.a > 0.004 && st.a < 0.998)) {
g.smoothness = st.r;
g.f0 = st.g;
ownSpec = true;
#ifdef USE_PARALLAX
g.emission = max(g.emission, mapShine(st.a, uvP));
#else
g.emission = max(g.emission, mapShine(st.a, vUv));
#endif
}
#if defined USE_PARALLAX && defined DEP_MATERIALS
if (alone) {
vec3 T = normalize(vTangent.xyz);
vec3 B = normalize(cross(T, g.flatNormal) * (vTangent.w < 0.0 ? 1.0 : -1.0));
#ifndef DEP_NORMAL_GAIN
#define DEP_NORMAL_GAIN 2.5
#endif
bool packSpec = ownSpec || st.r + st.g + st.b + st.a > 0.004;
vec2 grainN = net.n * DEP_NORMAL_GAIN;
grainN *= min(1.0, 0.9 / max(length(grainN), 1e-4));
vec3 fine = vec3(grainN, sqrt(1.0 - dot(grainN, grainN)));
vec3 n = normalize(mix(fine, packN, smoothstep(0.1, 0.8, length(packN.xy) / max(packN.z, 0.05))));
bool packShine = packSpec;
#ifdef DEPTHER_PACK_DETAIL
if (abs(nt.x - 0.5) + abs(nt.y - 0.5) > 0.004) {
vec3 grain = vec3(nt.xy * 2.0 - 1.0, 0.0);
grain.z = sqrt(max(1.0 - dot(grain.xy, grain.xy), 0.05));
n = normalize(vec3(n.xy / max(n.z, 0.2) + grain.xy / grain.z, 1.0));
g.ao *= nt.z > 0.0 ? nt.z : 1.0;
}
#endif
g.normal = normalize(T * n.x + B * n.y + g.flatNormal * n.z);
#ifdef DEP_NET_METAL
if (!packSpec && g.f0 < 0.9 && net.metal > 0.75) {
g.smoothness = 1.0 - net.rough;
g.f0 = 1.0;
}
#endif
if (!packShine && g.f0 < 0.9) {
g.smoothness = 1.0 - net.rough;
g.f0 = 0.04;
}
if (!packSpec && g.f0 < 0.9)
g.emission = max(g.emission, smoothstep(0.45, 0.85, net.glow) * smoothstep(0.2, 0.55, dot(col.rgb, vec3(0.299, 0.587, 0.114))));
ownSpec = hasNormalMap = true;
}
#endif
}
#endif
#ifdef CARVED_FACES
if (vCarve.w > 0.5 && !hasNormalMap) {
vec3 T = normalize(vTangent.xyz - g.flatNormal * dot(vTangent.xyz, g.flatNormal));
vec3 B = cross(g.flatNormal, T) * (vTangent.w < 0.0 ? -1.0 : 1.0);
g.normal = normalize(T * carveN.x + B * carveN.y + g.flatNormal * carveN.z);
g.ao *= carveSky;
col.rgb *= 1.0 + 0.20 * clamp(2.0 * carveO - 1.0, -0.5, 1.0);
}
#endif
#if defined RELIEF && defined GB_TERRAIN
float depthOfRelief = matRelief(g.material) * RELIEF_STRENGTH;
#ifdef CARVED_FACES
if (vCarve.w > 0.5 && g.material != MAT_LEAVES) depthOfRelief = 0.0;
#endif
if (!hasNormalMap && depthOfRelief > 0.0) {
#ifdef USE_PARALLAX
vec3 r = textureRelief(uvP) * depthOfRelief;
#else
vec3 r = textureRelief(vUv) * depthOfRelief;
#endif
vec3 T = normalize(vTangent.xyz);
vec3 B = normalize(cross(g.flatNormal, T)) * (vTangent.w < 0.0 ? -1.0 : 1.0);
vec3 n0 = g.normal;
g.normal = normalize(n0 + T * r.x + B * r.y);
g.ao *= 1.0 - 0.52 * saturate(r.z);
}
#endif
#if defined SHORE_ON && defined SURFACE_SHORE
surfaceShore(g, col.rgb, vWorldPos);
#endif
if (green) g.material = MAT_DEFAULT;
sG = g; sCol = col.rgb; sDeep = reliefDeep; sOwn = hasNormalMap; sGreen = green;
}
void main() {
out9 = swayCode();
bool grown = vBlade.y >= 0.0;
if (grown) shadeGrown(); else shadeBlock();
GBufferData g = sG;
vec4 col = vec4(sCol, 1.0);
float reliefDeep = sDeep;
bool hasNormalMap = sOwn, green = sGreen;
surfaceWeather(g, col.rgb, vColor.rgb, vWorldPos, reliefDeep, hasNormalMap);
if (green && g.material == MAT_DEFAULT) g.material = MAT_PLANT;
if (!grown)
if (!matIsFoliage(g.material)) {
vec3 e = normalize(cameraPosition - vWorldPos);
g.normal = normalize(g.normal + e * max(0.10 - dot(g.normal, e), 0.0));
}
{
vec3 nx = dFdx(g.normal), ny = dFdy(g.normal);
float a2 = sqr(sqr(1.0 - g.smoothness));
if (!grown)
if (!matIsFoliage(g.material)) g.smoothness = 1.0 - sqrt(sqrt(min(a2 + min(0.25 * (dot(nx, nx) + dot(ny, ny)), 0.12), 1.0)));
}
encodeGBuffer(g, col.rgb, out1, out2, out3);
#endif
}

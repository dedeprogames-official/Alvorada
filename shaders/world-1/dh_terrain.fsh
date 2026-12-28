#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define DH_TERRAIN
#define PROGRAM_DH_TERRAIN
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
uniform float viewHeight;
uniform float near;
uniform float far;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform int frameCounter;
uniform float soak;
uniform float puddleFill;
uniform float snowCover;
uniform float snowStorm;
uniform float yearNow;
uniform float winterSnow;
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
float hash13(vec3 p3) {
p3 = fract(p3 * 0.1031);
p3 += dot(p3, p3.zyx + 31.32);
return fract((p3.x + p3.y) * p3.z);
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
#define MAT_TURF 11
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
float lavaSwell(vec2 p, float t) {
p += (noise2v(p * 0.023 + t * 0.0030) - 0.5) * 15.0;
return sin(dot(p, vec2( 0.172, 0.071)) + t * 0.50) * 0.42
+ sin(dot(p, vec2(-0.118, 0.262)) + t * 0.69 + 1.7) * 0.30
+ sin(dot(p, vec2( 0.430, -0.310)) + t * 0.95 + 4.1) * 0.18
+ sin(dot(p, vec2( 0.360, 0.720)) - t * 1.22 + 0.6) * 0.10;
}
const float LAVA_SWELL_MAX = 0.55;
const float BURST_CELL = 44.0, BURST_PERIOD = 8.0;
vec4 lavaBurst(vec2 cell, float t) {
vec3 h = hash33(vec3(cell, 5.0));
float clock = t + h.x * BURST_PERIOD * 5.0, k = floor(clock / BURST_PERIOD);
vec3 r = hash33(vec3(cell + k * 7.0, 23.0));
if (r.x > 0.34) return vec4(0.0, 0.0, -1.0, 0.0);
return vec4((cell + 0.5 + (r.yz - 0.5) * 0.7) * BURST_CELL, clock - k * BURST_PERIOD, fract(r.x * 97.0 + h.y));
}
vec2 burstSwell(vec2 p, float t) {
vec4 b = lavaBurst(floor(p / BURST_CELL), t);
if (b.z < 0.0 || b.z > 7.0) return vec2(0.0);
float r = length(p - b.xy), a = b.z;
float dome = exp(-r * r / 6.5) * smoothstep(0.0, 0.9, a) * (1.0 - smoothstep(2.4, 4.4, a));
float c = max(a - 0.9, 0.0) * 2.4;
float ring = exp(-sqr((r - c) / 1.4)) * exp(-max(a - 0.9, 0.0) * 0.5) * smoothstep(0.0, 1.6, c) * (1.0 - smoothstep(4.4, 6.4, r));
return vec2(dome * (0.60 + 0.10 * sin(t * 9.0)) + ring * 0.24, dome * 0.40 + ring * 0.10);
}
float lavaHeight(vec2 p, float t, float amp, bool sea) {
float h = lavaSwell(p, t) * amp;
#if defined WORLD_NETHER && defined NETHER_PARTICLES
if (sea) h += burstSwell(p, t).x * saturate(amp * 2.2 - 0.2);
#endif
return h;
}
#ifdef SURFACE_SHORE
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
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
#if defined WORLD_NETHER && defined NETHER_PARTICLES
if (sea) molten += burstSwell(wp.xz, t).y * saturate(amp * 2.2 - 0.2);
#endif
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
#ifdef RAIN_ROOF
if (max(soak, snowCover) > 0.005 && g.skyLight > 0.93) dry = rainRoof(wp - cameraPosition + g.flatNormal * 0.3);
#endif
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
#ifdef SURFACE_RIPPLES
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
#endif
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
void farSurface(vec3 texel, vec3 tint, vec3 n, vec2 light, float ao, vec3 wp, int mat, out vec4 o1, out vec4 o2, out vec4 o3) {
vec3 srgb = surfaceFoliage(texel * tint, tint, wp, mat);
float molten = -1.0;
vec3 nl = n;
if (mat == MAT_LAVA) srgb = surfaceLava(texel, n, wp, LAVA_SWELL_MAX * LAVA_WAVE_HEIGHT, molten, nl);
GBufferData g;
g.material = mat;
g.shade = 0;
g.flatNormal = n;
g.normal = nl;
g.blockLight = light.x;
g.skyLight = light.y;
g.ao = ao;
float sun = 1.0;
if (mat == MAT_LEAVES) {
float clump = noise2(wp.xz * 0.71 + wp.y * vec2(0.53, -0.41)) * 0.55 + noise2(wp.xz * 1.9 + wp.y * vec2(-1.1, 1.5) + 9.0) * 0.45;
float lit = smoothstep(0.40, 0.68, clump + 0.16 * (fract(wp.y + n.y * 0.02) - 0.5));
g.ao *= mix(0.28, 0.64, lit);
sun = mix(0.03, 0.55, lit);
} else if (mat >= MAT_PLANT && mat <= MAT_PLANT_UPPER) { g.ao *= 0.66; sun = 0.62; }
sun *= smoothstep(0.66, 0.95, light.y);
g.shade = int(clamp((1.0 - sun) * 3.0 + blueNoise(gl_FragCoord.xy).a, 0.0, 3.0));
surfaceMaterial(g, srgb, molten, -1.0);
surfaceWeather(g, srgb, tint, wp, 0.0, false);
encodeGBuffer(g, srgb, o1, o2, o3);
}
in vec2 vLight;
in vec4 vColor;
in vec3 vNormal;
in vec3 vPlayerPos;
flat in int vMaterial;
/* RENDERTARGETS: 1,2,3 */
layout(location = 0) out vec4 out1;
layout(location = 1) out vec4 out2;
layout(location = 2) out vec4 out3;
vec3 blockGrain(vec3 c, vec3 wp, vec3 n, int mat) {
vec3 q = (wp - n * 0.03) * 16.0;
float px = maxOf(fwidth(wp.xz) + fwidth(wp.yy)) * 16.0;
float keep = 1.0 - smoothstep(0.5, 2.0, px);
if (keep <= 0.0) return c;
float amount = mat == MAT_LEAVES ? 0.42 : (mat == MAT_WOOD ? 0.20 : (mat == MAT_SNOW || mat == MAT_SAND ? 0.06 : 0.16));
return c * (1.0 + (hash13(floor(q)) - 0.5) * amount * keep);
}
void main() {
float r = max(length(vPlayerPos.xz), abs(vPlayerPos.y));
if (r < far - 24.0 + 16.0 * blueNoise(gl_FragCoord.xy).b) discard;
vec3 n = normalize(vNormal);
vec3 wp = vPlayerPos + cameraPosition;
bool turf = vMaterial == MAT_TURF;
int mat = turf ? MAT_DEFAULT : vMaterial;
vec3 c = blockGrain(vColor.rgb, wp, n, mat);
bool green = mat == MAT_LEAVES || turf;
if (turf && abs(n.y) < 0.5) { c = mix(vec3(0.525, 0.376, 0.263), c, 0.28); green = false; }
vec3 tint = green ? vColor.rgb / max(maxOf(vColor.rgb), 1e-3) : vec3(1.0);
farSurface(c / max(tint, vec3(1e-3)), tint, n, vLight, 1.0, wp, mat, out1, out2, out3);
}

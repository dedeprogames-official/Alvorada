#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define DH_WATER
#define PROGRAM_DH_WATER
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferProjectionInverse;
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
uniform float viewHeight;
uniform float far;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform int frameCounter;
#define saturate(x) clamp(x, 0.0, 1.0)
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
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
float encodeWaterDist(float d) { return max(saturate(log2(max(d, 0.05) / 0.05) / 20.0), 4.0 / 65535.0); }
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
vec4 blueNoise(vec2 fragCoord) {
vec4 n = texelFetch(bluenoisetex, ivec2(fragCoord) & 127, 0);
#ifdef TAA
n = fract(n + float(frameCounter % 64) * vec4(0.61803399, 0.75487767, 0.56984029, 0.41421356));
#endif
return n;
}
#define MAT_DEFAULT 0
#define MAT_WATER 1
#define MAT_GLASS 30
const float WATER_TEX_TILE = 16.000000;
const float WATER_TEX_PERIOD = 6.000000;
const float WATER_SLOPE_RANGE = 0.880000;
const float WATER_HEIGHT_RANGE= 0.372714;
#ifndef VOXY_PATCH
uniform sampler3D waterTex;
uniform float stillNight;
uniform float nearSea;
#define waterTap(p) textureLod(waterTex, p, 0.0)
#else
vec4 waterTap(vec3 uvw) {
vec3 x = uvw * vec3(128.0, 128.0, 64.0) - 0.5;
ivec3 i = ivec3(floor(x));
vec3 f = x - vec3(i);
const ivec3 M = ivec3(127, 127, 63);
vec4 s = vec4(0.0);
for (int k = 0; k < 8; k++) {
ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2);
vec3 w = mix(1.0 - f, f, vec3(o));
s += texelFetch(waterTex, (i + o) & M, 0) * (w.x * w.y * w.z);
}
return s;
}
#endif
float gBroad = 0.0;
#define SEA_HERE max(nearSea, gBroad)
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
struct WaterSurface {
vec2 slope;
float height;
float variance;
};
vec4 waterTexSmooth(vec2 uv, float z) {
const vec2 res = vec2(128.0);
vec2 pt = uv * res - 0.5;
vec2 f = fract(pt);
vec2 ip = floor(pt);
vec2 f2 = f * f;
vec2 f3 = f2 * f;
vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
vec2 w3 = f3 / 6.0;
vec2 w2 = 1.0 - w0 - w1 - w3;
vec2 g0 = w0 + w1;
vec2 g1 = w2 + w3;
vec2 c0 = (ip - 1.0 + w1 / g0 + 0.5) / res;
vec2 c1 = (ip + 1.0 + w3 / g1 + 0.5) / res;
return g0.y * (g0.x * waterTap(vec3(c0.x, c0.y, z)) + g1.x * waterTap(vec3(c1.x, c0.y, z)))
+ g1.y * (g0.x * waterTap(vec3(c0.x, c1.y, z)) + g1.x * waterTap(vec3(c1.x, c1.y, z)));
}
float gWaterOpen = 1.0;
WaterSurface waterSurface(vec2 xz, float t, float dist, float pixelAngle, float cosView) {
WaterSurface w;
w.slope = vec2(0.0);
w.height = 0.0;
w.variance = 0.0;
float foot = dist * pixelAngle / max(cosView, 0.06);
vec2 there = xz + vec2(cameraPositionInt.xz) - mod(vec2(cameraPositionInt.xz), WATER_WRAP);
float gust = noise2(there / 170.0 + t * 0.004) * 0.6 + noise2(there / 53.0 + 5.0 - t * 0.006) * 0.4;
float storm = rainStrength * gWaterOpen;
float gale = 1.0 + 0.45 * storm + 0.75 * thunderStrength * storm;
float ruffle = mix(smoothstep(0.42, 0.80, gust), 1.0, 0.7 * storm);
float calm = (1.0 - SEA_HERE) * (1.0 - storm);
float asleep = stillNight * (1.0 - storm);
const float scales[5] = float[5](10.0, 4.0, 1.0, 0.3125, 0.078125);
const float weights[5] = float[5](0.095, 0.240, 0.460, 0.400, 0.170);
for (int i = 0; i < 5; i++) {
float tile = WATER_TEX_TILE * scales[i];
float texel = tile / 128.0;
float keep = saturate(1.70 - foot / (texel * 8.0));
float patchy = i < 2 ? 1.0 : (i == 2 ? mix(0.42, 1.12, ruffle) : (i == 3 ? mix(0.10, 1.18, ruffle) : mix(0.04, 1.10, ruffle)));
float wgt = weights[i] * WATER_WAVE_SCALE * patchy * gale * mix(1.0, i < 2 ? LAKE_CALM_BIG : LAKE_CALM_SMALL, calm) * mix(1.0, i < 2 ? 0.55 : NIGHT_CALM, asleep);
float rms = 0.156 * wgt;
w.variance += rms * rms * (1.0 - keep * keep);
if (keep <= 0.0) continue;
vec2 uv = xz / tile + vec2(0.37, 0.61) * float(i);
float z = t / (WATER_TEX_PERIOD * sqrt(scales[i]));
#ifdef VOXY_PATCH
vec4 s = waterTap(vec3(uv, z));
#else
vec4 s = i < 3 ? waterTexSmooth(uv, z) : waterTap(vec3(uv, z));
#endif
w.slope += (s.rg * 2.0 - 1.0) * WATER_SLOPE_RANGE * wgt * keep;
w.height += (s.b * 2.0 - 1.0) * WATER_HEIGHT_RANGE * scales[i] * wgt * keep;
}
float micro = mix(0.003, 0.010, ruffle) * WATER_WAVE_SCALE * mix(1.0, LAKE_CALM_MICRO, calm) * mix(1.0, NIGHT_CALM, asleep);
w.variance += micro * micro;
return w;
}
float fallingVeil(vec2 q, float t) {
float wander = (noise2(vec2(q.x * 0.7, q.y * 0.25 + t * 0.8)) - 0.5) * 0.16;
return noise2(vec2((q.x + wander) * 2.3, q.y * 0.34 + t * 1.9)) * 0.48
+ noise2(vec2((q.x + wander) * 5.9 + 7.0, q.y * 0.62 + t * 3.6)) * 0.32
+ noise2(vec2(q.x * 13.0 + 3.0, q.y * 1.10 + t * 6.4)) * 0.20;
}
vec3 fallingShape(vec2 q, float t, float e) {
vec3 h = vec3(0.0);
for (int k = 0; k < 3; k++) h[k] = fallingVeil(q + (k == 0 ? vec2(0.0) : (k == 1 ? vec2(e, 0.0) : vec2(0.0, e))), t);
return vec3(h.x, h.yz - h.x);
}
vec2 fallingCoord(vec3 playerPos, vec3 n) {
vec3 a = abs(n);
return vec2(a.x > a.z ? playerPos.z + cameraPositionFract.z + float(cameraPositionInt.z % 2560) : playerPos.x + cameraPositionFract.x + float(cameraPositionInt.x % 2560),
playerPos.y + cameraPositionFract.y + float(cameraPositionInt.y));
}
const float TOUCH_FALLS = 1.0, TOUCH_PANE = 0.976;
vec3 waterNormal(WaterSurface w) {
return normalize(vec3(-w.slope.x, 1.0, -w.slope.y));
}
#ifdef SURFACE_SHORE
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
#endif
#define FAR_GLASS_MARK 0.75
void farWaterRecord(vec3 pos, vec3 n, vec2 light, vec3 tint, bool stands, float t, out vec4 data, out vec4 aux) {
float dist = length(pos);
vec3 V = -pos / max(dist, 1e-4);
vec3 Nw;
float rough, falls = 0.0;
if (abs(n.y) > 0.5) {
float pixelAngle = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
WaterSurface w = waterSurface(waterCoord(pos), t, dist, pixelAngle, abs(V.y));
Nw = waterNormal(w);
if (n.y < 0.0) Nw = -Nw;
rough = saturate(sqrt(w.variance) * 2.5);
} else if (stands) {
Nw = n;
rough = 0.0;
falls = TOUCH_PANE;
} else {
vec2 q = fallingCoord(pos, n);
const float e = 0.04;
vec2 dh = fallingShape(q, t, e).yz;
vec3 across = abs(n.x) > abs(n.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
Nw = normalize(n - (across * dh.x + vec3(0.0, 1.0, 0.0) * dh.y) / e * 0.16);
rough = 0.30;
falls = TOUCH_FALLS;
}
float bright = max((tint.r + 2.0 * tint.g + tint.b) * 0.25, 1e-3);
float co = (tint.r - tint.b) / bright, cg = (tint.g - 0.5 * (tint.r + tint.b)) / bright;
data = vec4(encodeNormal(Nw), encodeWaterDist(dist), 1.0);
aux = vec4(pack2x8(vec2(light.y, rough)), pack2x8(clamp(vec2(co, cg) * 0.125 + 0.5, 0.0, 1.0)), pack2x8(vec2(light.x, falls)), 1.0);
}
void farGlassRecord(vec3 pos, vec3 n, vec2 light, vec3 srgb, float opacity, int mat, out vec4 data, out vec4 aux) {
data = vec4(encodeNormal(n), encodeWaterDist(length(pos)), FAR_GLASS_MARK);
aux = vec4(pack2x8(light.yx), pack2x8(srgb.rg), pack2x8(vec2(srgb.b, opacity)), (float(mat) + 0.25) / 255.0);
}
in vec2 vLight;
in vec4 vColor;
in vec3 vNormal;
in vec3 vPlayerPos;
flat in int vMaterial;
uniform sampler2D depthtex1;
/* RENDERTARGETS: 8,9 */
layout(location = 0) out vec4 waterData;
layout(location = 1) out vec4 waterAux;
void main() {
float r = max(length(vPlayerPos.xz), abs(vPlayerPos.y));
if (r < far - 24.0 + 16.0 * blueNoise(gl_FragCoord.xy).b) discard;
vec3 n = normalize(vNormal);
if (texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).r < 1.0) discard;
if (vMaterial == MAT_WATER) {
farWaterRecord(vPlayerPos, n, vLight, vColor.rgb / max(maxOf(vColor.rgb), 1e-3), false, frameTimeCounter, waterData, waterAux);
} else {
farGlassRecord(vPlayerPos, n, vLight, vColor.rgb, vColor.a, vMaterial == MAT_DEFAULT ? MAT_GLASS : vMaterial, waterData, waterAux);
}
}

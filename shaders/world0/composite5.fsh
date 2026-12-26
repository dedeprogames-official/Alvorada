#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_COMPOSITE5
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform float viewWidth;
uniform float viewHeight;
#define saturate(x) clamp(x, 0.0, 1.0)
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec2 viewSize() { return vec2(viewWidth, viewHeight); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
uniform sampler2D colortex4;
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
vec3 stateFetch(int i);
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0
#endif
const int STATE_EXPOSURE = 7;
vec3 stateFetch(int i) {
return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
#define BLOOM_TILES 7
vec4 bloomTileRect(float lod) {
float s = exp2(-lod);
if (lod < 1.5) return vec4(0.0, 0.0, s, s);
return vec4(0.51, 0.5 - exp2(1.0 - lod) + (lod - 2.0) * 0.012, s, s);
}
const vec4 ZONE_RECT = vec4(0.0, 0.60, 0.0625, 0.0625);
in vec2 vUv;
uniform sampler2D colortex0;
const bool colortex0MipmapEnabled = true;
/* RENDERTARGETS: 12 */
layout(location = 0) out vec4 bloomOut;
vec3 tile(float lod) {
vec4 rect = bloomTileRect(lod);
vec2 t = (vUv - rect.xy) / rect.zw;
vec2 guard = 2.5 / (rect.zw * viewSize());
if (t.x < -guard.x || t.y < -guard.y || t.x > 1.0 + guard.x || t.y > 1.0 + guard.y) return vec3(0.0);
t = saturate(t);
vec2 texel = exp2(lod) / viewSize();
vec3 acc = vec3(0.0);
float wsum = 0.0;
for (int y = -2; y <= 3; y++) {
for (int x = -2; x <= 3; x++) {
vec2 o = vec2(float(x), float(y)) - 0.5;
float w = (1.0 - abs(o.x) / 3.5) * (1.0 - abs(o.y) / 3.5);
vec3 c = textureLod(colortex0, t + o * texel, lod).rgb;
acc += min(c, vec3(160.0)) * w;
wsum += w;
}
}
return acc / wsum;
}
#if defined LOCAL_EXPOSURE && defined AUTO_EXPOSURE
vec3 zone() {
vec2 t = (vUv - ZONE_RECT.xy) / ZONE_RECT.zw;
vec2 guard = 2.5 / (ZONE_RECT.zw * viewSize());
if (t.x < -guard.x || t.y < -guard.y || t.x > 1.0 + guard.x || t.y > 1.0 + guard.y) return vec3(0.0);
t = saturate(t);
float ex = max(stateFetch(STATE_EXPOSURE).r, 0.25) / 0.18;
vec2 reach = vec2(viewHeight / viewWidth, 1.0) * 0.105, acc = vec2(0.0);
float wsum = 0.0;
for (int y = 0; y < 9; y++) {
for (int x = 0; x < 9; x++) {
vec2 o = (vec2(float(x), float(y)) - 4.0) / 4.5;
float w = max(1.0 - dot(o, o), 0.0);
if (w <= 0.0) continue;
vec2 q = t + o * reach;
if (minOf(min(q, 1.0 - q)) < 0.0) continue;
float l = clamp(log2(max(luminance(textureLod(colortex0, q, 4.0).rgb) * ex, 1e-4)), -7.0, 5.0);
acc += vec2(l, l * l) * w;
wsum += w;
}
}
return vec3(acc / max(wsum, 1e-4), 0.0);
}
#endif
void main() {
vec3 c = vec3(0.0);
#ifdef BLOOM
for (int i = 0; i < BLOOM_TILES; i++) c += tile(float(i + 1));
#endif
#if defined LOCAL_EXPOSURE && defined AUTO_EXPOSURE
c += zone();
#endif
bloomOut = vec4(c, 1.0);
}

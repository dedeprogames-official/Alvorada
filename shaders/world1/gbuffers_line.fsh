#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define GB_LINE
#define GB_BASIC
#define PROGRAM_GBUFFERS_LINE
#define WORLD_END
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferProjection;
uniform int frameCounter;
#define saturate(x) clamp(x, 0.0, 1.0)
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 srgbToLinear(vec3 c) {
return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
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
#ifdef FAR_TERRAIN
const float FAR_CODE = 65536.0;
#endif
float linearDepth(float depth) {
#ifdef FAR_TERRAIN
if (depth >= 1.0) return (depth - 1.0) * FAR_CODE;
#endif
float z = depth * 2.0 - 1.0;
return gbufferProjection[3][2] / (z + gbufferProjection[2][2]);
}
#ifndef VOXY_PATCH
uniform sampler2D bluenoisetex;
#endif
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
#define MAT_VINE 7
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
#define MAT_WOOD 45
#define MAT_MASONRY 46
#define MAT_CLOTH 47
#define MAT_GLAZED 48
#define MAT_ORE 49
#define MAT_UNLIT 60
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
#if defined WATER_RIPPLES && defined IRIS_FEATURE_CUSTOM_IMAGES && !defined WORLD_NETHER
#define RIPPLES_ON
#endif
#ifdef RIPPLES_ON
#ifdef RIPPLE_WRITER
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
#endif
#endif
#ifdef SURFACE_SHORE
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
#endif
#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D colortex4;
#endif
#endif
void surfaceMaterial(inout GBufferData g, inout vec3 srgb, float molten, float lightLevel) {
if ((g.material == MAT_DEFAULT || g.material == MAT_MASONRY) && srgb.r > srgb.b * 1.12 && srgb.g > srgb.b * 1.10 && abs(srgb.r - srgb.g) < 0.10) srgb = mix(srgb, vec3(0.98, 0.95, 1.00) * luminance(srgb), 0.55);
vec2 sp = matSpecular(g.material, srgbToLinear(srgb));
g.smoothness = sp.x;
g.f0 = sp.y;
g.emission = matEmission(g.material, srgb, lightLevel);
if (g.material == MAT_GEM) g.f0 = max(g.f0, 0.22);
if (molten >= 0.0) g.emission = 0.05 + 0.44 * molten * sqrt(molten);
}
uniform sampler2D gtexture;
uniform sampler2D colortex4;
const vec4 REGION_STATE = vec4(288.0, 512.0, 32.0, 32.0);
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0
#endif
const int STATE_EXPOSURE = 7;
uniform sampler2D depthtex1;
uniform int renderStage;
in vec2 vUv;
in vec2 vLight;
in vec4 vColor;
in vec3 vNormal;
in vec3 vWorldPos;
flat in int vMaterial;
flat in float vLightLevel;
in vec4 vTangent;
#ifdef GB_PIECES
vec4 gSprite;
vec4 spriteIn() { return vSprite; }
#define vSprite gSprite
#endif
#ifdef LABPBR
uniform sampler2D normals;
#endif
uniform float alphaTestRef;
#if defined GB_ALBEDO_ONLY
/* RENDERTARGETS: 2 */
layout(location = 0) out vec4 out2;
#else
/* RENDERTARGETS: 1,2,3,0 */
layout(location = 0) out vec4 out1;
layout(location = 1) out vec4 out2;
layout(location = 2) out vec4 out3;
layout(location = 3) out vec4 out0;
#endif
void main() {
#ifdef GB_PIECES
gSprite = spriteIn();
{
vec4 whole;
ivec2 sizes = textureSize(normals, 0).x > 1 ? textureSize(normals, 0) : textureSize(gtexture, 0);
if (carveHolds(sizes, gSprite, whole) >= 0) gSprite = whole;
}
#endif
vec4 tex = vec4(1.0);
#ifdef GB_ALBEDO_ONLY
vec3 charm = tex.rgb * vColor.rgb * tex.a;
out2 = vec4(charm * 0.95, 0.0);
out3 = vec4(0.0, 0.0, maxOf(charm) * 0.50, 0.0);
#else
vec4 col = tex;
col.rgb *= vColor.rgb;
float ao = 1.0;
col.a *= vColor.a;
bool ownLight = false;
float burning = -1.0;
float molten = -1.0;
if (col.a < max(alphaTestRef, 0.004)) discard;
if (col.a < 0.97 && col.a < blueNoise(gl_FragCoord.xy).g) discard;
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX && !defined DEPTHER_OUTLINE && defined MC_RENDER_STAGE_OUTLINE
if (renderStage == MC_RENDER_STAGE_OUTLINE) discard;
#endif
#ifdef MC_RENDER_STAGE_OUTLINE
if (renderStage != MC_RENDER_STAGE_OUTLINE)
#endif
{
float there = 0.0;
for (int k = 0; k < 9; k++) there = max(there, texelFetch(depthtex1, ivec2(gl_FragCoord.xy) + ivec2(k % 3 - 1, k / 3 - 1), 0).r);
if (there < 1.0 && linearDepth(gl_FragCoord.z) > linearDepth(there) * 1.015 + 0.25) discard;
}
GBufferData g;
g.material = vMaterial;
g.shade = 0;
g.flatNormal = normalize(vNormal);
g.normal = g.flatNormal;
g.blockLight = vMaterial == MAT_TORCH || vMaterial == MAT_SOUL || vMaterial == MAT_COPPER_FIRE ? vLight.x * 0.72 : vLight.x;
g.skyLight = vLight.y;
g.ao = ao;
surfaceMaterial(g, col.rgb, molten, vLightLevel);
if (ownLight) g.emission = 1.0;
bool hasNormalMap = false, ownSpec = false;
#ifdef CARVED_FACES
if (vCarve.w > 0.5 && !hasNormalMap) {
vec3 T = normalize(vTangent.xyz - g.flatNormal * dot(vTangent.xyz, g.flatNormal));
vec3 B = cross(g.flatNormal, T) * (vTangent.w < 0.0 ? -1.0 : 1.0);
g.normal = normalize(T * carveN.x + B * carveN.y + g.flatNormal * carveN.z);
g.ao *= carveSky;
col.rgb *= 1.0 + 0.20 * clamp(2.0 * carveO - 1.0, -0.5, 1.0);
}
#endif
encodeGBuffer(g, col.rgb, out1, out2, out3);
out0 = vec4(srgbToLinear(col.rgb) * (0.85 / max(texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(STATE_EXPOSURE, 0), 0).r, 0.05)), 1.0);
#endif
}

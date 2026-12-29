#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define PROGRAM_GBUFFERS_ENTITIES
#define WORLD_END
#define GB_ENTITIES
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
uniform vec3 shadowLightPosition;
uniform float viewHeight;
uniform float near;
uniform float frameTimeCounter;
uniform float rainStrength;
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
vec3 linearToSrgb(vec3 c) {
c = max(c, 0.0);
return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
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
#if defined WATER_RIPPLES && defined IRIS_FEATURE_CUSTOM_IMAGES && !defined WORLD_NETHER
#define RIPPLES_ON
#endif
const int RIPPLE_N = 1024;
const int RIPPLE_MASK = RIPPLE_N - 1;
const float RIPPLE_CELLS = 8.0;
const float RIPPLE_REACH = float(RIPPLE_N / 2) / RIPPLE_CELLS - 3.0;
ivec2 rippleCell(vec2 playerXZ) {
return cameraPositionInt.xz * int(RIPPLE_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * RIPPLE_CELLS));
}
#ifdef RIPPLES_ON
layout(rg32f) uniform image2D waterMarkImg;
layout(rg32f) uniform image2D waterLevelImg;
void rippleReportBody(vec3 p, bool boat) {
if (max(abs(p.x), abs(p.z)) > RIPPLE_REACH) return;
ivec2 c = rippleCell(p.xz) & RIPPLE_MASK;
vec2 lv = imageLoad(waterLevelImg, c).rg;
float now = float(frameCounter);
if (abs(now - lv.g) > 600.0) return;
float depth = lv.r - (p.y + cameraPosition.y);
if (depth < -1.2 || depth > 0.40) return;
vec2 m = imageLoad(waterMarkImg, c).rg;
if (depth > -0.02) m.r = now + (boat ? 0.25 : 0.0); else m.g = now;
imageStore(waterMarkImg, c, vec4(m, 0.0, 0.0));
}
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
#ifdef SURFACE_SHORE
#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
#define SHORE_ON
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
in vec2 vUv;
in vec2 vLight;
in vec4 vColor;
in vec3 vNormal;
in vec3 vWorldPos;
flat in int vMaterial;
flat in float vLightLevel;
in vec2 vPart;
in vec4 vTangent;
#ifdef GB_PIECES
vec4 gSprite;
vec4 spriteIn() { return vSprite; }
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
uniform vec4 entityColor;
#if defined GB_ALBEDO_ONLY
/* RENDERTARGETS: 2 */
layout(location = 0) out vec4 out2;
#else
/* RENDERTARGETS: 1,2,3 */
layout(location = 0) out vec4 out1;
layout(location = 1) out vec4 out2;
layout(location = 2) out vec4 out3;
#endif
float finerBy(int mat) {
#ifdef TAA
return matIsFoliage(mat) ? 0.50 : 0.66;
#else
return 1.0;
#endif
}
uniform int entityId;
void main() {
#ifdef GB_PIECES
gSprite = spriteIn();
{
vec4 whole;
ivec2 sizes = textureSize(normals, 0).x > 1 ? textureSize(normals, 0) : textureSize(gtexture, 0);
if (carveHolds(sizes, gSprite, whole) >= 0) gSprite = whole;
}
#endif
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
#ifdef CARVED_FACES
bool ownMaps = false;
#ifdef LABPBR
{
ownMaps = packMode > 0;
}
#endif
vec4 vCarve = vec4(0.0), vRect = vec4(0.0, 0.0, 1.0, 1.0);
bool carvable = !ownMaps && carveKind(0.0, vMaterial) != CARVE_NONE;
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
col.a *= vColor.a;
col.rgb = mix(col.rgb, entityColor.rgb, entityColor.a);
bool ownLight = false;
float burning = -1.0;
#if defined GB_ENTITIES && defined REAL_FIRE
if (entityId == 20003) {
vec2 f = flameAt(vPart.x - 0.5, 1.0 - vPart.y, frameTimeCounter, true, 0.0, 1.0);
if (f.y < blueNoise(gl_FragCoord.xy).r * 0.95 + 0.03) discard;
vec4 glow = flameLight(f.x, false);
col = vec4(linearToSrgb(glow.rgb), 1.0);
burning = glow.a;
}
#endif
if (entityId == 20001 && abs(vColor.r - 0.502) < 0.006 && abs(vColor.g - 0.502) < 0.006 && abs(vColor.b - 0.502) < 0.006) {
if (maxOf(tex.rgb) * 0.95 < blueNoise(gl_FragCoord.xy).r * 0.9 + 0.06) discard;
col = vec4(tex.rgb, 1.0);
ownLight = true;
}
float molten = -1.0;
if (col.a < max(alphaTestRef, 0.004)) discard;
if (col.a < 0.97 && col.a < blueNoise(gl_FragCoord.xy).g) discard;
#if defined GB_ENTITIES && defined RIPPLES_ON
rippleReportBody(vWorldPos - cameraPosition, entityId == 20002);
#endif
GBufferData g;
g.material = vMaterial;
g.shade = reliefShade;
g.flatNormal = normalize(vNormal);
g.normal = g.flatNormal;
g.blockLight = vMaterial == MAT_TORCH || vMaterial == MAT_SOUL || vMaterial == MAT_COPPER_FIRE ? vLight.x * 0.72 : vLight.x;
g.skyLight = vLight.y;
g.ao = ao;
surfaceMaterial(g, col.rgb, molten, vLightLevel);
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
encodeGBuffer(g, col.rgb, out1, out2, out3);
#endif
}

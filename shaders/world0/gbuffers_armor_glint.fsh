#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_FRAGMENT
#define GB_GLINT
#define PROGRAM_GBUFFERS_ARMOR_GLINT
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform vec3 shadowLightPosition;
uniform float viewHeight;
uniform float near;
uniform float rainStrength;
uniform int frameCounter;
float maxOf(vec2 v) { return max(v.x, v.y); }
float maxOf(vec3 v) { return max(v.x, max(v.y, v.z)); }
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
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
#define MAT_LAVA 2
#define MAT_LEAVES 3
#define MAT_STEM 10
bool matIsFoliage(int m) { return m >= MAT_LEAVES && m <= MAT_STEM; }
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
#endif
uniform sampler2D gtexture;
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
/* RENDERTARGETS: 2,3 */
layout(location = 0) out vec4 out2;
layout(location = 1) out vec4 out3;
float finerBy(int mat) {
#ifdef TAA
return matIsFoliage(mat) ? 0.50 : 0.66;
#else
return 1.0;
#endif
}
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
vec3 charm = tex.rgb * vColor.rgb * tex.a;
out2 = vec4(charm * 0.95, 0.0);
out3 = vec4(0.0, 0.0, maxOf(charm) * 0.50, 0.0);
}

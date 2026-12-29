#version 400 compatibility
#extension GL_ARB_shader_image_load_store : enable
#define STAGE_VERTEX
#define GB_LINE
#define GB_BASIC
#define PROGRAM_GBUFFERS_LINE
#define WORLD_NETHER
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform float viewWidth;
uniform float viewHeight;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform int frameCounter;
uniform int worldTime;
uniform int worldDay;
uniform int moonPhase;
uniform vec4 lightningBoltPosition;
uniform float soak;
uniform float snowStorm;
uniform float dryStorm;
uniform float cloudClock;
uniform float winterSnow;
uniform float inSwamp;
uniform float inDesert;
uniform float inOcean;
uniform float inJungle;
uniform float inWarped;
uniform float inBasalt;
const float TAU = 6.28318530717959;
#define saturate(x) clamp(x, 0.0, 1.0)
float minOf(vec2 v) { return min(v.x, v.y); }
float minOf(vec3 v) { return min(v.x, min(v.y, v.z)); }
float hash11(float p) {
p = fract(p * 0.1031);
p *= p + 33.33;
p *= p + p;
return fract(p);
}
const vec2 JITTER[16] = vec2[16](vec2(0.0, -0.166666667), vec2(-0.25, 0.166666667), vec2(0.25, -0.388888889), vec2(-0.375, -0.055555556), vec2(0.125, 0.277777778), vec2(-0.125, -0.277777778), vec2(0.375, 0.055555556), vec2(-0.4375, 0.388888889), vec2(0.0625, -0.462962963), vec2(-0.1875, -0.12962963), vec2(0.3125, 0.203703704), vec2(-0.3125, -0.351851852), vec2(0.1875, -0.018518519), vec2(-0.0625, 0.314814815), vec2(0.4375, -0.240740741), vec2(-0.46875, 0.092592593));
vec2 jitterPixels(int frame) { return JITTER[frame & 15]; }
vec2 taaJitterPixels() {
#ifdef TAA
return jitterPixels(frameCounter);
#else
return vec2(0.0);
#endif
}
vec2 taaJitterNdc() { return taaJitterPixels() * 2.0 / vec2(viewWidth, viewHeight); }
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
vec3 gSunDir;
vec3 gMoonDir;
vec3 gLightDir;
vec3 gUpView;
float gSunVis;
float gMoonVis;
float gDayFactor;
float gMoonPhaseLit;
float gTime;
float gCloudTime;
vec3 gShadeTint;
float gGolden;
vec3 gLate;
vec3 gStrikePos;
float gStrike;
float gStrikeLand;
vec2 gStrikeSeed;
float strikeFlicker(float t, float seed) {
float s = 0.0;
float at = 0.0;
for (int i = 0; i < 4; i++) {
float h = hash11(seed * 1.37 + float(i) * 7.31);
if (i == 0 || h > 0.36) {
float dt = t - at;
if (dt > 0.0) s += (i == 0 ? 1.0 : 0.30 + 0.70 * h) * exp(-dt * 13.0);
}
at += 0.07 + 0.17 * hash11(seed * 2.11 + float(i) * 3.17);
}
return min(s, 1.5);
}
void initStrike() {
gStrike = 0.0;
gStrikeLand = 0.0;
gStrikePos = vec3(0.0, 400.0, 0.0);
gStrikeSeed = vec2(0.0);
#ifdef LIGHTNING_FLASHES
{
const float PERIOD = 3.3;
float k = floor(gTime / PERIOD);
float r = hash11(k * 0.731 + 17.0);
if (r < 0.40 + 0.35 * inBasalt - 0.25 * inWarped) {
float az = TAU * hash11(k * 2.371 + 3.1), dist = mix(45.0, 210.0, hash11(k * 4.133 + 0.7));
gStrike = strikeFlicker(gTime - k * PERIOD - hash11(k * 1.917 + 2.0) * 1.6, k) * mix(0.45, 1.15, hash11(k * 5.71 + 1.0)) * 0.30 * LIGHTNING_BRIGHTNESS;
gStrikePos = vec3(cos(az) * dist, 84.0 + 18.0 * hash11(k * 6.13) - cameraPosition.y, sin(az) * dist);
gStrikeSeed = vec2(fract(r * 37.0), step(0.40, hash11(k * 8.93 + 4.0)));
}
}
#endif
gStrikeLand = gStrike;
return;
#ifdef LIGHTNING_FLASHES
float storm = thunderStrength * rainStrength;
if (storm > 0.05) {
const float PERIOD = 1.9;
float k = floor(gTime / PERIOD);
float r = hash11(k * 0.731 + 17.0);
if (r < 0.60 * storm) {
float t = gTime - k * PERIOD - hash11(k * 1.917 + 2.0) * 0.9;
float az = TAU * hash11(k * 2.371 + 3.1);
float dist = mix(220.0, 2400.0, pow(hash11(k * 4.133 + 0.7), 1.4));
gStrike = strikeFlicker(t, k) * mix(0.45, 1.15, hash11(k * 5.71 + 1.0)) * storm;
gStrikePos = vec3(cos(az) * dist, CLOUD_ALTITUDE + 45.0 + 70.0 * hash11(k * 6.13) - cameraPosition.y, sin(az) * dist);
gStrikeSeed = vec2(fract(r * 37.0), step(0.45, hash11(k * 8.93 + 4.0)));
}
}
#endif
if (lightningBoltPosition.w > 0.5) {
gStrike = max(gStrike, 0.75 + 0.45 * hash11(floor(gTime * 24.0)));
gStrikePos = vec3(lightningBoltPosition.x, CLOUD_ALTITUDE + 25.0 - cameraPosition.y, lightningBoltPosition.z);
gStrikeSeed = vec2(0.0);
}
gStrike *= LIGHTNING_BRIGHTNESS * mix(0.085, 1.0, gDayFactor);
gStrikeLand = gStrike * (lightningBoltPosition.w > 0.5 ? 1.0 : mix(1.0, 0.30, gDayFactor));
}
vec3 gAirVis = vec3(46.0, 1.3, 0.92);
vec2 gHazeLayer = vec2(40.0, 70.0);
float dayHash(float d) { return fract(sin(d * 12.9898 + 4.1414) * 43758.5453); }
vec3 airVisibilityNow() {
float t = float(worldTime);
float v = mix(14.0, 32.0, smoothstep(500.0, 4500.0, t));
v = mix(v, 46.0, smoothstep(5500.0, 8500.0, t));
v = mix(v, 17.0, smoothstep(9000.0, 12000.0, t));
v = mix(v, 34.0, smoothstep(13000.0, 16000.0, t));
v = mix(v, 14.0, smoothstep(21000.0, 23800.0, t));
float k = mix(dayHash(float(worldDay) - 1.0), dayHash(float(worldDay)), smoothstep(0.0, 3000.0, t));
#if AIR_DAY >= 0
k = float(AIR_DAY) * 0.1;
#endif
v *= exp2(mix(-0.55, 1.0, sqrt(k)));
float alpha = 1.3, albedo = 0.92;
v *= 1.0 + 1.4 * soak * (1.0 - rainStrength);
v *= mix(1.0, 0.55, inDesert); alpha = mix(alpha, 0.30, inDesert);
v *= mix(1.0, 0.62, max(inJungle, inSwamp)); alpha = mix(alpha, 0.55, max(inJungle, inSwamp)); albedo = mix(albedo, 0.97, max(inJungle, inSwamp));
v *= mix(1.0, 0.80, inOcean); alpha = mix(alpha, 0.70, inOcean); albedo = mix(albedo, 0.97, inOcean);
v *= mix(1.0, 1.60, winterSnow); alpha = mix(alpha, 1.45, winterSnow);
v = mix(v, max(v * mix(0.70, 0.50, thunderStrength), mix(14.0, 9.0, thunderStrength)), rainStrength * (1.0 - max(dryStorm, snowStorm)));
alpha = mix(alpha, 0.35, rainStrength);
albedo = mix(albedo, 0.97, rainStrength);
return vec3(max(v, 1.5), alpha, albedo);
}
void initGlobals() {
gSunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
gMoonDir = normalize(mat3(gbufferModelViewInverse) * moonPosition);
gLightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
gUpView = normalize(upPosition);
gSunDir = vec3(0.0, -0.8, -0.6); gMoonDir = -gSunDir;
gSunVis = smoothstep(-0.015, 0.048, gSunDir.y);
gMoonVis = smoothstep(-0.015, 0.075, gMoonDir.y);
gDayFactor = smoothstep(-0.14, 0.10, gSunDir.y);
float ph = abs(float(moonPhase) - 4.0) / 4.0;
gMoonPhaseLit = mix(0.12, 1.0, ph * ph);
gTime = frameTimeCounter;
gCloudTime = cloudClock;
float golden = smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - smoothstep(0.12, 0.40, gSunDir.y)) * (1.0 - 0.7 * rainStrength);
gGolden = golden;
#ifndef LATE_GOLD
#define LATE_GOLD 1.0
#endif
gLate = mix(vec3(1.0), vec3(1.17, 0.970, 0.60), LATE_GOLD * smoothstep(0.01, 0.10, gSunDir.y) * (1.0 - smoothstep(0.20, 0.60, gSunDir.y)) * (1.0 - rainStrength));
gShadeTint = mix(mix(vec3(1.0), vec3(0.89, 0.985, 1.13), 0.85 * gDayFactor * (1.0 - rainStrength)), vec3(0.60, 0.91, 1.21), 0.94 * golden);
gAirVis = airVisibilityNow();
{
float t = float(worldTime);
float stirred = smoothstep(500.0, 7000.0, t) * (1.0 - smoothstep(9000.0, 11800.0, t)) * step(t, 12000.0);
stirred = max(stirred, rainStrength);
gHazeLayer = vec2(mix(8.0, 60.0, stirred), mix(38.0, 80.0, stirred));
}
initStrike();
}
#define MAT_DEFAULT 0
#define MAT_UNLIT 60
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
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_tangent;
in vec4 at_midBlock;
out vec2 vUv;
out vec2 vLight;
out vec4 vColor;
out vec3 vNormal;
out vec4 vTangent;
out vec3 vWorldPos;
flat out int vMaterial;
flat out float vLightLevel;
#ifdef GB_PIECES
vec4 wholeSprite(vec2 atlas) {
vec2 ext = (vSprite.zw - vSprite.xy) * atlas;
vec3 l = 0.5 - at_midBlock.xyz / 64.0, N = gl_Normal;
if (abs(ext.x - ext.y) < 0.6) {
vec2 e = abs(N.y) > 0.5 ? l.xz : (abs(N.z) > 0.5 ? l.xy : l.zy);
return all(lessThan(abs(e - round(e)), vec2(0.02))) ? vSprite : vec4(0.0);
}
float n = max(ext.x, ext.y);
vec2 st;
if (N.y > 0.5) st = l.xz;
else if (N.y < -0.5) st = vec2(l.x, 1.0 - l.z);
else if (N.z > 0.5) st = vec2(l.x, 1.0 - l.y);
else if (N.z < -0.5) st = vec2(1.0 - l.x, 1.0 - l.y);
else if (N.x > 0.5) st = vec2(1.0 - l.z, 1.0 - l.y);
else if (N.x < -0.5) st = vec2(l.z, 1.0 - l.y);
else return vSprite;
vec2 corner = vUv * atlas - st * n;
if (ext.x > ext.y) corner.x = vSprite.x * atlas.x; else corner.y = vSprite.y * atlas.y;
corner = floor(corner + 0.5);
int k = int(n + 0.5);
if (k < 16 || (k & (k - 1)) != 0 || any(lessThan(vSprite.xy * atlas, corner - 0.6)) || any(greaterThan(vSprite.zw * atlas, corner + n + 0.6))
|| any(greaterThan(mod(corner + 0.5, n), vec2(1.0)))) return vSprite;
return vec4(corner, corner + n) / atlas.xyxy;
}
#endif
void main() {
initGlobals();
vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
vLight = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
vLight = saturate((vLight - 1.0 / 32.0) * (32.0 / 30.0));
vColor = gl_Color;
vMaterial = MAT_DEFAULT;
vLightLevel = -1.0;
#ifdef GB_UNLIT
vMaterial = MAT_UNLIT;
#endif
vec3 viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
#if defined CARVED_FACES || (defined GB_TERRAIN && defined WEAR)
if ((gl_VertexID & 3) == 0 && dot(viewPos, viewPos) < 110.0 * 110.0) {
uint entry = 0u;
ivec3 block = ivec3(0);
int side = 0;
#ifdef WEAR
if (textureSize(normals, 0).x > 1 && textureLod(gtexture, mc_midTexCoord, 4.0).a > 0.9)
entry = wearWrite((gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz, at_midBlock.xyz / 64.0, gl_Normal, at_tangent.xyz, vUv, vSprite, vec2(textureSize(gtexture, 0)),
(vMaterial + int(mc_Entity.x + 0.5) * 5) * 2 + (minOf(gl_Color.rgb) < 0.98 ? 1 : 0), block, side);
#endif
#ifdef CARVED_FACES
#ifdef GB_PIECES
carveAsk(textureSize(gtexture, 0), wholeSprite(vec2(textureSize(gtexture, 0))), carveKind(mc_Entity.x, vMaterial), entry, block, side);
#else
carveAsk(textureSize(gtexture, 0), vSprite, carveKind(mc_Entity.x, vMaterial), entry, block, side);
#endif
#endif
}
#endif
vNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
vec3 outward = vNormal;
gl_Position = gl_ProjectionMatrix * vec4(viewPos, 1.0);
gl_Position.xy += taaJitterNdc() * gl_Position.w;
vWorldPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
vWorldPos += cameraPosition;
vTangent = vec4(normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * at_tangent.xyz)), -at_tangent.w);
vNormal = vec3(0.0, 1.0, 0.0);
{
const float NEARER = 255.0 / 256.0;
vec4 a = gl_ProjectionMatrix * vec4((gl_ModelViewMatrix * gl_Vertex).xyz * NEARER, 1.0), b = gl_ProjectionMatrix * vec4((gl_ModelViewMatrix * vec4(gl_Vertex.xyz + gl_Normal, 1.0)).xyz * NEARER, 1.0);
vec2 size = vec2(viewWidth, viewHeight), along = (b.xy / b.w - a.xy / a.w) * size;
along /= max(length(along), 1e-6);
vec2 side = vec2(-along.y, along.x) * max(viewWidth / 1920.0 * 2.2, 2.0) / size;
if (side.x < 0.0) side = -side;
gl_Position = vec4((a.xy / a.w + ((gl_VertexID & 1) == 0 ? side : -side) + taaJitterNdc()) * a.w, a.zw);
vMaterial = MAT_UNLIT;
}
}

#version 430 compatibility
#define STAGE_COMPUTE
#define PROGRAM_SHADOWCOMP9
#define WORLD_OVERWORLD
#include "/lib/settings.glsl"
#include "/lib/mood.glsl"
uniform ivec3 cameraPositionInt;
uniform vec3 cameraPositionFract;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float thunderStrength;
uniform int frameCounter;
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
float gTime;
#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
#define VOXEL_LIGHT
#endif
const ivec3 VOX_SIZE = ivec3(192, 96, 192);
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
bool insideVoxels(vec3 c) { return all(greaterThanEqual(c, vec3(1.0))) && all(lessThan(c, vec3(VOX_SIZE - 1))); }
const uint VOX_TINT = 2u;
const uint VOX_SOLID = 4u;
uint voxelKind(uint v) { return v >> 28; }
bool voxelIsLeaf(uint v) { return (v >> 24) == ((VOX_TINT << 4) | 15u); }
#if defined REAL_SMOKE && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && !defined WORLD_END
#define SMOKE_ON
#endif
const int SMOKE_ROW = 1025, SMOKE_LIST = 1029, SMOKE_MAX = 10;
const float SMOKE_REACH = 260.0;
ivec2 smokeCell(int k, int turn) { return ivec2(k & 1023, SMOKE_ROW + (turn & 1) * 2 + ((k >> 10) & 1)); }
vec3 smokeFoot(uint v) {
ivec3 c = ivec3(int(v & 511u), int((v >> 18) & 511u) - 64, int((v >> 9) & 511u)), d = c - cameraPositionInt;
d.x = ((d.x + 256) & 511) - 256;
d.z = ((d.z + 256) & 511) - 256;
return vec3(d) + 0.5 - cameraPositionFract;
}
#if defined SMOKE_ON && defined SMOKE_WRITER
layout(r32ui) uniform uimage2D carveDirImg;
#endif
#ifdef SMOKE_ON
struct Fire { vec3 at; float top, wide, sky, many, roof, seed; bool open; vec4 low, high; };
vec2 smokeWind() {
float gust = 0.55 + 0.45 * sin(gTime * 0.23 + 1.7 * sin(gTime * 0.091));
return vec2(0.88, 0.47) * mix(0.10, 0.34, gust) * (1.0 + 1.3 * rainStrength + 1.6 * thunderStrength);
}
float smokeOpen(Fire s) { return (1.0 - s.roof) * smoothstep(0.30, 0.80, s.sky); }
float smokeWide(Fire s, float h) {
float r = s.wide * mix(1.0, 0.74, smoothstep(0.0, 2.2 * s.wide, h)) + 0.082 * h + 0.12 * (1.0 - exp(-h * 1.1));
return r * (1.0 + 2.6 * s.roof * smoothstep(0.66, 1.0, h / s.top));
}
vec3 smokeDrum(Fire s, vec2 wind) {
vec2 lean = wind * (0.30 * s.top * sqrt(s.top) / (1.0 + 0.35 * s.wide) * smokeOpen(s));
return vec3(s.at.xz + lean * 0.5, 0.5 * length(lean) + 0.18 * s.top + smokeWide(s, s.top) * 1.5 + 0.25);
}
const int SMOKE_DRUM = 512, SMOKE_WALLS = 80;
#endif
layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(r32ui) uniform uimage2D carveDirImg;
#ifdef VOXEL_LIGHT
uniform usampler3D voxelTex;
#endif
const int BINS = 40, FOUND = 56;
shared uint gSlot[2048];
vec4 bSum[BINS];
vec4 bKey[BINS];
int bGroup[BINS];
vec4 fAt[FOUND];
float fSky[FOUND];
void main() {
#ifdef SMOKE_ON
gTime = frameTimeCounter;
uint now = imageLoad(carveDirImg, ivec2(1021 + (frameCounter & 1), SMOKE_LIST)).r, before = imageLoad(carveDirImg, ivec2(1021 + ((frameCounter + 1) & 1), SMOKE_LIST)).r;
barrier();
bool first = gl_LocalInvocationIndex == 0u;
if (first) imageStore(carveDirImg, ivec2(1021 + ((frameCounter + 1) & 1), SMOKE_LIST), uvec4(0u));
if (now == 0u && before == 0u) { if (first) imageStore(carveDirImg, ivec2(1023, SMOKE_LIST), uvec4(0u)); return; }
for (int n = 0; n < 32; n++) {
int k = int(gl_LocalInvocationIndex) * 32 + n;
gSlot[k] = imageLoad(carveDirImg, smokeCell(k, frameCounter)).r;
imageStore(carveDirImg, smokeCell(k, frameCounter + 1), uvec4(0u));
}
memoryBarrierShared();
barrier();
if (!first) return;
int bins = 0, found = 0;
for (int k = 0; k < 2048; k++) {
uint v = gSlot[k];
if (v == 0u) continue;
vec3 at = smokeFoot(v);
float sky = float((v >> 27) & 15u) / 15.0;
if (dot(at, at) > SMOKE_REACH * SMOKE_REACH) continue;
if ((v >> 31) == 0u) {
if (found < FOUND) { fAt[found] = vec4(at + vec3(0.0, -0.05, 0.0), -1.0); fSky[found++] = sky; }
continue;
}
vec3 key = floor((at + cameraPositionFract + vec3(cameraPositionInt & 1023)) / 6.0);
int b = 0;
while (b < bins && any(notEqual(bKey[b].xyz, key))) b++;
if (b == bins) { if (bins == BINS) continue; bSum[b] = vec4(0.0); bKey[b] = vec4(key, 0.0); bGroup[b] = b; bins++; }
bSum[b] += vec4(at + vec3(0.0, -0.42, 0.0), 1.0);
bKey[b].w = max(bKey[b].w, sky);
}
for (int turn = 0; turn < 3; turn++) for (int i = 0; i < bins; i++) for (int j = i + 1; j < bins; j++) {
vec3 d = abs(bSum[i].xyz / bSum[i].w - bSum[j].xyz / bSum[j].w);
if (max(d.x, d.z) < 7.6 && d.y < 6.0) { int g = min(bGroup[i], bGroup[j]); bGroup[i] = g; bGroup[j] = g; }
}
for (int g = 0; g < bins; g++) {
vec4 all_ = vec4(0.0);
float sky = 0.0;
for (int i = 0; i < bins; i++) if (bGroup[i] == g) { all_ += bSum[i]; sky = max(sky, bKey[i].w); }
if (all_.w < 0.5 || found >= FOUND) continue;
fAt[found] = vec4(all_.xyz / all_.w, all_.w);
fSky[found++] = sky;
}
int pick[SMOKE_MAX], picked = 0;
bool used[FOUND];
for (int i = 0; i < found; i++) used[i] = false;
for (int n = 0; n < SMOKE_MAX; n++) {
int best = -1;
float least = 1e9;
for (int i = 0; i < found; i++) {
float far_ = length(fAt[i].xyz) / (1.0 + 0.45 * sqrt(max(fAt[i].w, 0.0)));
if (!used[i] && far_ < least) { least = far_; best = i; }
}
if (best < 0) break;
used[best] = true;
int at = picked++;
while (at > 0 && length(fAt[pick[at - 1]].xyz) > length(fAt[best].xyz)) { pick[at] = pick[at - 1]; at--; }
pick[at] = best;
}
for (int n = 0; n < picked; n++) {
vec4 f = fAt[pick[n]];
bool open_ = f.w > 0.0;
float top = open_ ? 3.0 + 6.0 * pow(f.w, 0.42) : 15.0, roof = 0.0;
#ifdef VOXEL_LIGHT
for (int h = 1; h < int(top) + 1; h++) {
vec3 c = voxelCoord(f.xyz + vec3(0.0, float(h) + 0.4, 0.0));
if (!insideVoxels(c)) break;
uint over_ = texelFetch(voxelTex, ivec3(c), 0).r;
if (voxelKind(over_) == VOX_SOLID || (voxelKind(over_) == VOX_TINT && !voxelIsLeaf(over_))) { top = float(h) - 0.15; roof = 1.0; break; }
}
#endif
vec4 low = vec4(25.5), high = vec4(25.5);
bool seen = false;
#ifdef VOXEL_LIGHT
seen = insideVoxels(voxelCoord(f.xyz + vec3(0.0, 1.5, 0.0)));
if (seen && (roof > 0.5 || !open_))
for (int d = 0; d < 4; d++) for (int j = 0; j < 2; j++) {
vec3 way = d == 0 ? vec3(1.0, 0.0, 0.0) : (d == 1 ? vec3(-1.0, 0.0, 0.0) : (d == 2 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 0.0, -1.0)));
float y = j == 0 ? 1.4 : max(top - 0.6, 1.4);
for (int k = 1; k <= 12; k++) {
vec3 c = voxelCoord(f.xyz + way * float(k) + vec3(0.0, y, 0.0));
if (!insideVoxels(c)) break;
uint wall_ = texelFetch(voxelTex, ivec3(c), 0).r;
if (voxelKind(wall_) == VOX_SOLID || (voxelKind(wall_) == VOX_TINT && !voxelIsLeaf(wall_))) { if (j == 0) low[d] = float(k) - 0.5; else high[d] = float(k) - 0.5; break; }
}
}
#endif
if (!seen && fSky[pick[n]] < 0.6) { top = min(top, 2.5); roof = 1.0; }
imageStore(carveDirImg, ivec2(SMOKE_WALLS + n * 2, SMOKE_LIST), uvec4(packUnorm4x8(low / 25.5)));
imageStore(carveDirImg, ivec2(SMOKE_WALLS + n * 2 + 1, SMOKE_LIST), uvec4(packUnorm4x8(high / 25.5)));
float o[8] = float[8](f.x, f.y, f.z, top, open_ ? 0.42 * sqrt(f.w) : 0.02, fSky[pick[n]], abs(f.w), (open_ ? 2.0 : 1.0) + 0.5 * roof);
for (int k = 0; k < 8; k++) imageStore(carveDirImg, ivec2(n * 8 + k, SMOKE_LIST), uvec4(floatBitsToUint(o[k])));
Fire s;
s.at = f.xyz; s.top = top; s.wide = o[4]; s.roof = roof; s.sky = fSky[pick[n]];
vec3 drum = smokeDrum(s, smokeWind());
imageStore(carveDirImg, ivec2(SMOKE_DRUM + n * 2, SMOKE_LIST), uvec4(packUnorm2x16(drum.xy / 800.0 + 0.5)));
imageStore(carveDirImg, ivec2(SMOKE_DRUM + n * 2 + 1, SMOKE_LIST), uvec4(uint(drum.z * 100.0) + 5u));
}
imageStore(carveDirImg, ivec2(1023, SMOKE_LIST), uvec4(uint(picked)));
#endif
}

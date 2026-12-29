#ifndef ALV_COMMON
#define ALV_COMMON

#include "/lib/settings.glsl"
#include "/lib/mood.glsl"

// ================================================================================================
//  Uniforms provided by Iris
// ================================================================================================
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowProjection;
uniform mat4 shadowProjectionInverse;

uniform vec3 cameraPosition;
uniform ivec3 cameraPositionInt;        // Iris: exact, never wrapped
uniform ivec3 previousCameraPositionInt;
uniform vec3 cameraPositionFract;
// The place of the eye for whatever lies still in the world and is worked out from a pattern. It is counted from the middle of 16384 blocks and not from their edge: with a plain "& 1023" everything began anew
// where everybody walks, at the origin, and every flake, spark and firefly in sight jumped at once
vec3 eyePlace() { return vec3(((cameraPositionInt + 8192) & 16383) - 8192) + cameraPositionFract; }
// A field of cells that drifts with the wind. The clock of the game begins anew every hour: the drift is made to fit, so that the field has then moved by just so many cells, and a cell counted
// by its rest (mod(cell, hourly(..))) stays the one it was. v: blocks per second
vec3 hourly(inout vec3 v, float cell) {
    vec3 k = round(v * 3600.0 / cell);
    v = k * cell / 3600.0;
    return mix(abs(k), vec3(4096.0), equal(k, vec3(0.0)));
}
uniform vec3 previousCameraPosition;
uniform vec3 sunPosition;
// What the wind moves leaves in colortex9 how far it has come since the last frame (parts of the screen, times this, around 0.5), its distance / 512 and a 1
#define SWAY_SCALE 32.0
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform vec3 fogColor;
uniform vec3 skyColor;

uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;
uniform float near;
uniform float far;
uniform float frameTime;
uniform float frameTimeCounter;
uniform float sunAngle;
uniform float rainStrength;
uniform float wetness;
uniform float thunderStrength;
uniform float nightVision;
uniform float blindness;
uniform float darknessFactor;
uniform float darknessLightFactor;
uniform float screenBrightness;
uniform float eyeAltitude;
uniform float centerDepthSmooth;

uniform int frameCounter;
uniform int worldTime;
uniform int worldDay;
uniform int moonPhase;
uniform int isEyeInWater;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform int heldItemId;       // item.properties
uniform int heldItemId2;

uniform int biome_precipitation;

uniform ivec2 eyeBrightnessSmooth;
// 0 under the open sky .. 1 under a roof or a dense wood, as far as the eye is concerned
float eyeIndoors() { return 1.0 - smoothstep(0.42, 0.97, float(eyeBrightnessSmooth.y) / 240.0); }
uniform ivec2 eyeBrightness;

uniform bool hideGUI;
uniform vec4 lightningBoltPosition;

// custom uniforms (shaders.properties): the traces the weather leaves
uniform float soak;          // wetness of the ground
uniform float bowFade;       // how much of the shower that has just passed still hangs in the air (lib/rainbow.glsl)
uniform float puddleFill;    // how far the puddles have filled
uniform float snowCover;     // snow that has settled
uniform float snowStorm;     // blizzard
uniform float dryStorm;      // sandstorm
uniform float coldSky;       // in a cold biome
uniform float cloudClock;    // seconds of the world's own clock, eased over jumps (shaders.properties)
uniform float yearNow;       // 0 spring, 1 summer, 2 autumn, 3 winter .. 4 (see SEASONS)
uniform float winterSnow;    // the snow that winter has laid over temperate lands
uniform float inSwamp;
uniform float inDesert;
uniform float inOcean;
uniform float inJungle;
uniform float inDarkForest;
uniform float inPaleGarden;
uniform float inCrimson;     // landscapes of the Nether (none of them: the wastes)
uniform float inWarped;
uniform float inSoul;
uniform float inBasalt;
#ifdef NO_SKY_WORLD
const float inCave = 0.0;    // (told by the light of the sky and by the height of the sea: half of the End was one)
#else
uniform float inCave;        // deep underground, no daylight
#endif
// the rain, as far as the eye has to do with it: deep in a cave nobody knows what weather it is
#define rainSeen (rainStrength * (1.0 - inCave))
uniform float lensWet;       // just came out of the water

#include "/lib/basics.glsl"
// how much of the wet, warm, glowing air of the tropics there is here (see airHue in lib/fog.glsl)
float airTropic() { return inJungle * AIR_BODY * M_AIR * (1.0 - rainStrength); }

vec2 taaJitterPixels() {
#ifdef TAA
    return jitterPixels(frameCounter);
#else
    return vec2(0.0);
#endif
}
vec2 viewSize()     { return vec2(viewWidth, viewHeight); }
vec2 viewTexel()    { return 1.0 / vec2(viewWidth, viewHeight); }
// jitter in NDC units (add to clip.xy * w in gbuffers, subtract from ndc when unprojecting)
vec2 taaJitterNdc() { return taaJitterPixels() * 2.0 / vec2(viewWidth, viewHeight); }

// ------------------------------------------------------------------------------------------------
// Depth.  Voxy and Distant Horizons draw terrain far beyond the game's own far plane, with a projection
// and a depth buffer of their own. All passes read depth through the functions below, which know both:
//     0 .. 1   what the game drew (0 .. 0.56: the hand)
//     1 .. 2   far terrain, as 1 + blocks / FAR_CODE
//     SKY_DEPTH and above: nothing there
// Without those mods they are plain texture reads.
// ------------------------------------------------------------------------------------------------
#if defined VOXY || defined DISTANT_HORIZONS
#define FAR_TERRAIN
#endif
// (chunk borders, F3+G: before the game draws them it wipes its depth, and whatever comes after the light would find nothing but sky. The copy without water and glass is still there, and
// nothing in it lies in front of what the game's own depth says, as long as that one is whole)
#if defined PROGRAM_COMPOSITE || defined PROGRAM_COMPOSITE1 || defined PROGRAM_COMPOSITE2 || defined PROGRAM_COMPOSITE3 || defined PROGRAM_COMPOSITE4 || defined PROGRAM_COMPOSITE5 || defined PROGRAM_FINAL
#define gameDepth0(p) min(texelFetch(depthtex0, p, 0).r, texelFetch(depthtex1, p, 0).r)
#define gameDepth0uv(u) min(textureLod(depthtex0, u, 0.0).r, textureLod(depthtex1, u, 0.0).r)
#else
#define gameDepth0(p) texelFetch(depthtex0, p, 0).r
#define gameDepth0uv(u) textureLod(depthtex0, u, 0.0).r
#endif
#ifdef FAR_TERRAIN
const float FAR_CODE  = 65536.0;
const float SKY_DEPTH = 1.9;
#if defined VOXY
uniform sampler2D vxDepthTexOpaque;
uniform sampler2D vxDepthTexTrans;
uniform mat4 vxProj;
uniform int vxRenderDistance;           // chunks
#define farDepthTex0 vxDepthTexTrans
#define farDepth1(p) texelFetch(vxDepthTexOpaque, p, 0).r
#define farProject vxProj
float worldFar() { return max(float(vxRenderDistance) * 16.0, far); }
#else
uniform sampler2D dhDepthTex0;
uniform sampler2D dhDepthTex1;
uniform mat4 dhProjection;
uniform int dhRenderDistance;           // blocks
#define farDepthTex0 dhDepthTex0
// (while the light is worked out the far water has not been drawn yet: the live depth is that of the solid land, and the copy is still last frame's. Afterwards it is the copy
// that counts. Where that is empty, because the mod draws no water, the live one does)
#if defined PROGRAM_DEFERRED || defined PROGRAM_DEFERRED1 || defined PROGRAM_DEFERRED2 || defined PROGRAM_DEFERRED3 || defined PROGRAM_DEFERRED4 || defined PROGRAM_DEFERRED5 || defined PROGRAM_DEFERRED6 || defined PROGRAM_DEFERRED7
#define farDepth1(p) texelFetch(dhDepthTex0, p, 0).r
#else
float farDepth1(ivec2 p) { float b = texelFetch(dhDepthTex1, p, 0).r; return b > 0.0 ? b : texelFetch(dhDepthTex0, p, 0).r; }
#endif
#define farProject dhProjection
float worldFar() { return max(float(dhRenderDistance), far); }
#endif
// near_: the game's depth, beyond: that of the far terrain at the same pixel
float mergeDepth(float near_, float beyond) {
    if (near_ < 1.0) return near_;
    if (beyond <= 0.0 || beyond >= 1.0) return 2.0;
    // (a reversed depth buffer runs from 1 to 0, and its projection says so)
    float ndc = farProject[2][2] > -0.5 ? beyond : beyond * 2.0 - 1.0;
    float z = farProject[3][2] / (ndc + farProject[2][2]);
    return z > 0.0 ? 1.0 + min(z / FAR_CODE, 0.85) : 2.0;
}
ivec2 depthPixel(vec2 uv) { return clamp(ivec2(uv * viewSize()), ivec2(0), ivec2(viewSize()) - 1); }
#define sceneDepth0(p) mergeDepth(gameDepth0(p), texelFetch(farDepthTex0, p, 0).r)
#define sceneDepth1(p) mergeDepth(texelFetch(depthtex1, p, 0).r, farDepth1(p))
#define sceneDepth0uv(u) sceneDepth0(depthPixel(u))
#define sceneDepth1uv(u) sceneDepth1(depthPixel(u))
#else
const float SKY_DEPTH = 1.0;
float worldFar() { return far; }
#define sceneDepth0(p) gameDepth0(p)
#define sceneDepth1(p) texelFetch(depthtex1, p, 0).r
#define sceneDepth0uv(u) gameDepth0uv(u)
#define sceneDepth1uv(u) textureLod(depthtex1, u, 0.0).r
#endif
// How far the edge of the world has dissolved into what lies behind it (0 solid .. 1 gone). p: from the eye
// (only the last tenth of the way: a tower that lets the clouds shine through is a ghost, not a tower far off)
// water: what is seen there is water (or lies behind it)
float worldEdgeFade(vec3 p, bool water) {
    float d = length(p.xz), r = d / worldFar();
#ifdef FAR_TERRAIN
    return smoothstep(0.90, 0.99, r);
#else
    // The game draws every chunk that begins within its distance, so the land ends in steps, between 1.00 and 1.08 of the way. Looked down on from a tower those are a
    // staircase in the sea, and there the last tenth dissolves. Seen along the ground nobody can tell them, and what stands up there against the sky, a spire, an airship,
    // is a landmark: it stays for as long as the game has it
    float down = smoothstep(0.05, 0.30, -p.y / max(d, 1.0));
    // (the sea is no landmark. From a balcony over a bay its last chunk drew a line right across the water, and past it the same sea went on in another colour: it goes over into it bit by bit)
    // (only for water: told by the height alone, beaches and the low country went with it. Told by the exact height it failed on the waves and on the rounding of a distant depth, and the sea
    // ended seen from high up in a ruled circle)
    float sea = 0.0;
#ifndef NO_SKY_WORLD
    if (water) sea = (1.0 - smoothstep(0.7, 2.6, abs(p.y + cameraPosition.y - 62.9))) * smoothstep(0.012, 0.045, -p.y / max(d, 1.0));
#endif
    return smoothstep(mix(mix(1.03, 0.90, down), 0.62, sea), mix(1.08, 0.99, max(down, sea)), r);
#endif
}

float worldEdgeFade(vec3 p) { return worldEdgeFade(p, false); }

// ------------------------------------------------------------------------------------------------
// Spaces.  "player" = camera centred, world aligned (what Iris docs call player/feet space, minus bob)
// ------------------------------------------------------------------------------------------------
vec3 projectAndDivide(mat4 m, vec3 p) {
    vec4 h = m * vec4(p, 1.0);
    return h.xyz / h.w;
}
// screen (uv, depth) in [0,1] -> view space, removing the TAA jitter that gbuffers applied
vec3 screenToView(vec2 uv, float depth) {
#ifdef FAR_TERRAIN
    if (depth >= 1.0) {
        // (exactly 1.0 stands for "in this direction")
        vec3 v = projectAndDivide(gbufferProjectionInverse, vec3(uv * 2.0 - 1.0 - taaJitterNdc(), 0.0));
        return v * (max((depth - 1.0) * FAR_CODE, 1.0) / -v.z);
    }
#endif
    vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
    ndc.xy -= taaJitterNdc();
    return projectAndDivide(gbufferProjectionInverse, ndc);
}
vec3 viewToScreen(vec3 viewPos) {
    vec3 ndc = projectAndDivide(gbufferProjection, viewPos);
    ndc.xy += taaJitterNdc();
    return ndc * 0.5 + 0.5;
}
vec3 viewToPlayer(vec3 viewPos)   { return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz; }
vec3 playerToView(vec3 playerPos) { return (gbufferModelView * vec4(playerPos, 1.0)).xyz; }
vec3 viewDirToWorld(vec3 d)       { return mat3(gbufferModelViewInverse) * d; }

// n rounds, but the compiler is not told so: it would write a short loop out round by round, and what is in it with it, and the pack would take longer to load. (Never where the counter picks from an
// array or a vector: then that has to be kept in memory, for every pixel of the picture. Eight numbers read that way made one pass three times as slow, whether anything burnt or not)
#define ROUNDS(n) ((n) + min(frameCounter, 0))

#ifdef WORLD_END
const vec3  HOLE_DIR    = vec3(-0.88242, 0.40674, 0.23644);     // the black hole: 75 degrees of yaw (behind the island for whoever arrives), 24 up
const float HOLE_RADIUS = 0.098;                                // how large its shadow looks (radians)
// 1 in the shadow of the hole: out of there comes nothing, not even the glow of the air or of the lens in front of it
float inHole(vec3 rd) { return 1.0 - smoothstep(HOLE_RADIUS * 0.84, HOLE_RADIUS * 1.08, acos(clamp(dot(rd, HOLE_DIR), -1.0, 1.0))); }
// Iris lets the light of a dimension climb in the south or in the north, nowhere else. The light of the End stands in the west, at 75
// degrees of yaw: so the world is turned by that much before it goes into the shadow map, and whoever asks the map turns along
vec3 endTurn(vec3 v)   { return vec3(v.x * 0.258819 - v.z * 0.965926, v.y, v.x * 0.965926 + v.z * 0.258819); }
vec3 endUnturn(vec3 v) { return vec3(v.x * 0.258819 + v.z * 0.965926, v.y, v.z * 0.258819 - v.x * 0.965926); }
#endif
#ifdef WORLD_NETHER
const float NETHER_LAVA_Y = 31.9;
#if !defined VOXY_PATCH && !defined PROGRAM_SHADOWCOMP7 && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && defined COLORED_LIGHT
uniform sampler2D lavaTex;
// How much of the glow of the sea of lava gets to p (relative to the eye): it rises, and stops at the first rock above the sea.
// soft: blocks over which it fades out under a roof
float lavaSight(vec3 p, float soft) {
    vec2 c = p.xz + cameraPositionFract.xz + 96.0;
    float rim = minOf(min(c, 192.0 - c));
    if (rim < 2.0) return 1.0;
    vec2 r = textureLod(lavaTex, c / 192.0, 0.0).rg;
    if (r.x < 1.0) return 1.0;                                     // (not written yet)
    // (towards the edge of the map it fades to what is assumed beyond it)
    return 1.0 - smoothstep(r.x - soft, r.x + soft, p.y + cameraPosition.y) * smoothstep(2.0, 16.0, rim);
}
#else
float lavaSight(vec3 p, float soft) { return 1.0; }
#endif
#endif
#ifndef VOXY_PATCH
// p: relative to the camera. (the map is nailed to the world in steps of two blocks. That offset has to be turned too, or its edges crawl)
vec3 toShadowFrame(vec3 p) {
#ifdef WORLD_END
    vec3 t = shadowModelView[3].xyz;
    t.z -= 100.0 * floor(t.z / 100.0 + 0.5);
    vec3 o = t * mat3(shadowModelView);
    return endUnturn(p + o) - o;
#else
    return p;
#endif
}
#endif
vec3 worldDirToView(vec3 d)       { return mat3(gbufferModelView) * d; }

// positive distance along the view axis for a depth buffer value
float linearDepth(float depth) {
#ifdef FAR_TERRAIN
    if (depth >= 1.0) return (depth - 1.0) * FAR_CODE;
#endif
    float z = depth * 2.0 - 1.0;
    return gbufferProjection[3][2] / (z + gbufferProjection[2][2]);
}

// ------------------------------------------------------------------------------------------------
// Per-frame globals. Call initGlobals() first thing in main().
// ------------------------------------------------------------------------------------------------
vec3  gSunDir;        // world space, unit
vec3  gMoonDir;       // world space, unit
vec3  gLightDir;      // world space, whichever body casts the shadow map
vec3  gUpView;        // view space up
float gSunVis;        // 0 below horizon .. 1 (soft horizon fade for the direct sun)
float gMoonVis;       // same for the moon
float gDayFactor;     // 1 day, 0 night (smooth, follows sun elevation)
float gMoonPhaseLit;  // 0.12 new moon .. 1 full moon
float gTime;          // seconds, animation clock
float gCloudTime;     // seconds, the clock of the sky: follows the time of the world
vec3  gShadeTint;     // colour cast of everything the sun does not reach
float gGolden;        // 1 in the golden hour
vec3  gLate;          // what the lower air does to the colour of a sun that is on its way down (1: nothing)

// Lightning. One strike at a time, the same for the clouds it lights from inside, the rain it shines
// through and the land below.
const vec3 STRIKE_COLOR = vec3(0.66, 0.77, 1.0);
const vec3 HELL_STRIKE  = vec3(1.0, 0.36, 0.085);     // (in the smoke of the Nether: fire, not frost)
vec3  gStrikePos;     // camera-relative position of the glowing channel inside the cloud (blocks)
float gStrike;        // its brightness right now, 0 .. ~1.5
float gStrikeLand;    // what of it reaches the air and the land under the cloud
vec2  gStrikeSeed;    // x: random number of this strike, y: 1 if it comes down to the ground far away

// a stroke and up to three weaker return strokes: the stutter that makes lightning look like lightning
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
#ifdef WORLD_NETHER
#ifdef LIGHTNING_FLASHES
    {
        // ash rubs against ash: dry lightning in the smoke under the roof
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
#endif
#ifdef LIGHTNING_FLASHES
    float storm = thunderStrength * rainStrength;
    if (storm > 0.05) {
        // sheet lightning somewhere in the storm, in irregular bursts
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
        // a real one (the game draws the bolt itself)
        gStrike = max(gStrike, 0.75 + 0.45 * hash11(floor(gTime * 24.0)));
        gStrikePos = vec3(lightningBoltPosition.x, CLOUD_ALTITUDE + 25.0 - cameraPosition.y, lightningBoltPosition.z);
        gStrikeSeed = vec2(0.0);
    }
    // (by night the eye is wide open: the same flash would burn everything white)
    gStrike *= LIGHTNING_BRIGHTNESS * mix(0.085, 1.0, gDayFactor);
    // A flash inside the cloud lights the cloud. What the deck lets down of it is lost in a grey day; by night it is all
    // there is. A bolt that comes down to the ground lights everything. (Every flash used to wash the whole land and the
    // rain in front of it white, every three seconds)
    gStrikeLand = gStrike * (lightningBoltPosition.w > 0.5 ? 1.0 : mix(1.0, 0.30, gDayFactor));
}

vec3 gAirVis = vec3(46.0, 1.3, 0.92);      // the haze of the day, set by initGlobals (see below and fog.glsl)
vec2 gHazeLayer = vec2(40.0, 70.0);         // how high the haze is stirred (blocks above the sea), and how fast it thins above that

// The haze of the day.  x: visibility in km, y: Angstrom exponent (small particles of dry air scatter the blue more, the
// droplets of humid air and the grains of dust all colours alike), z: how much of what they meet they scatter rather than absorb
float dayHash(float d) { return fract(sin(d * 12.9898 + 4.1414) * 43758.5453); }
vec3 airVisibilityNow() {
    float t = float(worldTime);                                         // 0: sunrise, 6000: noon, 12000: sunset
    // damp at dawn, clearest in the early afternoon, the dust of the day hanging in the evening light
    float v = mix(14.0, 32.0, smoothstep(500.0, 4500.0, t));
    v = mix(v, 46.0, smoothstep(5500.0, 8500.0, t));
    v = mix(v, 17.0, smoothstep(9000.0, 12000.0, t));
    v = mix(v, 34.0, smoothstep(13000.0, 16000.0, t));
    v = mix(v, 14.0, smoothstep(21000.0, 23800.0, t));
    // and every day its own air: some days the far hills are sharp, on others they are a breath
    // (the new day's air comes in with the morning)
    float k = mix(dayHash(float(worldDay) - 1.0), dayHash(float(worldDay)), smoothstep(0.0, 3000.0, t));
#if AIR_DAY >= 0
    k = float(AIR_DAY) * 0.1;                                           // (a fixed day, for comparing)
#endif
    v *= exp2(mix(-0.55, 1.0, sqrt(k)));                                // (more clear days than hazy ones, and no milky ones)
    // what the land and the weather do to it
    float alpha = 1.3, albedo = 0.92;
    v *= 1.0 + 1.4 * soak * (1.0 - rainStrength);                       // washed clean by the rain
    v *= mix(1.0, 0.55, inDesert);   alpha = mix(alpha, 0.30, inDesert); // dust
    v *= mix(1.0, 0.62, max(inJungle, inSwamp)); alpha = mix(alpha, 0.55, max(inJungle, inSwamp)); albedo = mix(albedo, 0.97, max(inJungle, inSwamp));
    v *= mix(1.0, 0.80, inOcean);    alpha = mix(alpha, 0.70, inOcean);  albedo = mix(albedo, 0.97, inOcean);
    v *= mix(1.0, 1.60, winterSnow); alpha = mix(alpha, 1.45, winterSnow);
    // In rain the air is damp, but the rain itself takes the dust out of it: the grey of a rainy view is the rain (fog.glsl),
    // not a thick haze. (At 6 km of haze everything near was under a milky veil)
    v = mix(v, max(v * mix(0.70, 0.50, thunderStrength), mix(14.0, 9.0, thunderStrength)), rainStrength * (1.0 - max(dryStorm, snowStorm)));
    alpha = mix(alpha, 0.35, rainStrength);
    albedo = mix(albedo, 0.97, rainStrength);
    return vec3(max(v, 1.5), alpha, albedo);
}

void initGlobals() {
    gSunDir   = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    gMoonDir  = normalize(mat3(gbufferModelViewInverse) * moonPosition);
    gLightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
#ifdef WORLD_END
    gLightDir = endTurn(gLightDir);
#endif
    gUpView   = normalize(upPosition);
#ifdef WORLD_NETHER
    // (the game stops the clock of this place at midnight. If a mod or a data pack lets it run, there is no sun here all the same)
    gSunDir = vec3(0.0, -0.8, -0.6); gMoonDir = -gSunDir;
#endif
    gSunVis   = smoothstep(-0.015, 0.048, gSunDir.y);
    gMoonVis  = smoothstep(-0.015, 0.075, gMoonDir.y);
    gDayFactor = smoothstep(-0.14, 0.10, gSunDir.y);
    float ph  = abs(float(moonPhase) - 4.0) / 4.0;          // 1 full .. 0 new
    gMoonPhaseLit = mix(0.12, 1.0, ph * ph);
    gTime     = frameTimeCounter;
    gCloudTime = cloudClock;
    // The golden hour lives on contrast of colour: the sun goes orange while the sky that fills the
    // shadows stays blue. Film and eye exaggerate it, and so does this.
    float golden = smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - smoothstep(0.12, 0.40, gSunDir.y)) * (1.0 - 0.7 * rainStrength);
    gGolden = golden;
    // Between the plain light of the afternoon and the fire of the last minutes lie two hours that belong to neither: the sun is still well up, but it comes through all the dust that the day
    // has stirred, and everything it touches is honey. The clear air of the tables knows no dust. (nothing of it is left when the sun stands high, and none is needed when it is red by itself)
#ifndef LATE_GOLD
#define LATE_GOLD 1.0
#endif
    gLate = mix(vec3(1.0), vec3(1.17, 0.970, 0.60), LATE_GOLD * smoothstep(0.01, 0.10, gSunDir.y) * (1.0 - smoothstep(0.20, 0.60, gSunDir.y)) * (1.0 - rainStrength));
    // (by day as well: what the sun does not reach is lit by nothing but a blue sky)
    gShadeTint = mix(mix(vec3(1.0), vec3(0.89, 0.985, 1.13), 0.85 * gDayFactor * (1.0 - rainStrength)), vec3(0.60, 0.91, 1.21), 0.94 * golden);
    gAirVis = airVisibilityNow();
    // The air near the ground lives through the day. The sun warms the land and the warm air rises: by the afternoon the haze is
    // stirred up hundreds of metres and the hills stand in it. As the sun sinks the land cools first, the air over it grows still,
    // and the haze settles into a shallow layer over the water and the fields, from which the hills rise clear and dark (and the
    // night and the dawn keep it there). Rain stirs it all up again
    {
        float t = float(worldTime);
        float stirred = smoothstep(500.0, 7000.0, t) * (1.0 - smoothstep(9000.0, 11800.0, t)) * step(t, 12000.0);
        stirred = max(stirred, rainStrength);
        gHazeLayer = vec2(mix(8.0, 60.0, stirred), mix(38.0, 80.0, stirred));
    }
    initStrike();
}

#endif // ALV_COMMON

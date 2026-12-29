#ifndef ALV_FOG
#define ALV_FOG

/*
    The air near the ground: one participating medium, lit in composite_fog.glsl.

      - molecules (Rayleigh), with the coefficients of the sky tables
      - haze: the aerosol of the lowest kilometre or two. How much of it there is follows the visibility of the day
        (Koschmieder: at that distance a dark hill stands out against the horizon by 2%). Clear after rain, milky on a humid
        summer afternoon, dusty over the desert, and no two days quite alike. It is what lays the hills one behind the other
      - droplets near the ground: mist at dawn, haze in the hollows, rain, the breath of swamps and jungles, storms of sand and
        snow. These have a shape: banks that drift with the wind

    Scale: by day a block is about two metres, and the air is that of a real day: a tower a hundred blocks off has lost three or four parts in a hundred of
    its contrast, enough for the eye to know that it stands behind the one in front of it and too little to call it haze; a hill a kilometre off is a
    little pale, and only what lies many kilometres away turns blue. (It used to stand for ten metres, to show depth. That is a fog no fair day has, and it
    was taken for one. With one metre, and hardly any of it near the eye, there was no air at all, and a view of islands or towers looked cut out and
    pasted on.) With the sun low the light has a long way through the lowest air and fills it: then
    a block stands for more, and beams and layers come out. Heights are compressed less: the haze of the lowlands stays in the lowlands.

    Needs common.glsl, atmosphere.glsl, noise.glsl.
*/

#ifndef AIR_DAY_SCALE
#define AIR_DAY_SCALE 2.0
#endif
const float AIR_SCALE    = 3.5;                                         // (metres of clean air to a block)
// ... and of the haze in it: by day, with a low sun, at night, in rain
float hazeScale() {
    float day = smoothstep(0.10, 0.42, gSunDir.y), up = smoothstep(-0.12, 0.02, gSunDir.y);
    return mix(mix(2.0, mix(6.0, AIR_DAY_SCALE, day), up), 7.5, rainStrength);
}
#ifndef AIR_ALPHA
#define AIR_ALPHA 0.55
#endif
#ifndef AIR_CLEAR_NEAR
#define AIR_CLEAR_NEAR 0.50
#endif
const vec3  AIR_RAYLEIGH = ATM_RAYLEIGH * (1e-3 * AIR_SCALE);           // per block, at the level of the sea
const float AIR_HR       = 8000.0 / 30.0;                               // (blocks) the molecules thin out above...
const float AIR_DAMP_H = 32.0;                                         // depth of the damp layer of the day (blocks)
#define HAZE_MIX gHazeLayer.x                                          // ... the haze is stirred evenly up to here above the sea
#define HAZE_H   gHazeLayer.y                                          // and thins out above that (both change over the day: common.glsl)
const float FOG_SEA_LEVEL = 62.0;
// Falling rain as a mean per block, for paths too long to march (the curtains average out over them). See fogMedium
float rainAirMean() { return rainStrength * mix(0.0008, 0.0020, thunderStrength) * (1.0 - max(dryStorm, snowStorm)); }
// (both per block at sea level: the rain thins out upwards with RAIN_H)
const float RAIN_H = 110.0;
// ... and the mist of a downpour, near the ground (per block at sea level, falling off with STORM_MIST_H)
const float STORM_MIST_H = 32.0;
float stormMist() { return rainStrength * thunderStrength * 0.0055 * (1.0 - max(dryStorm, snowStorm)); }
const vec3  AIR_LAMBDA   = vec3(680.0, 550.0, 440.0) / 550.0;           // (the wavelengths the sky's three coefficients stand for)

// how much of the molecules and of the haze there is at a height above the sea (blocks)
// The land is drawn thicker with air than it is (AIR_SCALE), to show its depth inside the few hundred blocks a world loads -
// but only near. Further out every block weighs less, AIR_NEAR / (AIR_NEAR + t), or the hills that a far-terrain mod draws
// kilometres away would drown in grey. (At 300 blocks the air is as it was; at 1000 a hill keeps nearly twice its contrast,
// at 3000 it is still there.) This is for the clear air, molecules and haze; mist and rain keep their full weight.
// And right in front of the eye there is less of it again: what is thirty steps away is seen in all its colour, whatever hangs between the
// hills. (The same air everywhere takes the blacks out of the foreground, and that is no depth but milk)
const float AIR_NEAR = 1200.0;
// (towards the sun it is there in full: with the light behind it the air between the trees is the brightest thing there is, and this is where trunks
// and crowns cut it into beams. near_: from airNear())
float airStretch(float t, float near_) { return mix(near_, 1.0, smoothstep(12.0, 140.0, t)) * AIR_NEAR / (AIR_NEAR + max(t, 0.0)); }
// (not all of it: a veil over the foreground takes away the dark shapes that beams need to be seen against)
#ifndef AIR_NEAR_SUN
#define AIR_NEAR_SUN 0.75
#endif
float airNear(float cosSun) { return mix(AIR_CLEAR_NEAR, mix(AIR_NEAR_SUN, 0.52, smoothstep(0.30, 0.65, gLightDir.y)), smoothstep(0.30, 0.88, cosSun) * smoothstep(-0.04, 0.03, gLightDir.y)); }
// integral of airStretch from t0 to t1
float airDepth(float t0, float t1) { return AIR_NEAR * log((AIR_NEAR + max(t1, 0.0)) / (AIR_NEAR + max(t0, 0.0))); }

vec2 airProfile(float h) {
    return vec2(exp(-max(h, -8.0) / AIR_HR), exp(-max(h - HAZE_MIX, 0.0) / HAZE_H));
}

// How many blocks of the layer at its full density a straight ray crosses: the layer has its full density up to h0 above the sea
// and thins out by e every H blocks above that. y: height of the start above the sea, mu: the ray's slope (rd.y), t: its length
float layerPath(float y, float mu, float t, float h0, float H) {
    if (abs(mu) < 1e-4) return t * exp(-max(y - h0, 0.0) / H);
    float sc = (h0 - y) / mu;                                           // where the ray crosses the top of the full layer
    float below, a = 0.0, b = t;                                        // [a, b]: the part of the ray above it
    if (mu > 0.0) { below = clamp(sc, 0.0, t); a = below; }
    else          { below = t - clamp(sc, 0.0, t); b = t - below; }
    float above = b > a ? H / mu * (exp(-(y + mu * a - h0) / H) - exp(-(y + mu * b - h0) / H)) : 0.0;
    return below + max(above, 0.0);
}

// The haze of the day (x: visibility in km, y: Angstrom exponent, z: single scattering albedo): see airVisibilityNow() in common.glsl.
// The sky tables take their aerosol from the same place
vec3 airVisibility() { return gAirVis; }

// The light of the sun in the haze has gone through more of it already than the light that falls on the ground: it is warmer, from the middle of the
// afternoon on (and through the morning), and there is more of it than one scattering says. This is what makes the side of the sun glow
#ifndef AIR_GLOW
#define AIR_GLOW 0.95
#endif
vec3 airSunTint() {
    float s = (1.0 - smoothstep(0.16, 0.72, gSunDir.y)) * smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - rainStrength);
    float low = (1.0 - smoothstep(0.10, 0.45, gSunDir.y)) * s;                      // (the lower it stands, the longer its beams)
    // (its colour lasts longer into the day than its strength: air that is lit by the sun is gold against the dark of a town, and grey only where the light is thin)
    float gold = (1.0 - smoothstep(0.30, 0.98, gSunDir.y)) * smoothstep(-0.05, 0.02, gSunDir.y) * (1.0 - rainStrength);
    return mix(vec3(1.0), vec3(1.20, 1.0, 0.66), max(gold, s)) * mix(1.0, AIR_GLOW, s) * mix(1.0, 1.10, low);
}

struct Haze {
    vec3 ext;       // extinction at the bottom of the stirred layer, per block
    vec3 sca;       // scattering
    vec3 tint;      // what colour its grains have (dust is not grey)
    float humid;    // 0 dry and clear .. 1 damp and milky
};
Haze hazeNow() {
    vec3 a = airVisibility();
    // (what the visibility says is the whole air: the molecules have their share of it at 550 nm)
    float ext550 = max(3.912 / a.x - ATM_RAYLEIGH.g, 0.004) * 1e-3 * hazeScale() * (FOG_DENSITY * M_HAZE);
    Haze h;
    // (down here the grains have drunk from the damp ground and grown: they scatter all colours nearly alike, so the haze shows the colour of
    // whatever lights it - gold towards the sun, the blue of the sky away from it - where the dry haze high up is blue by itself)
    // (by noon the sun has dried them, and the distance turns blue)
    h.ext = ext550 * pow(AIR_LAMBDA, vec3(-a.y * mix(AIR_ALPHA, 1.15, smoothstep(0.38, 0.85, gSunDir.y) * (1.0 - rainStrength))));
    h.tint = mix(vec3(1.0), vec3(1.0, 0.88, 0.70), inDesert * 0.8);
    h.sca = h.ext * a.z * h.tint;
    h.humid = saturate(14.0 / a.x);
    return h;
}

// how much damp there is in the lowest layer by day, per block
// (hardly any on a fair day: it belongs to the first and the last light)
float dampNow(Haze hz) { return mix(0.00045, 0.00130, hz.humid) * mix(0.55, 0.03, smoothstep(0.10, 0.42, gSunDir.y)) * gDayFactor * (1.0 - rainStrength); }

struct FogMedium {
    vec3 scaR;      // molecules (scattering = extinction)
    vec3 scaH;      // haze: scattering
    vec3 extH;      //       extinction
    float scaM;     // droplets, rain, dust and snow of storms: scattering
    float extM;     //       extinction
    vec3 tint;      // colour of those particles
};

#ifdef FAR_TERRAIN
// Beyond the last chunk of a far world (Voxy, Distant Horizons) the sea goes on. Out to here the air in front of it is marched
// like that in front of everything else, or a line would run across the water where the world ends; from there on it is left to
// the formula in farworld.glsl. t: blocks to the sea
float farAir(float t) { return smoothstep(1400.0, 4200.0, t); }
#else
float farAir(float t) { return 1.0; }
#endif

// how much mist there is right now: dawn, dusk (a little), rain (a lot)
float fogMistAmount() {
    float t = float(worldTime);
    // worldTime: 0 = 06:00.  mist builds before sunrise, burns off by mid-morning
    float dawn = smoothstep(21500.0, 23600.0, t) + (1.0 - smoothstep(100.0, 1400.0, t)) * step(t, 12000.0);
    float dusk = smoothstep(11400.0, 12800.0, t) * (1.0 - smoothstep(13600.0, 16000.0, t)) * 0.25;
    float night = smoothstep(13000.0, 15000.0, t) * (1.0 - smoothstep(21500.0, 23000.0, t)) * 0.20;
    return saturate(max(dawn, max(dusk, night))) * (MORNING_MIST * M_MIST) * (1.0 - rainStrength);
}

// ---- the air of the valley ------------------------------------------------------------------------
// Cold air is heavy. It runs down the slopes in the evening and lies in the low places until the sun has dried them: that is why a landscape is never as beautiful as in
// the first and the last hour of the day. The foot of a mountain dissolves, its peak stands clear; one row of trees behind the other, each a little paler; and over a lake
// the water smokes. It is a layer, not a fog: whoever stands in it sees what is near as clearly as ever (valleyNear), and the sky above him is open.
#ifndef VALLEY_AIR
#define VALLEY_AIR 1.0
#endif
const float VALLEY_H = 11.0;                                           // how fast it thins out above the floor (blocks)
// (rainRoof, and lavaTex with its texel 0: see program/shadowcomp_lava.glsl)
#include "/lib/rainroof.glsl"
// height of the lower part of the land around here (y in the world)
float valleyFloor() {
#if defined WORLD_OVERWORLD && defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && !defined VOXY_PATCH
    vec2 v = texelFetch(lavaTex, ivec2(0), 0).rg;
    if (v.g > 0.5) return min(v.r, cameraPosition.y - 2.0);                // (whoever has fallen below the valley, off an island in the sky, does not drag its mist along over his head)
#endif
    return min(clamp(cameraPosition.y - 14.0, 63.0, 84.0), cameraPosition.y - 2.0);                     // (nobody has looked: somewhere above the sea, but it does not climb along with whoever flies)
}
// how much of it there is, by the hour (per block, on the floor)
float valleyAir(Haze hz) {
    float t = float(worldTime);
    float dawn = smoothstep(22200.0, 23500.0, t) + (1.0 - smoothstep(800.0, 3300.0, t)) * step(t, 12000.0);
    float gold = smoothstep(9300.0, 11700.0, t) * (1.0 - smoothstep(12600.0, 13900.0, t)), night = smoothstep(12900.0, 14500.0, t) * (1.0 - smoothstep(21500.0, 23000.0, t));
    float a = max(max(0.0044 * dawn, 0.0030 * gold), max(0.0016 * night, 0.00055));
    return a * VALLEY_AIR * mix(0.75, 1.25, hz.humid) * (1.0 - rainStrength) * (1.0 - 0.85 * inDesert) * (FOG_DENSITY * M_HAZE);
}
float valleyNear(float t) { return smoothstep(18.0, 175.0, t); }

// ---- the body of the air --------------------------------------------------------------------------
// What a film crew does with a smoke machine: the light of a low sun needs something to stand in. A few steps away from the eye the air has a body, thin smoke that drifts, and
// everything in it becomes a picture of planes: the tree right here black and sharp, the next one softer, the one behind it a shape in the light. Whatever stands in the sun cuts its
// shadow into it. It lies over the ground of the valley, it is there in full when the sun is low and hardly at all at noon, and it reaches some two hundred blocks: the mountains behind it stay.
#ifndef BODY_LOW
#define BODY_LOW 0.0016
#endif
#ifndef BODY_NOON
#define BODY_NOON 0.0005
#endif
#ifndef BODY_TROPIC
#define BODY_TROPIC 0.0150
#endif
#ifndef SHAFT_SKY
#define SHAFT_SKY 0.22
#endif
#ifndef BODY_HIGH
#define BODY_HIGH 7.0
#endif
#ifndef BODY_REACH
#define BODY_REACH 175.0
#endif
// (it gives light and takes little away: what stands in it keeps its colour, and a dark trunk turns pale because light lies before it, not because it is hidden)
#ifndef BODY_TAKES
#define BODY_TAKES 0.42
#endif
#ifndef BODY_GOLD
#define BODY_GOLD 0.45
#endif
#ifndef BODY_KNEE
#define BODY_KNEE 0.9
#endif
// (the shade in it is as blue as the sky overhead, and dark)
#ifndef BODY_SKY
#define BODY_SKY vec3(0.06, 0.12, 0.26)
#endif
// ---- the filter before the lens -------------------------------------------------------------------
// Every film crew screws one before the lens for a day outdoors: a polariser. The sky a quarter of a circle away from the sun is polarised light, and it goes dark and deep; beside the sun it
// stays as it is. Only before a darker sky does one see that the air in front of it shines. (At noon it is turned back half way, or the top of the sky is ink)
#ifndef SKY_FILTER
#define SKY_FILTER 0.66
#endif
vec3 skyFilter(vec3 rd) {
    // (well away from the glow round the sun: laid over its rim the filter left a grey ring there)
    float f = (1.0 - smoothstep(0.10, 0.90, dot(rd, gSunDir))) * gDayFactor * (1.0 - rainStrength);
    return mix(vec3(1.0), SKY_FILTER * vec3(0.92, 0.99, 1.05), f * mix(1.0, 0.42, smoothstep(0.35, 0.80, gSunDir.y)));
}

// ---- the sky in the air ----------------------------------------------------------------------------
// The other half of a dense atmosphere, and the one that is there on every side. The air between here and there is lit by the whole sky, and that light is laid on top of whatever stands behind it:
// it takes nothing away, so nothing gets hidden, but every wall, trunk and tower wears a little more of the blue of the day the further off it stands, from the first few dozen blocks on.
// Nature does the same over kilometres; a world of blocks is over after two hundred, and with the true amount its air is not there at all.
#ifndef SKYLIT
#define SKYLIT 0.00046
#endif
#ifndef SKYLIT_REACH
#define SKYLIT_REACH 260.0
#endif
#ifndef SKYLIT_AHEAD
#define SKYLIT_AHEAD 0.70
#endif
// (the open square shines, the wood stays deep: most of this light has been sunlight a moment ago)
#ifndef SKYLIT_SHADE
#define SKYLIT_SHADE 0.10
#endif
#ifndef SKYLIT_SUN
#define SKYLIT_SUN vec3(1.06, 1.00, 0.94)
#endif
#ifndef SKYLIT_HUE
#define SKYLIT_HUE vec3(0.22, 0.64, 1.10)
#endif
// Against a low sun there is light enough in the air (haze, bodyAir, the shafts), and dark shapes to see it by. With this air on top of it a lake in the evening was milk and the pines before it were brown:
// it is for whoever has the sun at his side or behind him. 1: straight into a low sun
float litAgainst(float cosSun) { return smoothstep(-0.30, 0.45, cosSun) * (1.0 - smoothstep(0.34, 0.62, gSunDir.y)); }
// t: blocks to what is seen, amb: the light of the sky, cosSun: 1 towards the sun. (It is measured against what the eye is set to: under dark trees the pupil opens, and with a fixed amount
// of light in the air the wood stood in milk. Towards the sun there is gold in the air, and next to no blue)
vec3 skylitAir(float t, vec3 amb, float cosSun, float sunny) {
    float day = smoothstep(-0.10, 0.08, gSunDir.y), high = smoothstep(0.35, 0.85, gSunDir.y);
    t = t * t / (t + 18.0);                                                                 // (what stands right here is black where it is black)
    vec3 own = amb / max(luminance(amb), 1e-6);                                             // (at dusk it has the colours of the sky that is really there)
    vec3 hue = mix(own, SKYLIT_HUE / luminance(SKYLIT_HUE), smoothstep(0.0, 0.16, gSunDir.y));
    // (sunny: how much of the way lies in the sun. Within a few hundred steps that light is the sun's own, a little creamy; blue it is in the shade, and before the mountains)
    hue = mix(hue, SKYLIT_SUN / luminance(SKYLIT_SUN), 0.66 * (1.0 - max(litAgainst(cosSun), 0.85 * inJungle)) * sunny * smoothstep(0.02, 0.20, gSunDir.y) * (1.0 - smoothstep(220.0, 700.0, t)));
    return hue * (mix(1.0, SKYLIT_AHEAD, smoothstep(-0.10, 0.85, cosSun)) / max(stateFetch(STATE_EXPOSURE).r, 0.25)) * (SKYLIT * (1.0 + 1.1 * inJungle) * SKYLIT_REACH * (1.0 - exp(-t / SKYLIT_REACH)) * day * mix(0.55, 1.0, smoothstep(0.15, 0.50, gSunDir.y)) * mix(1.0, 0.72, high) * AIR_BODY * M_AIR * (1.0 - 0.75 * rainStrength));
}
// The air of the tropics. Where the jungle comes down to the sea the air is wet and warm, one could almost take hold of it: it glows on the side of the sun, and what stands in it, a palm tree
// ten steps away as well, wears its light. The gold of the sun and the blue of the sky lie in it together, and with so much water in the air the sum is a pale sea green. Behind one's back there
// is only the blue. Everywhere else the air is thin and clear: a wood by a lake is dark, and the sky over it is deep.
#ifndef AIR_SEA
#define AIR_SEA 1.0
#endif
vec3 airHue(float cosSun) {
    // (only while the sun is well up. The gold of the evening laid under a sea green is the yellow green of a poison gas: the last two hours of the day belong to the gold alone)
    float w = AIR_SEA * saturate(inJungle) * gDayFactor * (1.0 - rainStrength) * smoothstep(0.26, 0.50, gSunDir.y);
    return mix(vec3(1.0), mix(vec3(0.66, 0.99, 1.16), vec3(0.64, 1.07, 0.84), smoothstep(-0.20, 0.70, cosSun)), w);
}
float bodyAir() {
    // (it belongs to the morning and the evening. By the middle of the day the sun has dried most of it, and the land lies there clear and deep. In the tropics it never dries)
    float low = smoothstep(-0.12, 0.03, gSunDir.y) * (1.0 - smoothstep(0.38, 0.72, gSunDir.y));
    return mix(BODY_NOON * gDayFactor, BODY_LOW, low) * AIR_BODY * M_AIR * (1.0 - rainStrength) * (1.0 - 0.6 * inDesert) + BODY_TROPIC * airTropic() * mix(0.25, 1.0, gDayFactor);
}
// q: place in the world, t: blocks from the eye, floorY: the ground of the valley
float bodyAt(vec3 q, float t, float floorY) {
    float n = noise2(q.xz * 0.019 + vec2(q.y * 0.031, 0.0) + vec2(gTime * 0.011, -gTime * 0.007)) * 0.60
            + noise2(q.xz * 0.053 + vec2(0.0, q.y * 0.083) - vec2(gTime * 0.017, gTime * 0.012)) * 0.40;
    // (it is damp air, and it lies on the water and on the low ground: every seven blocks further up there is half as much of it. On the promenade by the sea one stands in the thick of it,
    // on the slope above the lake one looks down on it)
    return smoothstep(0.5, 10.0, t) * exp(-t / BODY_REACH) * exp2(-max(q.y - floorY, 0.0) / BODY_HIGH) * (0.10 + 4.2 * n * n * n);
}

// ---- the light that lives in the air ---------------------------------------------------------------
// (28/12, set beside others in nineteen places.) What stood a hundred blocks off was a third darker here than there, and blue: it looked cut out, and the air before it dead. The lowest air is damp. It
// lies over water and fields and between the houses, and by day it is full of sun. That light has gone from grain to grain and has forgotten where it came from, so it comes back to an eye that has
// the sun behind it as well: the post right here is black, the next one brown, the windows on the far shore are pearl. It is as warm as the sun that feeds it (blue is the colour of shade), it ends
// where a cloud or a house takes the sun away, and it keeps away from what is close, or it would be milk.
#ifndef LIT_AIR
#define LIT_AIR 0.0032
#endif
// how much of the sun in it comes back to whoever has the sun behind him (1: as much as goes to every other side)
#ifndef LIT_FILL
#define LIT_FILL 1.0
#endif
// ... and how much it takes of what stands behind it (it gives more than it takes: see BODY_TAKES)
#ifndef LIT_TAKES
#define LIT_TAKES 0.70
#endif
// (the damp over the ground halves every so many blocks further up, the finer haze above it more slowly; and all of it is over after a few hundred steps: the mountains stay)
#ifndef LIT_HIGH
#define LIT_HIGH 10.0
#endif
// (it begins behind whatever the picture is about: a cabin fifty steps away and the firs round it are to be as deep as if there were no air at all)
#ifndef LIT_FROM
#define LIT_FROM 30.0
#endif
#ifndef LIT_FULL
#define LIT_FULL 105.0
#endif
#ifndef LIT_FAR
#define LIT_FAR vec3(0.80, 0.98, 1.20)
#endif
#ifndef LIT_REACH
#define LIT_REACH 75.0
#endif
// the shade in it: the sky as one sees it in mother of pearl, hardly blue at all
#ifndef LIT_PEARL
#define LIT_PEARL 0.62
#endif
float litAir() {
    float up = smoothstep(-0.10, 0.12, gSunDir.y), noon = smoothstep(0.55, 0.95, gSunDir.y);
    // (rain, dust and the jungle have an air of their own)
    return LIT_AIR * up * mix(1.0, 0.72, noon) * AIR_BODY * M_AIR * (1.0 - rainStrength) * (1.0 - 0.75 * inDesert) * (1.0 - 0.85 * inJungle) * (1.0 - 0.60 * inSwamp);
}
// its light, for a ray that makes this angle with the sun: E: the sun (and what the sky's own tables make of it), amb: the mean of the sky
float litPhase(float cosT) { float p = mix(phaseHG(cosT, 0.76), phaseHG(cosT, 0.30), 0.42); return LIT_FILL * 0.0796 + 0.60 * p / (1.0 + BODY_KNEE * p); }
// (the sun is warm by itself after its way through the air. With all the gold of the haze on top of it the cypresses of an afternoon turned brown)
vec3 litSunlight(vec3 E, float cosT) { vec3 g = airSunTint(); return E * mix(vec3(1.0), mix(vec3(1.0), g / luminance(g), 0.70 * (1.0 - rainStrength)), 0.30) * litPhase(cosT); }
vec3 litSkylight(vec3 amb) { return mix(amb, vec3(luminance(amb)) * vec3(1.05, 1.00, 1.03), LIT_PEARL); }
// cream in the middle distance, mother of pearl further off: laid over a wood on the horizon the cream was dust
vec3 litTone(float t) { return mix(vec3(1.0), LIT_FAR, smoothstep(60.0, 180.0, t)); }
// h: height over the floor of the valley, t: blocks from the eye
float litAt(vec3 q, float t, float floorY) {
    float h = max(q.y - floorY, 0.0), n = noise2(q.xz * 0.021 + vec2(gTime * 0.009, q.y * 0.045 - gTime * 0.006));
    return (0.76 * exp2(-max(h - 1.5, 0.0) / LIT_HIGH) + 0.24 * exp2(-h / 46.0)) * smoothstep(LIT_FROM, LIT_FULL, t) * exp(-t / LIT_REACH) * (0.62 + 0.76 * n);
}

// The same air along a mirrored ray, in one piece and without the shadows in it: what stands on the far shore wears as much of it on the water as above it, or a pale house had a dark
// picture. (The way from the eye to the water is marched later, with everything else.) from: where the ray leaves the water, off: blocks from the eye to there. rgb: its light, a: what it lets through
vec4 litAirPath(vec3 from, vec3 dir, float len, float off, vec3 amb) {
    float now = litAir() * (1.0 - litAgainst(dot(dir, gSunDir)));
    if (now < 1e-6) return vec4(0.0, 0.0, 0.0, 1.0);
    float y = from.y - valleyFloor(), m = off + 0.5 * len;
    float tau = now * (0.76 * layerPath(y, dir.y, len, 1.5, LIT_HIGH * 1.4427) + 0.24 * layerPath(y, dir.y, len, 0.0, 66.4)) * smoothstep(LIT_FROM, LIT_FULL, m) * exp(-m / LIT_REACH);
    vec3 E = stateFetch(STATE_LIGHT) * PI * atmSkyGain(gSunDir.y);
    return vec4((litSunlight(E, dot(dir, gLightDir)) * 0.85 + litSkylight(amb)) * litTone(m) * tau, exp(-tau * LIT_TAKES));
}

// Swamps steam, jungles sweat, old dark forests breathe cold: how dense, and (rgb) in which colour
vec4 biomeAir() {
#ifdef BIOME_AIR
    vec4 a = vec4(0.58, 0.70, 0.46, 1.0) * (inSwamp * 0.0062)
           + vec4(0.80, 0.94, 0.80, 1.0) * (inJungle * (0.0016 + 0.0026 * soak))
           + vec4(0.60, 0.70, 0.86, 1.0) * (inDarkForest * 0.0034)
           + vec4(0.86, 0.87, 0.90, 1.0) * (inPaleGarden * 0.0075);
    return vec4(a.rgb / max(a.a, 1e-7), a.a);
#else
    return vec4(0.0);
#endif
}

// roofed: 1 where something hangs over this place (rainRoof)
FogMedium fogMedium(vec3 worldPos, float mist, Haze hz, float rainHere, float roofed) {
    float h = worldPos.y - FOG_SEA_LEVEL;
    vec2 pr = airProfile(h);
    FogMedium m;
    m.scaR = AIR_RAYLEIGH * pr.x;
    m.scaH = hz.sca * pr.y;
    m.extH = hz.ext * pr.y;
    m.scaM = 0.0;
    m.extM = 0.0;
    m.tint = vec3(1.0);
    // (neither mist nor rain, dust or snow in the room one stands in, and none in a cave. But through its mouth one sees the storm over the land.
    // Mist and dust drift under a bridge and into a porch; rain falls under no roof at all)
    float outside = 1.0 - eyeIndoors() * (1.0 - smoothstep(5.0, 16.0, length(worldPos - cameraPosition))), falls = outside;
#ifdef RAIN_ROOF_MAP
    falls *= 1.0 - roofed;
    outside *= 1.0 - roofed * eyeIndoors();
#else
    outside *= 1.0 - inCave * eyeIndoors();
    falls = outside;
#endif
    if (mist > 0.001) {
        // drifting, uneven banks of fog hugging the ground
        vec3 q = worldPos * 0.011 + vec3(gTime * 0.012, 0.0, gTime * 0.007);
        float n = noise2(q.xz + q.y * 0.6) * 0.6 + noise2(q.xz * 2.3 + 7.1 - q.y) * 0.4;
        float d = mist * 0.0062 * exp(-max(h, 0.0) / 12.0) * (0.12 + 2.6 * n * n * n) * outside;
        // and over the sea and the lowlands a wide thin sheet of it, with a surface that heaves: seen from a height, the low
        // sun turns it to gold
        float top = 15.0 + 17.0 * noise2(worldPos.xz * 0.0046 + vec2(gTime * 0.004, 11.0));
        d += mist * 0.0032 * (1.0 - smoothstep(top - 12.0, top + 9.0, h)) * (0.45 + 0.9 * n) * gGolden * outside;
        m.scaM += d;
        m.extM += d;
    }
#ifdef VOLUMETRIC_AIR
    // By day the hollows keep a breath of the night's damp: banks low over the water and the meadows, thicker the more humid the
    // air. The land dips into them and rises out of them, the sun lights them and the shadows of the clouds cut through: this is
    // the part of the air that has a shape. (Near the eye they are thin, as the rest: airStretch)
    float damp = dampNow(hz);
    if (damp > 0.0) {
        vec3 q = worldPos * vec3(0.0085, 0.020, 0.0085) + vec3(gTime * 0.008, -gTime * 0.002, gTime * 0.005);
        float n = noise2(q.xz + q.y) * 0.62 + noise2(q.xz * 2.7 - q.y * 1.6 + 9.0) * 0.38;
        // (the damp is a layer some tens of metres deep that lies over hills as well as hollows, thickest in the first hours after
        // dawn and again before dusk: that is when a wood is full of beams)
        float d = AIR_BODY * M_AIR * damp * exp(-max(h - 2.0, 0.0) / AIR_DAMP_H) * (0.15 + 2.6 * n * n * n);
        m.scaM += d * 0.97;
        m.extM += d;
    }
#endif
    vec4 air = biomeAir();
    if (air.a > 1e-5) {
        vec3 q = worldPos * 0.017 + vec3(gTime * 0.010, 0.0, gTime * 0.016);
        float n = noise2(q.xz + q.y * 0.8) * 0.6 + noise2(q.xz * 2.6 + 3.1 - q.y * 1.3) * 0.4;
        float d = air.a * exp(-max(h - 4.0, 0.0) / 22.0) * (0.25 + 1.9 * n * n);
        m.tint = mix(m.tint, air.rgb, d / max(d + m.scaM, 1e-7));
        m.scaM += d * 0.93;
        m.extM += d;
    }
    if (rainStrength > 0.001) {
        // Falling rain fills the air from the ground up to the deck it comes from, and it does not fall evenly: it hangs
        // in curtains that march across the land with the wind, dense under the heavy cells and thin between them. That
        // is what gives a rainy view its depth - ridge behind ridge, each a little paler, and grey sheets sweeping past -
        // where an even veil only turns everything the same grey. (Nothing here follows the eye: from a tower the land
        // below lies in the same rain as the land around a man standing in it)
        vec2 q = worldPos.xz * 0.0042 + vec2(gTime * 0.020, gTime * 0.011);
        float n = noise2(q) * 0.65 + noise2(q * 2.7 + 13.0) * 0.35;
        float curtain = smoothstep(0.32, 0.72, n);
        // (it thins out upwards: from under a shower the dark, lumpy underside of the cloud shows, and the veil lies over
        // the land and the distance, where the rays are long and low)
        float under = (1.0 - smoothstep(CLOUD_ALTITUDE - 30.0, CLOUD_ALTITUDE + 20.0, worldPos.y)) * exp(-max(worldPos.y - FOG_SEA_LEVEL, 0.0) / RAIN_H);
        // the drops themselves, all the way up to the cloud they fall from
        float d = rainStrength * mix(mix(0.00030, 0.0009, thunderStrength), mix(0.0034, 0.0050, thunderStrength), curtain * curtain) * under * rainHere;
        // A thunderstorm pours: the spray and the mist of the downpour fill the lowest few dozen blocks, and there you barely
        // see the next hill. (Looking up, the dark underside of the storm shows through: it is the air down here that is thick)
        d += stormMist() * mix(0.55, 1.55, curtain) * exp(-max(worldPos.y - FOG_SEA_LEVEL, 0.0) / STORM_MIST_H);
        // and the mist that gathers low, over water and in the hollows, in drifting patches
        d += rainStrength * 0.0007 * (0.4 + 1.2 * n * n) * exp(-max(worldPos.y - FOG_SEA_LEVEL, 0.0) / 12.0);
        d *= (1.0 - max(dryStorm, snowStorm)) * falls;
        m.scaM += d * 0.93;
        m.extM += d;
    }
#if defined SANDSTORMS || defined BLIZZARDS
    // Rain elsewhere, a sandstorm or a blizzard here: walls of dust or snow racing past at head height
    float gale = 0.0;
#ifdef SANDSTORMS
    gale = max(gale, dryStorm);
#endif
#ifdef BLIZZARDS
    gale = max(gale, snowStorm);
#endif
    if (gale > 0.005) {
        vec3 q = worldPos * vec3(0.013, 0.030, 0.013) - vec3(gTime * 0.62, gTime * 0.03, gTime * 0.21);
        float n = noise2(q.xz + q.y) * 0.60 + noise2(q.xz * 2.9 - q.y * 1.7 + 5.0) * 0.40;
        float wall = noise2(worldPos.xz * 0.0031 - vec2(gTime * 0.14, gTime * 0.05));
        bool sand = dryStorm > snowStorm;
        float d = gale * (0.2 + 2.2 * n * n) * mix(0.55, 1.6, wall) * mix(0.0025, 0.0150, sand ? 1.0 : 0.0);
        d *= exp(-max(h - 8.0, 0.0) / (sand ? 62.0 : 48.0)) * outside;
        vec3 c = sand ? vec3(1.0, 0.66, 0.34) : vec3(0.74, 0.84, 1.0);
        m.tint = mix(m.tint, c, d / max(d + m.scaM, 1e-6));
        m.scaM += d * (sand ? 0.93 : 0.98);
        m.extM += d;
    }
#endif
    return m;
}

#endif // ALV_FOG

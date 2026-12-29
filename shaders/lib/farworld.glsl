#ifndef ALV_FARWORLD
#define ALV_FARWORLD

/*
    Beyond the render distance.

    The loaded world ends a few hundred blocks away; from any height that leaves an empty band between
    its edge and the horizon. This draws what would be there: an open sea (over oceans and coasts) or
    rolling country (inland), hundreds of kilometres of it, lit by the same sun and sky, darkened by
    the same cloud shadows and swallowed by the same haze. The edge of the real world dissolves into it.

    Needs common, atmosphere, noise, clouds, shadows, water, lighting, fog.
*/

const float FAR_SEA_LEVEL = 62.9;
#ifndef MIST_SUN
#define MIST_SUN 0.33           // how much of the sun, and of the sky, the sea of mist below floating islands throws back
#endif
#ifndef LOWLAND
#define LOWLAND 0.86            // how much of the low country the haze of the day leaves to be seen
#endif
#ifndef LOWLAND_CLEAR
#define LOWLAND_CLEAR 1900.0
#endif
#ifndef FAR_OVER
#define FAR_OVER 0.016          // how high over the horizon the sky is looked up that colours the haze below it
#endif
#ifndef MIST_SKY
#define MIST_SKY 0.70
#endif

// The sea from afar: only its statistics are left (no haze yet; far water of the loaded world looks like this as well).
//  - The faces of the waves that one sees at a grazing look lean towards the eye by some ten degrees. So even at the horizon the
//    sea throws back about a third of the light, not nearly all of it like a flat mirror (Cox and Munk): it is darker than the
//    sky above it, and that is what draws the line of the horizon.
//  - What it throws back is a wide piece of sky, melted to a wash: every wave tilts its own way. (Three single looks to the side
//    laid three copies of every cloud over each other: blotches in tall streaks, and the sea stood there like a wall of fog.
//    The looks are spread evenly over the whole piece, differently at every pixel and frame, and the temporal filter melts them)
//  - What is left to see lies flat: lanes where the wind roughens the water, foreshortened to lines, finer towards the horizon.
vec3 farSea(vec3 rd, vec3 sunC, vec3 skyUp) {
    float c = saturate(-rd.y);
    float t = max(cameraPosition.y - FAR_SEA_LEVEL, 1.2) / max(c, 1e-4);
    vec2 wxz = cameraPosition.xz + rd.xz * t;
    float covers = t / max(c, 1e-3) * 2.0 * gbufferProjectionInverse[1][1] / viewHeight;    // blocks of water in one pixel, along the view
    float lanes = (noise2(wxz * vec2(0.0021, 0.0029) + gTime * 0.0016) - 0.5) * saturate(400.0 / covers - 0.5)
                + (noise2(wxz * vec2(0.0083, 0.0110) - gTime * 0.0042) - 0.5) * saturate(105.0 / covers - 0.5) * 0.8
                + (noise2(wxz * vec2(0.0370, 0.0450) + gTime * 0.0130) - 0.5) * saturate(24.0 / covers - 0.5) * 0.7
                + (noise2(wxz * vec2(0.1500, 0.1900) - gTime * 0.0400) - 0.5) * saturate(6.0 / covers - 0.5) * 0.6;
    float F = 0.02 + 0.34 * pow5(1.0 - c) * (1.0 + 0.85 * lanes);
    vec3 refl = vec3(0.0);
    float wsum = 0.0;
    vec2 side = vec2(-rd.z, rd.x);
    vec4 bn = blueNoise(gl_FragCoord.xy);
    for (int i = 0; i < 9; i++) {
        vec2 j = fract(bn.xy + float(i) * vec2(0.754878, 0.569840));
        float x = float(i) + j.x;
        float lift = 0.015 + 0.048 * x + 0.004 * x * x;                       // a tall, soft smear
        float w = exp(-x * 0.26);
        float spread = 3.0 * (0.20 + 0.05 * x);
        for (int k = 0; k < 3; k++) {
            vec2 d = rd.xz + side * (((float(k) + j.y) / 3.0 - 0.5) * spread);
            refl += envSample(normalize(vec3(d.x, c + lift, d.y))) * w;
            wsum += w;
        }
    }
    refl /= wsum;
    vec3 deep = WATER_SCATTER / WATER_EXT * (sunC * max(gLightDir.y, 0.0) * 0.22 + skyUp * 0.24) * 1.45;
    // (the path of the sun over it: a lane of light, not a white plain)
    vec3 lane = specularHighlight(vec3(0.0, 1.0, 0.0), -rd, gLightDir, vec3(WATER_F0), 0.13, sunC);
    return deep * (1.0 - F) + refl * F + lane * (0.72 / (1.0 + 0.55 * luminance(lane) * max(stateFetch(STATE_EXPOSURE).r, 0.25)));
}

// What lies below where there is nothing: islands in the sky, the end of what a server sends, chunks still on their way. The dark country one would see
// from a mountain is wrong down there, it reads as a hole in the picture, or as dirty fog. Whoever has stood above the clouds in the morning knows what
// belongs there: a sea of mist, brighter than the land, pale towards the horizon and bluer the deeper one looks, lit by the sun and by the whole sky,
// and through it, as rays, run the shadows of everything that stands over it.
vec3 voidMist(vec3 rd, vec3 horizon, vec3 skyUp) {
    float down = saturate(-rd.y);
    vec3 L = gLightDir;
    vec4 bn = blueNoise(gl_FragCoord.xy);
    // (how far one sees into it: most of its light comes from the first two hundred blocks)
    const int N = 10;
    float lit = 0.0, open = 0.0;
    for (int i = 0; i < N; i++) {
        float u = (float(i) + bn.x) / float(N);
        vec3 p = rd * (-210.0 * log(1.0 - 0.94 * u) + 6.0);
        lit += sampleShadowSimple(p).g;
        if (i % 3 == 1) open += cloudShadow(p, L) / 3.0;
    }
    lit = mix(0.42, 1.0, lit / float(N)) * mix(0.62, 1.0, open);
    // Drops hand the light on among themselves many times before it comes out: it has nearly forgotten where it came from, but not quite, and towards the
    // sun the mist shines
    float ahead = min(phaseHG(dot(rd, L), 0.55) * 4.0 * PI, 3.2);
    // (it takes its colour from the sky over it: white under white clouds, blue on a blue day, gold at the end of one)
    vec3 sun = stateFetch(STATE_LIGHT), hue = skyUp / max(luminance(skyUp), 1e-6);
    vec3 body = mix(sun, luminance(sun) * hue, 0.62 * gDayFactor * (1.0 - gGolden)) * (MIST_SUN * (0.62 + 0.38 * ahead) * mix(0.62, 1.0, max(L.y, 0.0)) * lit) + skyUp * MIST_SKY;
    // (the deeper, the less of the sun gets there: the blue of the sky is left)
    body *= mix(vec3(1.0), vec3(0.62, 0.72, 0.88), smoothstep(0.10, 0.85, down));
    // (in the rain there is no sea of mist down there with light on it, only more rain)
    body = mix(body, horizon * mix(vec3(1.0), vec3(0.62, 0.68, 0.76), smoothstep(0.0, 0.5, down)), 0.85 * rainStrength);
    return mix(body, horizon, exp(-down * 8.0));
}

// Is it open water that the loaded world ends in on this side? 0 no .. 1 yes. (Never asked of one direction alone: a tower or a pier on the rim would cut a slice of mist out
// of the sea. What counts is a whole third of the horizon, the middle of it most, so the answer can only change slowly from one side to the other)
float seaBeyond(vec2 h) {
#ifdef FAR_TERRAIN
    return 0.0;
#else
    // (what has not been looked at yet has no say)
    float base = (atan(h.y, h.x) / TAU + 0.5) * float(RIM_BINS) - 0.5, sum = 0.0, all = 1e-4, own = 0.0, near = 1e-4;
    int mid = int(floor(base));
    for (int k = -17; k <= 18; k++) {
        float w = max(1.0 - abs(float(mid + k) - base) / 18.0, 0.0);
        vec2 v = rimFetch(mid + k);
        sum += w * v.r * v.g;
        all += w * v.g;
        float c = max(1.0 - abs(float(mid + k) - base) / 7.0, 0.0);
        own += c * v.r * v.g;
        near += c * v.g;
    }
    // (or it is a coast: land on one hand, and here, for twenty degrees on either side, nothing but water)
    return max(smoothstep(0.38, 0.66, sum / all) * smoothstep(0.3, 1.5, all), smoothstep(0.80, 0.97, own / near) * smoothstep(0.6, 2.4, near));
#endif
}

// The low country between the last chunk and the ranges (hills.glsl). Early and late the mist of the valleys lies over it, but not through the middle of the day: then it is woods and meadows, dark
// close by, paler and bluer from one kilometre to the next, with the shadows of the clouds going over them. Its colours are quiet ones, the same in every direction and whatever the last chunk was
vec3 lowland(vec3 rd, vec3 horizon, vec3 skyUp) {
    float t = max(cameraPosition.y - 64.0, 1.5) / max(-rd.y, 1e-4), wide = t / max(-rd.y, 1e-3) * 2.0 * gbufferProjectionInverse[1][1] / viewHeight;      // (blocks in a pixel, along the view)
    vec2 w = cameraPosition.xz + rd.xz * t;
    float wood = (noise2(w * 0.0019 + 3.0) - 0.5) * saturate(900.0 / wide - 0.6) + (noise2(w * 0.0071 + 8.0) - 0.5) * saturate(240.0 / wide - 0.6) * 0.8 + (noise2(w * 0.031) - 0.5) * saturate(55.0 / wide - 0.6) * 0.6;
    vec3 skin = mix(vec3(0.033, 0.046, 0.025), vec3(0.066, 0.080, 0.040), smoothstep(-0.25, 0.35, wood));
    skin = mix(skin, vec3(0.200, 0.145, 0.088) * (0.85 + 0.5 * wood), inDesert);
    skin = mix(skin, vec3(0.55, 0.58, 0.62), 0.85 * max(winterSnow, coldSky));                     // (a white country does not end in a green one)
    vec3 col = skin * (stateFetch(STATE_LIGHT) * 1.24 * max(gLightDir.y, 0.0) * cloudShadow(rd * min(t, 2600.0), gLightDir) + skyUp);
    vec3 T = exp(-t * vec3(0.78, 1.0, 1.30) / LOWLAND_CLEAR);
    return col * T + horizon * (1.0 - T);
}

// The colour of the air over the horizon on this side: the clear sky there, and what clouds hang in it. The haze out there takes its colour from what hangs over it: under a broken deck of cloud
// most of the far air lies in shade. Worked out from the clear sky alone the mist was a pale wall, with a straight edge right where the clouds come down to the horizon
vec3 farHaze(vec2 h, float y) {
    vec3 horizon = atmSky(normalize(vec3(h.x, max(y, 0.004), h.y)), gSunDir);
#ifdef CLOUDS
    // (a wide piece of it, never the same looks twice: a few fixed ones drew the clouds over there down through the mist as stripes)
    vec3 over = vec3(0.0);
    float shake = blueNoise(gl_FragCoord.xy).z;
    for (int k = 0; k < 8; k++) { float a = (float(k) + shake - 4.0) * 0.17; over += envSample(normalize(vec3(h.x - h.y * a, FAR_OVER, h.y + h.x * a))); }
    horizon = mix(horizon, over * 0.125, 0.85);
#endif
    return horizon;
}

// Radiance along a ray that points below the horizon and hits nothing that is loaded: always the same mist, in the colour of the sky above it.
// (A country and a sea used to be made up for that place, green or blue by what the rim of the world looked like when it was last seen. With a far-terrain mod
// the rim is wherever one happens to have been before, and whole pieces of the horizon turned from green to blue to grey while one looked round. What is
// not known is not drawn)
vec3 farWorld(vec3 rd) {
    vec2 h = rd.xz / max(length(rd.xz), 1e-4);
    if (rd.y >= 0.0) return atmSky(normalize(vec3(h.x, 0.004, h.y)), gSunDir);
    vec3 horizon = farHaze(h, 0.004);
    vec3 skyUp = shIrradiance(stateSkySH(), vec3(0.0, 1.0, 0.0));
    vec3 beyond = voidMist(rd, horizon, skyUp);
#ifdef FAR_HILLS
// (asked for by itself: Iris only takes a switch for an option if it finds it alone behind an #ifdef somewhere)
#endif
#if defined FAR_HILLS && !defined FAR_TERRAIN
    float land = LOWLAND * smoothstep(0.12, 0.50, gSunDir.y) * (1.0 - smoothstep(0.15, 0.60, stateFetch(STATE_VOID).r)) * (1.0 - rainStrength);
    if (land > 0.0) beyond = mix(beyond, lowland(rd, horizon, skyUp), land);
#endif
    // Distance is blue. Woods, meadows and mist mixed with each other gave an olive grey, and from a height it lay across the picture like a dirty cloth: by day all that is out there
    // takes its colour from the sky overhead, and is a little darker than the haze on the horizon
    {
        float by = 0.90 * gDayFactor * (1.0 - gGolden) * (1.0 - rainStrength) * (1.0 - 0.7 * inDesert) * (1.0 - 0.6 * max(winterSnow, coldSky)) * smoothstep(0.0, 0.10, -rd.y);
        beyond = mix(beyond, luminance(beyond) * skyUp / max(luminance(skyUp), 1e-6) * vec3(0.88, 0.97, 1.06), by) * (1.0 - 0.14 * by);
    }
#ifndef FAR_TERRAIN
    // One thing is known, though: where all that is loaded on this side ends in open water, the water goes on. A sea that breaks off in a ring of mist looks like a toy in a
    // glass ball. (Only without a far-terrain mod, whose own sea reaches further, and only where the whole side is sure to be water: a shore gets the mist)
    float sea = seaBeyond(h);
    if (sea > 0.004) {
        float ts = max(cameraPosition.y - 62.9, 1.2) / max(-rd.y, 1e-4);
        vec3 sunC = stateFetch(STATE_LIGHT) * 1.24 * cloudShadow(rd * min(ts, 2500.0), gLightDir);
        vec3 water = mix(farSea(rd, sunC, skyUp), horizon, 1.0 - exp(-ts / 2200.0));
        beyond = mix(beyond, water, sea);
    }
#endif
    return beyond;
}

#include "/lib/hills.glsl"
// ... and the ranges that stand behind it all
// (The mountains stand before the clouds, although the clouds right overhead are nearer than they are. Tried the other way round, twice: the ranges were cut off along a line, or one hardly saw them,
// and the owner of the pack wants them as they are: it looks as far off as they are meant to be)
// undo: what the picture is multiplied with afterwards as if it were sky (skyFilter), and what a mountain is not to get
vec3 withHills(vec3 color, vec3 rd, vec3 undo) {
#if defined FAR_HILLS && !defined FAR_TERRAIN && !defined NO_SKY_WORLD
    if (rd.y > HILLS_STEEP || rd.y < -0.16) return color;
    vec4 hills = farHills(rd, color);
    return mix(color, hills.rgb / max(undo, vec3(0.2)), hills.a);
#else
    return color;
#endif
}

#endif // ALV_FARWORLD

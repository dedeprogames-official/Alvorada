#ifndef ALV_HILLS
#define ALV_HILLS

/*
    The country far off.

    Films put it there with a brush: beyond the last thing that was built stands a painting, range behind range, each a little paler and a little bluer than the one before it, their feet in
    the haze. It is what tells the eye how large a place is. Here the loaded world ends after a few hundred blocks, and what stood behind it was a wall of air.

    The ranges begin a kilometre and a half away and are a height field in the space of the world: they stay where they are while one walks, slide past each other, sink as one comes near and
    never depend on where anybody has looked, or on what the last chunk happened to be. Nothing of them is close enough to be the wrong country: they are rock, forest and snow behind
    kilometres of air. (Not with a far-terrain mod: there the real land goes on)

    Needs common, atmosphere, noise.
*/

const float HILLS_NEAR = 1500.0, HILLS_FAR = 12000.0;
#ifndef HILLS_CLEAR
#define HILLS_CLEAR 5200.0       // blocks of air through which a third of the light gets
#endif
#ifndef HILLS_HEIGHT
#define HILLS_HEIGHT 1.55
#endif

// how much of a thing this wide (blocks) may be drawn where a pixel is "pixel" blocks wide: all of it from four pixels on, nothing below two
float hillSeen(float size, float pixel) { return saturate((size / max(pixel, 1e-3) - 2.0) * 0.5); }
// the little ridges between the gullies, as heights in blocks (0 .. 40)
float hillCuts(vec2 q, float fine) {
    float a = 1.0 - abs(noise2(q * 0.0078 + 5.0) * 2.0 - 1.0), b = 1.0 - abs(noise2(q * 0.0185 + 9.0) * 2.0 - 1.0);
    return a * 28.0 + b * 12.0 * fine;
}

// how high the land stands over the sea there, in blocks
float hillHeight(vec2 q) {
    const mat2 R = mat2(0.8, 0.6, -0.6, 0.8);
    float place = noise2(q * 0.000170 + 3.7) * 0.62 + noise2(R * q * 0.00041 + 9.1) * 0.38;
    float chain = smoothstep(0.33, 0.62, place);
    q += 260.0 * (noise2v(q * 0.00061 + 40.0) - 0.5);                                       // (no range runs straight)
    float a = 1.0 - abs(noise2(R * q * 0.00049 + 21.3) * 2.0 - 1.0), b = 1.0 - abs(noise2(q * 0.00121 + 5.9) * 2.0 - 1.0), c = 1.0 - abs(noise2(R * q * 0.0032 + 17.1) * 2.0 - 1.0);
    float d = noise2(q * 0.0083 + 2.2), e = noise2(R * q * 0.0210 + 7.7);
    float mount = a * a * 330.0 + a * b * 190.0 + b * c * 70.0 + (c - 0.5) * 22.0;
    return (mix(12.0 + 40.0 * b, mount, chain) + d * 15.0 + e * 6.0) * HILLS_HEIGHT;
}

const float HILLS_TOP = 634.0 * HILLS_HEIGHT;                  // no mountain is higher than this (the largest value of hillHeight)
const float HILLS_STEEP = HILLS_TOP / (HILLS_NEAR * 2.1);      // and none stands higher over the horizon (rise over run). It goes with the height: once it did not, and the tallest were cut off flat
// How much of them there is at all: they go under the mists of the void and behind a heavy rain
float hillsThere() { return (1.0 - smoothstep(0.15, 0.60, stateFetch(STATE_VOID).r)) * (1.0 - smoothstep(0.55, 1.0, rainStrength)); }

// Blocks along rd to the first mountain that stands this way (1e9: none). The clouds, the showers and the lightning further off than that are behind it, everything nearer is before it
float hillDistance(vec3 rd) {
#if !defined FAR_HILLS || defined FAR_TERRAIN || defined NO_SKY_WORLD
    return 1e9;
#else
    float flat_ = length(rd.xz), s = rd.y / max(flat_, 1e-3);
    if (s > HILLS_STEEP || s < 0.0 || isEyeInWater == 1 || hillsThere() < 0.5) return 1e9;
    vec2 u = rd.xz / flat_;
    float eye = max(cameraPosition.y - 63.0, 2.0), low = mix(1.0, 0.74, inOcean);
    const int N = 30;
    float grow = exp2(log2(HILLS_FAR / HILLS_NEAR) / float(N)), t = HILLS_NEAR, was = -1.0, tWas = t;
    for (int i = 0; i <= N; i++) {
        float most = HILLS_TOP * low * smoothstep(HILLS_NEAR, HILLS_NEAR * 2.3, t), drop = eye + t * t / 12742000.0, h = 0.0;
        if (most - drop > s * t && -drop < s * t) h = hillHeight(cameraPosition.xz + u * t) * (most / HILLS_TOP);
        float up = (h - drop) / t - s;
        if (up >= 0.0) return (i == 0 ? t : mix(tWas, t, saturate(was / min(was - up, -1e-7)))) / max(flat_, 1e-3);
        was = up; tWas = t;
        t *= grow;
    }
    return 1e9;
#endif
}

#ifndef HILLS_DISTANCE_ONLY
// rgb: what is seen of them this way, a: how much of what lies behind is hidden. behind: the colour of the sky right there
vec4 farHills(vec3 rd, vec3 behind) {
#if defined FAR_TERRAIN || defined NO_SKY_WORLD
    return vec4(0.0);
#else
    float flat_ = length(rd.xz), px = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
    float there = hillsThere();
    float s = rd.y / max(flat_, 1e-3);
    if (s > HILLS_STEEP || s < -0.16 || there <= 0.0 || isEyeInWater == 1) return vec4(0.0);
    vec2 u = rd.xz / flat_;
    s += (blueNoise(gl_FragCoord.xy).y - 0.5) * px;                                       // (its edges are smoothed by the temporal filter, like those of everything else)
    // (whoever stands below the level of the sea, on a flat world down at -60, sees them as from its shore: measured from down there everything up to five degrees over the horizon was "land")
    float eye = max(cameraPosition.y - 63.0, 2.0), low = mix(1.0, 0.74, inOcean);
    const int N = 30;
    float grow = exp2(log2(HILLS_FAR / HILLS_NEAR) / float(N)), t = HILLS_NEAR, was = -1.0, tWas = t, hit = -1.0;
    for (int i = 0; i <= N; i++) {
        // (where even the highest mountain would not reach up to this ray, or none would be needed to, there is nothing to ask for: that is most of the samples)
        float most = HILLS_TOP * low * smoothstep(HILLS_NEAR, HILLS_NEAR * 2.3, t), drop = eye + t * t / 12742000.0, h = 0.0;
        if (most - drop > s * t && -drop < s * t) h = hillHeight(cameraPosition.xz + u * t) * (most / HILLS_TOP);
        float up = (h - drop) / t - s;                                                      // (the earth is round: what is far lies lower)
        if (up >= 0.0) { hit = i == 0 ? t : mix(tWas, t, saturate(was / min(was - up, -1e-7))); break; }
        was = up; tWas = t;
        t *= grow;
    }
    if (hit < 0.0) return vec4(0.0);
    vec2 w = cameraPosition.xz + u * hit;
    float e = 14.0 + hit * 0.0035, rise = smoothstep(HILLS_NEAR, HILLS_NEAR * 2.3, hit) * low;
    vec3 at = vec3(0.0);                                                                    // how high it is here, a step to the east, a step to the south
    for (int k = 0; k < 3 && rise > 0.0; k++) {
        at[k] = hillHeight(w + (k == 0 ? vec2(0.0) : (k == 1 ? vec2(e, 0.0) : vec2(0.0, e)))) * rise;
        if (at.x <= 5.0 && s < 0.0) break;
    }
    float h0 = at.x;
    if (h0 <= 5.0 && s < 0.0) return vec4(0.0);                                             // (flat country: farworld.glsl has drawn it)
    vec3 haze = farHaze(u, rd.y);
    vec3 n = normalize(vec3(h0 - at.y, e, h0 - at.z));
    // ---- what grows and lies on it. A pixel up there is several blocks wide: whatever would be finer than two of them is left out, or it would swarm
    float wide = hit * px;
    // the rain has cut it: sharp little ridges and gullies on the big shapes, which turn the light one way and the other
    float cut = 0.0, fine = hillSeen(70.0, wide);
    if (hillSeen(130.0, wide) > 0.0) {
        float d_ = max(wide * 1.5, 9.0);
        vec3 er = vec3(hillCuts(w, fine), hillCuts(w + vec2(d_, 0.0), fine), hillCuts(w + vec2(0.0, d_), fine));
        n = normalize(n + vec3(er.x - er.y, 0.0, er.x - er.z) * (hillSeen(130.0, wide) * 0.9 / d_));
        cut = saturate((er.x - 14.0) / 18.0);                                               // (1 on the little ridges, 0 in the gullies)
    }
    float patch_ = noise2(w * 0.0047 + 11.0), grain = noise2(w * 0.021 + 3.0);
    // forest on the gentler slopes below the tree line, high pasture and scree above it, bare rock where it is steep, with its layers
    float line = 300.0 + 150.0 * (patch_ - 0.5) + 70.0 * (grain - 0.5) * hillSeen(48.0, wide);
    float wood = (1.0 - smoothstep(line - 50.0, line + 30.0, h0)) * smoothstep(0.66, 0.84, n.y + 0.16 * (patch_ - 0.5)) * (1.0 - inDesert);
    float rocky = 1.0 - smoothstep(0.72, 0.90, n.y + 0.14 * (grain - 0.5));
    float layer = noise2(vec2(h0 * 0.085 + patch_ * 2.5, 7.3)) - 0.5;
    vec3 pasture = mix(vec3(0.092, 0.082, 0.050), vec3(0.165, 0.118, 0.072), inDesert);
    vec3 stone = mix(vec3(0.125, 0.112, 0.100), vec3(0.170, 0.104, 0.062), inDesert) * (1.0 + (0.55 + 0.5 * inDesert) * layer * hillSeen(30.0, wide));
    vec3 trees = vec3(0.030, 0.047, 0.027) * (1.0 + 0.9 * (grain - 0.5) * hillSeen(48.0, wide) + 0.5 * (patch_ - 0.5));
    vec3 skin = mix(pasture * (0.85 + 0.30 * patch_), trees, wood);
    skin = mix(skin, stone, rocky * (1.0 - 0.55 * wood));
    // snow: on the heights, lower down in the gullies, and not on the walls, from which it slides off
    float white = smoothstep(420.0, 545.0, h0 + 90.0 * (noise2(w * 0.0051) - 0.5) + 55.0 * (1.0 - cut) * hillSeen(70.0, wide)) * smoothstep(0.52, 0.80, n.y + 0.22 * cut * hillSeen(70.0, wide) - 0.10) * (1.0 - inDesert);
    white = max(white, 0.8 * max(winterSnow, coldSky) * smoothstep(0.55, 0.80, n.y));
    skin = mix(skin, vec3(0.70, 0.74, 0.80), white);

    // ---- the light of the land: the same sun with the same shadows of the clouds, the same sky, and a ridge throws its shadow on what lies behind it
    float sunlit = 1.0;
#ifdef CLOUD_SHADOWS
    {
        float near_ = min(hit, 3800.0);                                                    // (further off the map of the clouds ends)
        sunlit = mix(cloudBeam(cloudShadow(vec3(u.x * near_, h0 - cameraPosition.y, u.y * near_), gLightDir)), 1.0, smoothstep(3000.0, 4200.0, hit));
    }
#endif
    {
        float flat2 = max(length(gLightDir.xz), 1e-3), climb = gLightDir.y / flat2, st = 45.0;
        vec2 to = gLightDir.xz / flat2;
        for (int k = 0; k < 6 && climb < 1.2; k++) {
            float over = hillHeight(w + to * st) * rise - (h0 + climb * st + 6.0);
            sunlit *= 1.0 - smoothstep(-8.0, 26.0, over);
            if (sunlit < 0.02) break;
            st *= 1.75;
        }
    }
    vec3 E = stateFetch(STATE_LIGHT) * (1.24 * mix(1.9, 1.0, gDayFactor));
    vec3 skyLight_ = max(shIrradiance(stateSkySH(), n), vec3(0.0)) * (0.80 * gShadeTint) * (0.62 + 0.38 * n.y);
    vec3 ground = E * max(gLightDir.y, 0.0) * 0.045 * (0.5 - 0.5 * n.y);                  // (what the valley throws back up onto the walls)
    float turned = 1.0 - 0.34 * smoothstep(0.30, -0.35, dot(n, gSunDir)) * gDayFactor;     // (and what looks away from the sun is darker than the sky alone makes it, as on the land)
    vec3 col = skin * (E * max(dot(n, gLightDir), 0.0) * 0.86 * sunlit + (skyLight_ + ground) * turned);
    // the air in between: it takes the red out of the land last and puts the blue in first
    float lowSun = 1.0 - smoothstep(0.10, 0.50, abs(gSunDir.y));
    vec3 T = exp(-hit * vec3(0.78, 1.0, 1.30) * (1.0 + 6.0 * rainStrength) / mix(HILLS_CLEAR, HILLS_CLEAR * 0.62, lowSun));
    // (their feet stand in the mist of the valleys, or in the sea, whatever there is before them)
    vec3 foot = s < 0.0 ? behind : haze;
    return vec4(mix(foot, col * T + haze * (1.0 - T), 1.0 - exp(-max(h0 - 5.0, 0.0) / 30.0)), there);
#endif
}
#endif // HILLS_DISTANCE_ONLY

#endif // ALV_HILLS

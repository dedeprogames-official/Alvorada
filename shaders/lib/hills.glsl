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
// rgb: what is seen of them this way, a: how much of what lies behind is hidden. behind: the colour of the sky right there
vec4 farHills(vec3 rd, vec3 behind) {
#if defined FAR_TERRAIN || defined NO_SKY_WORLD
    return vec4(0.0);
#else
    float flat_ = length(rd.xz), px = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
    float there = (1.0 - smoothstep(0.15, 0.60, stateFetch(STATE_VOID).r)) * (1.0 - smoothstep(0.55, 1.0, rainStrength));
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
    // rock where it is steep, forest where it is not, and snow on the highest of them
    float rocky = (1.0 - smoothstep(0.80, 0.93, n.y + 0.10 * (noise2(w * 0.013) - 0.5))), white = smoothstep(430.0, 560.0, h0 + 60.0 * (noise2(w * 0.0051) - 0.5) + 60.0 * (n.y - 0.85)) * (1.0 - inDesert);
    white = max(white, 0.8 * max(winterSnow, coldSky));
    vec3 skin = mix(mix(vec3(0.040, 0.056, 0.030), vec3(0.160, 0.115, 0.070), inDesert), vec3(0.120, 0.112, 0.104), rocky);
    skin = mix(skin, vec3(0.70, 0.74, 0.80), white);
    // (patches of light wander over them, as they do under any broken sky)
    float lit = mix(1.0, smoothstep(0.30, 0.62, noise2(w * 0.00062 + vec2(gTime * 0.0034, gTime * 0.0013))), 0.70);
    vec3 skyUp = shIrradiance(stateSkySH(), vec3(0.0, 1.0, 0.0));
    vec3 col = skin * (stateFetch(STATE_LIGHT) * 1.24 * max(dot(n, gLightDir), 0.0) * lit + skyUp * (0.55 + 0.45 * n.y));
    // the air in between: it takes the red out of the land last and puts the blue in first
    float lowSun = 1.0 - smoothstep(0.10, 0.50, abs(gSunDir.y));
    vec3 T = exp(-hit * vec3(0.78, 1.0, 1.30) * (1.0 + 6.0 * rainStrength) / mix(HILLS_CLEAR, HILLS_CLEAR * 0.62, lowSun));
    // (their feet stand in the mist of the valleys, or in the sea, whatever there is before them)
    vec3 foot = s < 0.0 ? behind : haze;
    return vec4(mix(foot, col * T + haze * (1.0 - T), 1.0 - exp(-max(h0 - 5.0, 0.0) / 30.0)), there);
#endif
}

#endif // ALV_HILLS

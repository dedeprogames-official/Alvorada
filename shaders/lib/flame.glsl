#ifndef ALV_FLAME
#define ALV_FLAME

/*
    Fire.

    The game has a picture of it, sixteen texels wide and the same on every block. It went up as a row of pink stairs. A flame is gas that glows while it rises: it starts slowly, is
    drawn upwards faster and faster, tears into tongues, and the tongues let go of shreds that go out a moment later. It has no outline, one can look through its rim, and its colour is
    its heat: dark red where it is thin and cools down, orange, and nearly white only deep inside. The surfaces the game hangs the picture on stay where they are, the tongues are
    worked out from the place in the world, so they run on from one burning block to the next.
*/
// x: along the wall of fire in blocks, y: 0 at the foot .. 1 at the top, t: seconds. lone: a single flame round x = 0 (one block wide) and not a wall of them
// returns x: heat (0 .. 1), y: how much of the pixel is flame
// grow: how high and how wide it burns (1: a torch, 1.5: a camp fire)
vec2 flameAt(float x, float y, float t, bool lone, float seed, float grow) {
    float up = y * (0.75 + 0.45 * y);                                              // (the higher the faster)
    float sway = (noise2(vec2(x * 1.10 + seed, up * 0.9 - t * 0.75)) - 0.5) * 0.85 * y + (noise2(vec2(x * 3.4 + seed + 7.0, up * 2.0 - t * 1.9)) - 0.5) * 0.24 * sqrt(max(y, 0.0));
    float u = x + sway;
    float n = 0.50 * noise2(vec2(u * 2.7 + seed, up * 1.15 - t * 1.55)) + 0.31 * noise2(vec2(u * 6.3 + 13.0, up * 2.5 - t * 2.7)) + 0.19 * noise2(vec2(u * 13.7 + 29.0, up * 5.2 - t * 4.4));
    // every tongue reaches as high as it can just now
    float reach = mix(0.42, 1.04, noise2(vec2(u * 1.55 + seed + 3.0, t * 0.62))) * mix(1.0, 0.86 + 0.28 * noise2(vec2(t * 2.3 + seed, 5.0)), 0.7);
    if (lone) reach *= grow * (1.0 - 0.92 * smoothstep(0.10 * grow, 0.52 + 0.06 * (grow - 1.0), abs(u)));
    float v = y / max(reach, 0.05);
    float body = n - mix(0.10, 0.86, pow(saturate(v), 1.2)) - max(v - 1.0, 0.0) * 1.6;
    float cover = smoothstep(0.0, 0.17, body) * (1.0 - smoothstep(0.90, 1.0, y));
    if (lone) cover *= 1.0 - smoothstep(0.33, 0.49, abs(x));                       // (it sways, but the surface it is painted on ends there: no cut edge)
    float heat = saturate(body * 1.75 + 0.30 * (1.0 - saturate(v)) * smoothstep(0.02, 0.20, body));
    return vec2(heat, cover * mix(0.55, 1.0, smoothstep(0.05, 0.45, heat)));
}
// its colour (linear) and, in w, how strongly it shines (0 .. 1). blue: soul fire
vec4 flameLight(float heat, bool blue) {
    vec3 c = blue ? mix(mix(vec3(0.010, 0.11, 0.42), vec3(0.045, 0.50, 0.85), smoothstep(0.0, 0.45, heat)), vec3(0.50, 0.95, 1.00), smoothstep(0.45, 1.0, heat))
                  : mix(mix(vec3(0.72, 0.050, 0.004), vec3(1.00, 0.215, 0.014), smoothstep(0.0, 0.42, heat)), vec3(1.00, 0.50, 0.085), smoothstep(0.42, 1.0, heat));
    // (not a lamp: a flame is thin, and one that is brighter than the picture can show has no colour left)
    return vec4(c, mix(0.05, 0.24, heat * heat * (1.6 - 0.6 * heat)));
}

#endif // ALV_FLAME

#ifndef ALV_MOTES
#define ALV_MOTES

/*
    What floats in the light. There is always something in the air - pollen and seeds and small wings over a summer meadow, dust in a
    room - and nobody sees it until the sun stands behind it. Then every grain is a spark, and the light itself seems to be a thing.

    The air is cut into cells that drift with the wind; some carry a grain that wanders about in it. It shines only where the sun gets to
    it (the shadow map knows), and it throws nearly all of the light straight on: seen against the sun it blazes, seen from the side it is
    hardly there. Needs common, noise, shadows, clouds, atmosphere (phaseHG).
*/
// indoors: 0 in the open .. 1 under a roof
vec3 renderMotes(vec3 rd, float dist, float pixelAngle, vec3 sunC, float indoors) {
#if defined MOTES && !defined NO_SKY_WORLD
    if (isEyeInWater != 0 || dist < 0.6) return vec3(0.0);
    float cosT = dot(rd, gLightDir), low = 1.0 - smoothstep(0.22, 0.80, gLightDir.y);
    // (over the land: warm, dry air with the sun up, the most in the last hours of the day. Snow, rain and night have none)
    float many = mix(mix(0.03, 0.15, low) * smoothstep(0.02, 0.10, gSunDir.y), 0.30, indoors) * (1.0 - smoothstep(0.0, 0.25, rainStrength)) * (1.0 - coldSky);
    float ph = 0.16 + 0.30 * phaseHG(cosT, 0.55) * 4.0 * PI * 0.25 + 1.15 * pow(saturate(cosT * 0.5 + 0.5), 26.0);
    float seen = max(smoothstep(-0.35, -0.05, cosT), saturate(indoors * 20.0));       // (away from the sun they are not seen: they fade, they do not go out)
    ph *= seen;
    if (many < 0.01 || seen <= 0.0) return vec3(0.0);
    float shone = cloudShadow(vec3(0.0), gLightDir);
    if (shone * luminance(sunC) < 1e-4) return vec3(0.0);
    const float CELL = 1.15;
    vec3 wind = vec3(0.16, 0.03, 0.06);                    // (the same everywhere: it moves the whole field of cells, by an hour of drift if it changes)
    vec3 hour = hourly(wind, CELL);
    vec3 origin = eyePlace() - wind * mod(gTime, 3600.0), pos = origin / CELL, cell = floor(pos), sum = vec3(0.0);
    vec3 inv = 1.0 / (abs(rd) + 1e-5), stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
    vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
    float far2 = min(dist, 17.0);
    for (int i = 0; i < 30; i++) {
        vec3 own = mod(cell, hour), h = hash33(own + 41.0);
        if (h.x < many) {
            vec3 h2 = hash33(own + 137.0);
            float t = gTime * (0.30 + 0.45 * h.y) + h.z * 70.0, lively = mix(1.0 + 1.6 * step(0.86, h2.z), 0.5, indoors);     // (a few of them have wings)
            vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 0.66 + vec3(sin(t * lively) + 0.4 * sin(t * 2.7), 0.7 * sin(t * 0.8 * lively + 2.0), cos(t * 0.9) + 0.4 * sin(t * 2.1 * lively + 4.0)) * 0.13;
            vec3 rel = c - origin;
            float along = dot(rel, rd);
            if (along > 0.7 && along < far2) {
                float d = length(rel - rd * along), grain = mix(0.0032, 0.0085, h2.y * h2.y), size = max(grain, along * pixelAngle * 0.62);
                // (one close to the lens is a soft disc)
                size += 0.010 * (1.0 - smoothstep(0.7, 2.2, along));
                if (d < size * 3.0) {
                    float lit = luminance(sampleShadowSimple(rel).rgb);
                    if (lit > 0.01) sum += sunC * (lit * exp(-sqr(d / size) * 1.4) * min(sqr(grain * 1.5 / size), 1.0) * (0.45 + 0.55 * sin(t * 3.1)) * (1.0 - smoothstep(9.0, 17.0, along)));
                }
            }
        }
        float m = minOf(side);
        if (m * CELL > far2) break;
        vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
        side += mask * inv;
        cell += mask * stepDir;
    }
    return max(sum, vec3(0.0)) * ph * shone;
#else
    return vec3(0.0);
#endif
}

#endif // ALV_MOTES

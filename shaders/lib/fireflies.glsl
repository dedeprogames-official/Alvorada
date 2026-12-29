#ifndef ALV_FIREFLIES
#define ALV_FIREFLIES

/*
    Fireflies. A rare thing: on a warm, dry evening, at the edge of a wood or by the water, a handful of small lights drift close to the grass and breathe on and off. A swarm here, and then for
    a long way none. The space around the camera is cut into cells; some cells own a firefly, whose wandering and blinking are pure functions of time. The map of nearby blocks (lib/voxel.glsl)
    tells what lies below it: grass, plants or water. (Over any block at all, and in six cells out of ten, they were everywhere, in the streets, on roofs and in people's rooms)
    Needs common, noise, voxel.
*/
uniform float fireflyLand;          // 1 in meadows, woods and swamps (custom uniform, smoothed)
#ifdef VOXEL_LIGHT
uniform usampler3D voxelTex;
#endif

vec3 renderFireflies(vec3 rd, float dist, float pixelAngle) {
#if defined FIREFLIES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
    // (the first hours of the dark are theirs, and later there are only a few left. Nobody has them at home)
    float hour = float(worldTime), night = (1.0 - smoothstep(-0.16, -0.06, gSunDir.y)) * fireflyLand * (1.0 - smoothstep(0.0, 0.2, rainStrength)) * (1.0 - eyeIndoors())
                * (hour < 12000.0 ? 0.0 : 1.0 - 0.75 * smoothstep(16500.0, 18500.0, hour));
    if (night < 0.01 || isEyeInWater != 0) return vec3(0.0);
    const float CELL = 4.0;
    const int STEPS = 18;
    vec3 sum = vec3(0.0);
    // walk the ray from cell to cell
    vec3 base = eyePlace();
    vec3 pos = base / CELL;
    vec3 cell = floor(pos);
    vec3 inv = 1.0 / (abs(rd) + 1e-5);
    vec3 stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
    vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
    float far2 = min(dist, 46.0);
    for (int i = 0; i < STEPS; i++) {
        vec3 h = hash33(cell + 17.0);
        // (they keep together: a patch some thirty blocks across, and then nothing for a hundred)
        if (h.x < 0.34 * smoothstep(0.60, 0.78, noise2(cell.xz * 0.125 + 53.0))) {
            vec3 h2 = hash33(cell + 91.0);
            float t = gTime * (0.35 + 0.35 * h.y) + h.z * 80.0;
            vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 2.2
                   + vec3(sin(t) + 0.5 * sin(t * 2.3 + 1.0), 0.45 * sin(t * 1.7 + 2.0), cos(t * 0.9) + 0.5 * sin(t * 1.9 + 4.0)) * 0.75;
            vec3 rel = c - base;                                              // camera-relative
            float along = dot(rel, rd);
            if (along > 0.6 && along < far2) {
                float d = length(rel - rd * along);
                float size = 0.026 + along * pixelAngle * 0.60;
                if (d < size * 14.0) {
                    // a slow swell, then dark for a while; every one to its own beat
                    float beat = fract(gTime * (0.16 + 0.14 * h2.x) + h2.y);
                    float on = smoothstep(0.0, 0.12, beat) * (1.0 - smoothstep(0.30, 0.55, beat));
                    if (on > 0.0) {
                        ivec3 v = ivec3(voxelCoord(rel));
                        bool air = insideVoxels(vec3(v)) && voxelKind(texelFetch(voxelTex, v, 0).r) != VOX_SOLID;
                        // (what is below it: the first thing that is not air has to be a plant, or ground as green as grass)
                        bool ground = false, done = !air;
                        for (int k = 0; k <= 4 && !done; k++) {
                            uint b = texelFetch(voxelTex, v - ivec3(0, k, 0), 0).r, kind = voxelKind(b);
                            if (kind == VOX_STANDS && voxelLevel(b) < 0.5) { ground = true; done = true; }
                            else if (kind == VOX_SOLID) { vec3 c0 = sqr(voxelColor(b)); ground = c0.g > c0.r * 1.12 && c0.g > c0.b * 1.45; done = true; }
                            else if (kind != 0u) done = true;
                        }
                        // (and over it the sky or a crown of leaves, but no roof)
                        for (int k = 1; k <= 14 && ground; k++) if (voxelKind(texelFetch(voxelTex, v + ivec3(0, k, 0), 0).r) == VOX_SOLID) ground = false;
                        // (they shun every lamp)
                        float shy = 1.0 - smoothstep(0.0004, 0.0030, luminance(textureLod(floodTexA, (vec3(v) + 0.5) / vec3(VOX_SIZE), 0.0).rgb));
                        if (air && ground && shy > 0.0) {
                            float core = exp(-sqr(d / size) * 1.6);
                            float halo = 0.060 / (1.0 + sqr(d / size) * 0.55);
                            float e = min(0.026 / max(size, 0.026), 1.0);      // the same light over more pixels
                            sum += vec3(0.80, 1.0, 0.24) * (core + halo) * (on * shy) * (0.35 + 0.65 * e) * (1.0 - smoothstep(30.0, 46.0, along))
                                 * smoothstep(1.5, 3.4, length(rel));                             // (one that flies right past the eye was a green ball as big as the moon)
                        }
                    }
                }
            }
        }
        // next cell
        float m = minOf(side);
        if (m * CELL > far2) break;
        vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
        side += mask * inv;
        cell += mask * stepDir;
    }
    return sum * night;
#elif defined WORLD_END && defined FIREFLIES
    // The End has no fireflies, but dust of the great light drifts up through its air. A grain here and there, small and nearly all of it gold. (There were four times as many
    // once, in three colours: confetti in front of everything)
    const float CELL = 3.1;
    vec3 sum = vec3(0.0);
    vec3 rise = vec3(0.10, 0.23, -0.07);
    vec3 hour = hourly(rise, CELL);
    vec3 base = eyePlace() - rise * mod(gTime, 3600.0);
    vec3 pos = base / CELL, cell = floor(pos);
    vec3 inv = 1.0 / (abs(rd) + 1e-5);
    vec3 stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
    vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
    float far2 = min(dist, 44.0);
    for (int i = 0; i < 24; i++) {
        vec3 own = mod(cell, hour), h = hash33(own + 29.0);
        if (h.x < 0.075) {
            vec3 h2 = hash33(own + 83.0);
            float t = gTime * (0.22 + 0.25 * h.y) + h.z * 90.0;
            vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 1.9 + vec3(sin(t), 0.6 * sin(t * 1.3 + 2.0), cos(t * 0.8)) * 0.45;
            vec3 rel = c - base;
            float along = dot(rel, rd);
            if (along > 0.5 && along < far2) {
                float d = length(rel - rd * along);
                float size = 0.008 + 0.009 * h2.z + along * pixelAngle * 0.50;
                if (d < size * 12.0) {
                    float e = min(0.014 / size, 1.0);
                    float glow = exp(-sqr(d / size) * 1.6) + 0.050 / (1.0 + sqr(d / size) * 0.6);
                    vec3 hue = h2.y < 0.78 ? vec3(1.0, 0.70, 0.40) : vec3(0.66, 0.46, 1.0);
                    sum += hue * glow * (0.35 + 0.65 * e) * (0.55 + 0.45 * sin(gTime * (0.7 + h.y) + h.x * 70.0)) * (1.0 - smoothstep(28.0, 44.0, along));
                }
            }
        }
        float m = minOf(side);
        if (m * CELL > far2) break;
        vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
        side += mask * inv;
        cell += mask * stepDir;
    }
    return sum * 0.34;
#else
    return vec3(0.0);
#endif
}

#endif // ALV_FIREFLIES

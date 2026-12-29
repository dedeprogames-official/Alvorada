#ifndef ALV_INFERNO
#define ALV_INFERNO

/*
    The Nether. Its sun is a sea of lava: light comes from below. Black smoke climbs from it in leaning columns and
    gathers under the roof, where it rolls like the belly of a thunderstorm - lit by the fire underneath and, now and
    then, from within by lightning. Embers rise, ash sinks, lava bursts out of the sea, and every landscape breathes
    air of its own: red spores, teal glowing dust, the cold breath of the souls, the ash of the deltas.

    Needs common, noise, clouds (for its 3D noise textures).
*/

const float LAVA_LEVEL = 31.9;
const vec3  LAVA_LIGHT = vec3(1.0, 0.27, 0.052);

// one value per landscape: wastes, crimson forest, warped forest, soul sand valley, basalt deltas
vec3 hellMix(vec3 wastes, vec3 crimson, vec3 warped, vec3 soul, vec3 basalt) {
    float w = max(1.0 - inCrimson - inWarped - inSoul - inBasalt, 0.0);
    return wastes * w + crimson * inCrimson + warped * inWarped + soul * inSoul + basalt * inBasalt;
}
float hellMix1(float wastes, float crimson, float warped, float soul, float basalt) {
    float w = max(1.0 - inCrimson - inWarped - inSoul - inBasalt, 0.0);
    return wastes * w + crimson * inCrimson + warped * inWarped + soul * inSoul + basalt * inBasalt;
}

// The thin haze that everything far away sinks into. (the game's own colour has a say: landscapes of other mods)
vec3 dimFogRadiance() {
    // (bright enough to stand out against: what is far away is a dark shape before a glow, and not a dark shape before the dark. The teal wood has a violet air, its opposite)
    vec3 own = hellMix(vec3(0.086, 0.032, 0.021), vec3(0.098, 0.019, 0.018), vec3(0.050, 0.040, 0.098), vec3(0.022, 0.070, 0.082), vec3(0.060, 0.056, 0.067));
    vec3 game = srgbToLinear(fogColor);
    return mix(own, game * (luminance(own) / max(luminance(game), 1e-4)), 0.30);
}
// Light without a direction. Never the colour of the fire: what the fire does not reach is dusk, violet and cold,
// and it is this contrast that makes the fire burn
vec3 dimAmbient() {
    return hellMix(vec3(0.060, 0.047, 0.064), vec3(0.068, 0.034, 0.052), vec3(0.034, 0.062, 0.086), vec3(0.030, 0.066, 0.088), vec3(0.060, 0.061, 0.075));
}
vec3 dimLight()       { return vec3(0.0); }
float dimFogDensity() { return 0.0026; }   // (thin enough that the rock a hundred blocks off still stands dark against the glow)

// The sea of lava lights everything above it from below
vec3 lavaGlow(float worldY) {
    float h = max(worldY - LAVA_LEVEL, 0.0);
    return LAVA_LIGHT * (0.150 * exp(-h / 24.0) + 0.040 * exp(-h / 80.0));
}
vec3 dimSky(vec3 rd) {
    // (nothing there: the glow of the sea below, smoke above)
    return dimFogRadiance() * mix(1.0, 0.45, smoothstep(0.0, 0.6, rd.y)) + LAVA_LIGHT * 0.030 * (1.0 - smoothstep(-0.45, 0.10, rd.y));
}

#ifdef STAGE_FRAGMENT

// ------------------------------------------------------------------------------------------------
// Smoke
// ------------------------------------------------------------------------------------------------
// where the smoke under the roof begins (above 112: here it is torn, and the rock shows)
float smokeBelly(vec2 xz) {
    vec2 q = xz + gTime * vec2(1.3, 0.5);
    return mix(122.0, 64.0, smoothstep(0.24, 0.72, noise2(q * 0.0074 + 3.0) * 0.64 + noise2(q * 0.0190 + 9.0) * 0.36));
}
// Extinction per block. fine: with the curls (for what is seen), without: for shadows and light
float hellSmoke(vec3 w, bool fine) {
    float t = gTime, h = w.y - LAVA_LEVEL;
    if (h < -1.0 || w.y > 128.0) return 0.0;
    float d = 0.0;
    // ---- the roof: banks rolling slowly over each other, in lumps the size of houses
    float belly = smokeBelly(w.xz);
    float roof = smoothstep(belly - 13.0, belly + 17.0, w.y);
    if (roof > 0.0) {
        vec4 b = textureLod(cloudBaseTex, vec3(w.x + t * 1.3, w.z + t * 0.5, w.y * 1.25 - t * 0.45) / 120.0, 0.0);
        float lump = b.r * 0.42 + b.g * 0.58;
        // (round heads and sharp creases between them, as in the belly of a thunderstorm)
        d = saturate((lump - mix(0.80, 0.30, roof)) * 4.6);
        if (fine && d > 0.0 && d < 0.98) {
            vec4 f = textureLod(cloudBaseTex, vec3(w.x + t * 2.1, w.z + t * 0.9, w.y - t * 1.4) / 37.0 + lump * 0.30, 0.0);
            float curl = 1.0 - saturate((f.b * 0.6 + f.r * 0.4 - 0.18) / 0.58);
            d = saturate(d - curl * curl * 1.25 * (1.0 - d));
        }
    }
    // ---- columns: pillars of smoke out of the fire. They lean with the wind that blows up there, and widen on the way
    vec2 foot = w.xz - vec2(0.88, 0.47) * h * h * 0.0046;
    const float CELL = 104.0;
    vec2 cell = floor(foot / CELL);
    vec3 r = hash33(vec3(cell, 11.0));
    if (r.z < 0.62) {
        vec2 axis = foot - (cell + 0.5 + (r.xy - 0.5) * 0.44) * CELL;
        axis += (noise2v(vec2(h * 0.045 - t * 0.12, r.x * 50.0)) - 0.5) * (3.0 + h * 0.16);              // (it snakes)
        float R = mix(5.0, 8.5, r.y) + h * 0.17;
        float q = length(axis) / R;
        if (q < 1.75) {
            vec4 b = textureLod(cloudBaseTex, vec3(foot.x, foot.y, h * 0.80 - t * 3.4) / 46.0, 0.0);
            float lump = b.g * 0.60 + b.r * 0.40;
            float c = saturate((1.05 - q + (lump - 0.5) * 2.3) * 2.2);
            if (fine && c > 0.0 && c < 0.98) {
                vec4 f = textureLod(cloudBaseTex, vec3(foot.x, foot.y, h - t * 6.0) / 19.0 + lump * 0.25, 0.0);
                float curl = 1.0 - saturate((f.b * 0.55 + f.r * 0.45 - 0.18) / 0.58);
                c = saturate(c - curl * curl * 1.05 * (1.0 - c));
            }
            d = max(d, c * smoothstep(0.0, 6.0, h) * (0.55 + 0.45 * exp(-h / 40.0)));
        }
    }
    return d * 0.135 * hellMix1(1.0, 0.80, 0.65, 0.70, 1.15) * NETHER_SMOKE;
}

// What the smoke at w sends to the eye, per unit of scattering: fire from below (shaded by the smoke in between),
// the dusk of the place, lightning.  p: relative to the eye
vec3 smokeLight(vec3 w, vec3 p, float own) {
    // three looks down towards the fire: the skin of a billow glows, its body is black
    float below = hellSmoke(w - vec3(0.5, 3.0, 0.2), true) * 5.0 + hellSmoke(w - vec3(1.2, 9.0, 0.6), false) * 8.0 + hellSmoke(w - vec3(2.0, 22.0, 1.0), false) * 16.0;
    float h = max(w.y - LAVA_LEVEL, 0.0);
    float fire = (0.88 * exp(-below * 1.05) + 0.12 * exp(-below * 0.25)) * (0.10 + 0.95 * exp(-h / 30.0) + 1.0 * exp(-h / 9.0));
    // (the sea does not lie everywhere: some of the smoke hangs over fire, some over rock)
    fire *= 0.25 + 1.5 * smoothstep(0.30, 0.74, noise2(w.xz * 0.0105 + 57.0));
    vec3 J = LAVA_LIGHT * fire * hellMix1(0.340, 0.260, 0.110, 0.100, 0.200) + dimAmbient() * 0.070 + dimFogRadiance() * 0.050;
    // fires of its own, deep inside: slow red veins
    float vein = noise2(w.xz * 0.034 + vec2(w.y * 0.045, gTime * 0.020)) * 0.6 + noise2(w.zx * 0.079 - vec2(gTime * 0.035, w.y * 0.06)) * 0.4;
    J += LAVA_LIGHT * 0.10 * pow(saturate(1.0 - abs(vein - 0.50) * 9.0), 2.0) * smoothstep(0.060, 0.130, own) * smoothstep(60.0, 80.0, w.y) * (1.0 - 0.85 * (inSoul + inWarped + 0.7 * inBasalt));
    if (gStrike > 0.01) {
        vec3 s = p - gStrikePos;
        float r2 = dot(s, s);
        J += HELL_STRIKE * gStrike * (2.2 / (1.0 + r2 / 420.0) + 0.36 / (1.0 + r2 / 5200.0));
    }
    return J;
}

// The thin haze, thickest over the lava
float hellHaze(vec3 w) {
    float h = max(w.y - LAVA_LEVEL, 0.0);
    float n = noise2(w.xz * 0.021 + vec2(gTime * 0.020, w.y * 0.017)) * 0.6 + noise2(w.xz * 0.057 - vec2(w.y * 0.030, gTime * 0.041)) * 0.4;
    float d = dimFogDensity() * (0.45 + 1.5 * n * n) * hellMix1(1.0, 1.35, 1.10, 1.10, 1.45);
    return d * (0.85 + 0.30 * exp(-h / 9.0));                           // (a little thicker over the melt, not a veil on it)
}

// ------------------------------------------------------------------------------------------------
// What flies in the air. Returns premultiplied colour and coverage
// ------------------------------------------------------------------------------------------------
// One kind of particle on a drifting lattice. v: drift (blocks/s), cell: size of a cell, share: how many cells hold one
// Returns the summed brightness of the specks (x: core and halo, y: random hue of the brightest, z: coverage)
vec3 hellSpecks(vec3 rd, float dist, float pixelAngle, vec3 v, float cell, float share, float size0, float trail, float wander, float reach, float seed) {
    vec3 hour = hourly(v, cell);
    vec3 base = eyePlace() - v * mod(gTime, 3600.0);
    vec3 pos = base / cell, c0 = floor(pos);
    vec3 inv = 1.0 / (abs(rd) + 1e-5);
    vec3 dirS = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
    vec3 side = (dirS * (c0 - pos) + dirS * 0.5 + 0.5) * inv;
    float far2 = min(dist, reach);
    vec3 r = vec3(0.0);
    vec3 vt = v - rd * dot(v, rd);                                  // the part of the motion that is seen
    float vt2 = max(dot(vt, vt), 1e-6);
    float best = 0.0;
    for (int i = 0; i < 26; i++) {
        vec3 one = mod(c0, hour), h = hash33(one + seed);
        if (h.x < share) {
            vec3 h2 = hash33(one + seed + 61.0);
            float t = gTime * (0.7 + 1.1 * h.y) + h.z * 90.0;
            vec3 c = (c0 + 0.5) * cell + (h2 - 0.5) * cell * 0.55 + vec3(sin(t) + 0.5 * sin(t * 2.7 + 1.0), 0.5 * sin(t * 1.6 + 2.0), cos(t * 0.9) + 0.5 * sin(t * 2.2)) * wander;
            vec3 rel = c - base;
            float along = dot(rel, rd);
            if (along > 0.35 && along < far2) {
                vec3 off = rel - rd * along;
                off -= vt * clamp(dot(off, vt) / vt2, -trail, trail);
                float own = size0 * (0.35 + 1.3 * h2.z * h2.z);
                float size = own + along * pixelAngle * 0.50;
                float d = length(off) / size;
                if (d < 11.0) {
                    float e = min(own / size, 1.0);                               // the same light over more pixels
                    float fade = smoothstep(1.2, 5.0, along) * (1.0 - smoothstep(reach * 0.6, reach, along));
                    float flick = 0.65 + 0.35 * sin(gTime * (5.0 + 9.0 * h.y) + h.x * 300.0);
                    float g = (exp(-d * d * 1.5) + 0.035 / (1.0 + d * d * 0.5)) * (0.25 + 0.75 * e) * fade * flick;
                    r.x += g;
                    if (g > best) { best = g; r.y = h2.y; }
                    r.z = max(r.z, exp(-d * d * 1.2) * sqrt(e) * fade);
                }
            }
        }
        float m = minOf(side);
        if (m * cell > far2) break;
        vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
        side += mask * inv;
        c0 += mask * dirS;
    }
    return r;
}

vec4 renderHellAir(vec3 rd, float dist, float pixelAngle) {
    vec4 o = vec4(0.0);
#ifdef NETHER_PARTICLES
    float h = max(cameraPosition.y - LAVA_LEVEL, 0.0);
    float gain = 1.0 / max(stateFetch(STATE_EXPOSURE).r, 0.25);
    // embers: quick small ones, slow big ones, most of them down where the fire is
    // (few enough that one follows a single one with the eye. Twice as many were a snowfall of dots before every view)
    float many = mix(0.10, 0.34, exp(-h / 34.0)) * hellMix1(1.0, 0.75, 0.35, 0.25, 0.85);
    vec3 a = hellSpecks(rd, dist, pixelAngle, vec3(0.62, 1.60, 0.28), 2.1, 0.30 * many, 0.0060, 0.016, 0.20, 34.0, 7.0);
    vec3 b = hellSpecks(rd, dist, pixelAngle, vec3(0.34, 0.85, 0.16), 3.6, 0.26 * many, 0.0105, 0.020, 0.40, 46.0, 143.0);
    o.rgb += mix(vec3(1.0, 0.17, 0.02), vec3(1.0, 0.56, 0.16), a.y) * a.x * 15.0 * gain;
    o.rgb += mix(vec3(1.0, 0.13, 0.015), vec3(1.0, 0.46, 0.10), b.y) * b.x * 17.0 * gain;
    // ash: grey flakes that sink. They glow a little on their underside
    float ash = hellMix1(0.16, 0.06, 0.0, 0.10, 0.80);
    if (ash > 0.01) {
        vec3 c = hellSpecks(rd, dist, pixelAngle, vec3(0.42, -0.60, 0.22), 1.9, ash * 0.70, 0.0150, 0.006, 0.34, 26.0, 311.0);
        vec3 lit = (dimAmbient() * 1.5 + lavaGlow(cameraPosition.y) * 0.45 + HELL_STRIKE * gStrike * 0.15) * mix(0.35, 0.75, c.y);
        o = vec4(mix(o.rgb, lit, c.z * 0.9), max(o.a, c.z * 0.9));
    }
    // spores of the forests: they hang in the air and shine by themselves
    float sp = inCrimson + inWarped;
    if (sp > 0.01) {
        vec3 c = hellSpecks(rd, dist, pixelAngle, vec3(0.10, 0.16, -0.06), 2.6, 0.20 * sp, 0.011, 0.0, 0.42, 36.0, 517.0);
        vec3 hue = inWarped > inCrimson ? mix(vec3(0.04, 0.80, 0.66), vec3(0.16, 0.45, 1.0), c.y) : mix(vec3(1.0, 0.05, 0.07), vec3(1.0, 0.22, 0.14), c.y);
        o.rgb += hue * c.x * 3.8 * gain * (1.0 - o.a);
    }
    // the souls: pale flames without a fire, wandering upwards out of the sand
    if (inSoul > 0.01) {
        vec3 c = hellSpecks(rd, dist, pixelAngle, vec3(0.12, 0.55, 0.05), 7.5, 0.20 * inSoul, 0.032, 0.60, 1.00, 80.0, 733.0);
        o.rgb += mix(vec3(0.10, 0.75, 0.85), vec3(0.35, 0.80, 1.0), c.y) * c.x * 2.4 * gain * (1.0 - o.a);
        vec3 e = hellSpecks(rd, dist, pixelAngle, vec3(0.16, 0.80, 0.10), 3.0, 0.11 * inSoul, 0.0062, 0.02, 0.30, 40.0, 907.0);
        o.rgb += vec3(0.12, 0.85, 1.0) * e.x * 4.5 * gain * (1.0 - o.a);
    }
#endif
    return o;
}

#endif // STAGE_FRAGMENT
#endif // ALV_INFERNO

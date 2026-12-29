#ifndef ALV_SURFACE
#define ALV_SURFACE

/*
    What the land looks like before any light falls on it: the greens of plants, the seasons, lava, the wet of the
    rain and the snow. The game's own chunks (gbuffers_terrain), Distant Horizons (dh_terrain) and Voxy
    (voxy_opaque) all pass through here, so that nobody can see where one ends and the next begins.

    Needs basics, noise (noise2), gbuffer, and the uniforms soak, puddleFill, rainStrength, snowCover, winterSnow,
    yearNow, cameraPosition, frameTimeCounter. With SURFACE_RIPPLES also water.glsl.
*/

#include "/lib/lava.glsl"
#ifdef SURFACE_SHORE
#include "/lib/shore.glsl"
#endif

#if SEASONS > 0
// The year turns: fresh yellow-green in spring, the game's own summer, trees in flames in autumn (each in
// its own colour and at its own time), straw and grey in winter. Brightness stays, only the hue moves.
vec3 seasonColor(vec3 lin, vec3 wp, bool leaves) {
    float tree = noise2(wp.xz * 0.085 + 31.0);                  // which colour this tree turns
    float early = noise2(wp.xz * 0.060 + 77.0) - 0.5;           // and how early
    float y = yearNow + early * 0.5;
    float spring = max(1.0 - abs(y - 0.5) * 1.25, 0.0) + max(1.0 - abs(y - 4.5) * 1.25, 0.0);
    float autumn = smoothstep(2.0, 2.45, y) * (1.0 - smoothstep(3.0, 3.4, y));
    // (the year is a ring: the turn from its last day to its first must not be seen)
    float round_ = y < 2.0 ? y + 4.0 : y, winter = smoothstep(3.0, 3.4, round_) * (1.0 - smoothstep(4.0, 4.25, round_));
    float l = luminance(lin);
    vec3 springC = vec3(0.86, 1.08, 0.30), autumnC, winterC;
    if (leaves) {
        autumnC = mix(vec3(1.62, 1.00, 0.16), vec3(2.10, 0.78, 0.10), smoothstep(0.30, 0.52, tree));
        autumnC = mix(autumnC, vec3(2.75, 0.50, 0.16), smoothstep(0.55, 0.75, tree));
        winterC = vec3(1.18, 0.98, 0.72);
    } else {
        autumnC = vec3(1.42, 1.00, 0.34);
        winterC = vec3(1.30, 0.98, 0.56);
    }
    lin = mix(lin, l * springC, 0.45 * spring);
    lin = mix(lin, l * autumnC, autumn * (leaves ? 0.94 : 0.55));
    lin = mix(lin, l * winterC * 0.95, winter * (leaves ? 0.82 : 0.70));
    return lin;
}
#endif

// srgb: texture times tint, tint: the colour of the biome in it, wp: position in the world
vec3 surfaceFoliage(vec3 srgb, vec3 tint, vec3 wp, int mat) {
#ifdef NATURAL_FOLIAGE
// The game tints grass and leaves with greens no leaf has ever had. Chlorophyll keeps some red and
// some blue: go part of the way towards the colours that spectrometers find in meadows and woods.
if (tint.g > tint.b * 1.12 && tint.g >= tint.r * 0.96 && srgb.g > srgb.b) {
    vec3 lin = srgbToLinear(srgb);
    // (only a little: red pushed into grass is what turns a meadow lime and olive. The green of the game stays the green)
    vec3 leaf = vec3(max(lin.r, lin.g * 0.24), lin.g * 0.97, max(lin.b, lin.g * 0.12));
    lin = mix(lin, leaf, mat == MAT_LEAVES ? 0.15 : 0.30) * (matIsFoliage(mat) ? 1.04 : 0.96);       // (crowns may be lush)
    // A meadow keeps the green the game gave it: under a warm sun that is already the yellow-green of a real one, and
    // every bit of colour more turned it into a deep, plastic green that drank the light (measured on the calibration
    // board: the game's grass is about half saturated, and so is a meadow in a photograph)
    // (crowns: the blue sky in their own shade already cools them, so they keep the warm green the game gave them)
    // (No leaf is without red or without blue: chlorophyll leaves half as much red as green, and a fifth of blue. The greens the game gives to jungles and palms have next to
    // none of either, and under a real sun they are neon. What lies outside of what grows is brought back to its rim, at the same brightness)
    {
        float y0 = luminance(lin), g = max(lin.g, 1e-5);
        vec2 rb = lin.rb / g, lo = mat == MAT_LEAVES ? vec2(0.42, 0.18) : vec2(0.55, 0.215), hi = mat == MAT_LEAVES ? vec2(0.68, 0.34) : vec2(0.68, 0.32);
        rb = mix(clamp(rb, lo, hi), rb, 0.22);
        lin = g * vec3(rb.x, 1.0, rb.y);
        lin *= y0 / max(luminance(lin), 1e-6);
    }
    {
        // No two trees have quite the same green, no two branches catch the same light, and a meadow is
        // a patchwork of lusher and drier spots. (one flat tint is what makes a forest look like plastic)
        bool crown = mat == MAT_LEAVES;
        float tree = noise2(wp.xz * 0.075 + wp.y * 0.012 + 12.0) - 0.5;
        float branch = noise2(wp.xz * 0.46 + wp.y * vec2(0.37, -0.31) + 40.0) - 0.5;
        lin *= 1.0 + tree * (crown ? 0.34 : 0.22) + branch * (crown ? 0.46 : 0.15);
        lin.r *= 1.0 + (noise2(wp.xz * 0.051 + 77.0) - 0.5) * (crown ? 0.34 : 0.20);       // yellower, bluer
    }
#if SEASONS > 0
    // spruce keeps its needles (the game gives it one fixed, greyish tint)
    bool evergreen = abs(tint.r - tint.b) < 0.03 && mat == MAT_LEAVES;
    if (!evergreen) lin = seasonColor(lin, wp, mat == MAT_LEAVES);
#endif
    srgb = linearToSrgb(max(lin, vec3(0.0)));
} else if (mat >= MAT_PLANT && mat <= MAT_PLANT_UPPER && srgb.g > max(srgb.r, srgb.b) * 1.12) {
    // the stems and leaves of flowers are painted in a green of their own, and a loud one: bring it down to that of the grass
    vec3 lin = srgbToLinear(srgb);
    float l = luminance(lin);
    srgb = linearToSrgb(mix(lin, vec3(max(lin.r, lin.g * 0.50), lin.g * 0.86, max(lin.b, lin.g * 0.22)) * 0.5 + l * vec3(0.66, 1.18, 0.30) * 0.42, 0.72));
} else if (mat == MAT_LEAVES) {
    // blossoms, azaleas: only lighter and darker branches
    float branch = noise2(wp.xz * 0.46 + wp.y * vec2(0.37, -0.31) + 40.0) - 0.5;
    srgb *= 1.0 + branch * 0.16;
}
#endif
    return srgb;
}

#ifdef VOXY_PATCH
// The side of a grass block wears a green edge, grey in the texture until the colour of the biome is laid over it.
// From afar earth and edge melt into one texel, and the mod can no longer tell what to tint. Find the share of grey in
// the mixture and give it the green that grows in this climate (x: warmth, y: rain)
vec3 turfSide(vec3 c, vec3 wp, vec2 climate) {
    float k = saturate(1.0 - 2.0 * (c.r - c.b) / max(c.r, 1e-3));            // (in earth red is twice as strong as blue)
    vec3 T = mix(vec3(0.502, 0.706, 0.592), mix(vec3(0.749, 0.718, 0.333), vec3(0.278, 0.804, 0.200), climate.x * climate.y), climate.x);
    const vec3 GREY = vec3(0.606);
    return max(c + k * (surfaceFoliage(GREY * T, T, wp, MAT_DEFAULT) - GREY), vec3(0.0));
}
#endif

// molten: how hot it is here (0..1), amp: height of the swell here (blocks), N: the normal of its hills
// Upwellings: now and then a patch of the melt is pushed up from below, swells hotter and sinks back. A smooth sum over
// the neighbouring cells rather than the nearest one, so that no border between two of them can ever show.
float lavaUpwell(vec2 x, float t) {
    vec2 i = floor(x), f = fract(x);
    float s = 0.0;
    for (int b = -1; b <= 1; b++) {
        for (int a = -1; a <= 1; a++) {
            vec2 g = vec2(float(a), float(b));
            float clock = t / 34.0 + hash33(vec3(i + g, 7.0)).z, k = floor(clock);
            vec3 r = hash33(vec3(i + g + k * 13.0, 19.0));                // (somewhere else every round)
            vec2 d = g + 0.15 + 0.70 * r.xy - f;
            float life = sin(3.14159265 * fract(clock));
            s += life * life * (0.55 + 0.45 * r.z) * exp(-dot(d, d) * 9.0);
        }
    }
    return s;
}

vec3 surfaceLava(vec3 texel, vec3 n, vec3 wp, float amp, out float molten, out vec3 N) {
    // Lava is a liquid: thick, slow, hot all the way through. Its pattern belongs to the world, not to the block: the
    // picture of the game is the same in every block, so whatever is taken from it repeats block by block, and from above
    // the sea becomes a chequerboard. Nothing is taken from it. Through the melt drift broad soft currents, hotter here and
    // cooler there, with upwellings that swell and fade and a fine stir close by. No line in any of it, and no lattice
    // either: every layer is turned its own way and pushed around by the stir below it, as far as its own patches are wide.
    vec3 an = abs(n);
    float t = frameTimeCounter;
    bool level = an.y > 0.5;
    vec2 q = level ? wp.xz : vec2(an.x > an.z ? wp.z : wp.x, (wp.y + t * 0.75) * 0.40);      // (a fall is pulled long)
    vec2 drift = vec2(t * 0.016, -t * 0.011);
    vec2 p = q + (noise2v(mat2(0.80, -0.60, 0.60, 0.80) * q * 0.021 + drift * 0.5) - 0.5) * 22.0;
    p += (noise2v(mat2(0.36, 0.93, -0.93, 0.36) * p * 0.067 - drift * 0.9 + 5.0) - 0.5) * 7.0;
    float broad = noise2(mat2(0.96, 0.28, -0.28, 0.96) * p * 0.047 + drift) * 0.56
                + noise2(mat2(0.53, -0.85, 0.85, 0.53) * p * 0.109 - drift * 1.4 + 3.0) * 0.30
                + noise2(mat2(-0.17, 0.99, -0.99, -0.17) * p * 0.263 + drift * 2.0 + 8.0) * 0.14;
    float well = lavaUpwell(mat2(0.70, 0.71, -0.71, 0.70) * p * (1.0 / 9.0) + drift * 0.9, t);
    float fine = noise2(mat2(0.85, -0.53, 0.53, 0.85) * p * 1.37 + drift * 7.0) * 0.6
               + noise2(mat2(0.42, 0.91, -0.91, 0.42) * p * 3.11 - drift * 11.0 + 9.0) * 0.4;
    fine = (fine - 0.5) * (1.0 - smoothstep(8.0, 40.0, length(wp - cameraPosition)));     // (far off it would only shimmer)
    molten = 0.32 + (broad - 0.50) * 1.45 + well * 0.30 + fine * 0.22;
    if (!level) {
        // A fall is not a bar of one colour. The melt comes down in ropes of unequal speed that part and join, hot where they are thick, redder between them; the finer
        // the threads, the quicker they are
        float u = q.x, y = wp.y, near = 1.0 - smoothstep(10.0, 60.0, length(wp - cameraPosition));
        u += (noise2(vec2(u * 0.55 + 7.0, (y + t * 1.3) * 0.13)) - 0.5) * 1.3 + (noise2(vec2(u * 1.7 + 31.0, (y + t * 1.9) * 0.31)) - 0.5) * 0.42;
        float ropes = noise2(vec2(u * 1.35, (y + t * 2.1) * 0.085 + 3.0)) * 0.50 + noise2(vec2(u * 3.40 + 17.0, (y + t * 2.9) * 0.150)) * 0.32 + noise2(vec2(u * 8.10 + 5.0, (y + t * 3.7) * 0.270)) * 0.18 * near + 0.09 * (1.0 - near);
        molten = 0.40 + (ropes - 0.50) * 1.75 + (broad - 0.50) * 0.45;
    }
    N = n;
#ifdef LAVA_WAVES
    if (level && n.y > 0.0) {
        const float e = 0.35;
        bool sea = abs(wp.y - 31.9) < 1.4;
        float h = lavaHeight(wp.xz, t, amp, sea);
        vec2 slope = vec2(lavaHeight(wp.xz + vec2(e, 0.0), t, amp, sea) - h, lavaHeight(wp.xz + vec2(0.0, e), t, amp, sea) - h) / e;
        N = normalize(vec3(-slope.x, 1.0, -slope.y));
        // A skin that cools as it rises: the backs of the hills are deeper in colour, the hollows hotter. And one sees less
        // deep into the glow the flatter one looks at it, so every slope that leans towards the eye is brighter
        vec3 V = normalize(cameraPosition - wp);
        float lean = dot(normalize(vec3(-slope.x * 2.4, 1.0, -slope.y * 2.4)), V) - V.y;
        molten += (lean * 0.40 - clamp(h, -0.6, 0.6) * 0.22) * smoothstep(0.02, 0.15, amp);
#if defined WORLD_NETHER && defined NETHER_PARTICLES
        if (sea) molten += burstSwell(wp.xz, t).y * saturate(amp * 2.2 - 0.2);
#endif
    }
#endif
    molten = saturate(molten);
    // Melt is red where it has cooled a little, orange where it is hot, and yellow only in the hottest veins: saturated all the
    // way, glowing, never the pale salmon of something lit from outside
    vec3 c = mix(vec3(0.40, 0.030, 0.002), vec3(1.0, 0.190, 0.008), smoothstep(0.0, 0.50, molten));
    c = mix(c, vec3(1.0, 0.52, 0.055), smoothstep(0.55, 1.0, molten));
    return linearToSrgb(c);
}

// gloss, reflectance and glow of the block (molten: from surfaceLava, or -1. lightLevel: 0..1, or -1 if unknown)
void surfaceMaterial(inout GBufferData g, inout vec3 srgb, float molten, float lightLevel) {
#ifdef WORLD_END
    // (the stone of this place is pale, not yellow: it takes the colour of whatever light falls on it)
    if ((g.material == MAT_DEFAULT || g.material == MAT_MASONRY) && srgb.r > srgb.b * 1.12 && srgb.g > srgb.b * 1.10 && abs(srgb.r - srgb.g) < 0.10) srgb = mix(srgb, vec3(0.98, 0.95, 1.00) * luminance(srgb), 0.55);
#endif
    vec2 sp = matSpecular(g.material, srgbToLinear(srgb));
    g.smoothness = sp.x;
    g.f0 = sp.y;
    g.emission = matEmission(g.material, srgb, lightLevel);
#ifdef WORLD_END
    if (g.material == MAT_GEM) g.f0 = max(g.f0, 0.22);                  // (black glass under such a sky is a mirror)
#endif
    if (molten >= 0.0) g.emission = 0.05 + 0.44 * molten * sqrt(molten);   // (bright, but within what the eye's curve keeps coloured)
}

// The wind leaves snow in long soft waves with a finer crust on them. Returns the slope of the surface
float snowHeight(vec2 p) {
    vec2 q = vec2(dot(p, vec2(0.88, 0.47)) * 0.60, dot(p, vec2(-0.47, 0.88)) * 0.30);
    return noise2(q) * 0.30 + noise2(p * 1.35 + 7.0) * 0.060 + noise2(p * 3.7 + 21.0) * 0.016;
}
vec2 snowDrift(vec2 p, float dist) {
    const float E = 0.06;
    float h = snowHeight(p);
    return vec2(snowHeight(p + vec2(E, 0.0)) - h, snowHeight(p + vec2(0.0, E)) - h) / E
         * (1.0 - smoothstep(30.0, 110.0, dist));
}

// deep: how far down in the relief of its texture this spot lies (0..1), ownRelief: the texture pack brings normals
// reliefDeep: how far below the surface this spot of the relief lies, 0..1.  On a blade of grass: minus the place along it, from
// just below 0 at the root to -1 at the tip
#if defined RAIN_PUDDLES && defined SURFACE_RIPPLES
// Where a drop strikes hard ground it throws up a little crown, a finger high, gone in a tenth of a second: hundreds of them at once are what makes a street dance in the rain. They stand on
// the ground: a point of it lies behind every crown between it and the eye, so the one that hides it is looked up from here, a step or two towards the eye. rel: from the eye, blocks
float rainCrowns(vec3 wp, vec3 rel) {
    float flatDist = max(length(rel.xz), 0.05), dist = length(rel);
    vec2 away = rel.xz / flatDist, side = vec2(-away.y, away.x);
    float slope = max(-rel.y, 0.05) / flatDist;                                         // how high above the ground the ray is, one block before it gets there
    float px = dist * 2.0 * gbufferProjectionInverse[1][1] / viewHeight, sum = 0.0;
    const float CELL = 0.27;
    vec2 last = vec2(1e9);
    for (int i = 0; i < 3; i++) {
        float back = float(i) * 0.5 * min(0.105 / slope, CELL * 2.0);
        vec2 cell = floor((wp.xz - away * back) / CELL);
        if (cell == last) continue;
        last = cell;
        vec3 h = hash33(vec3(cell, 3.0));
        float beat = frameTimeCounter * mix(1.7, 2.7, h.x) + h.y * 11.0;
        vec3 q = hash33(vec3(cell, floor(beat) * 7.0 + 1.0));
        float life = fract(beat) * 2.4;
        if (life >= 1.0) continue;
        vec2 d = wp.xz - (cell + 0.18 + 0.64 * q.xy) * CELL;
        float a = dot(d, away), b = dot(d, side), z = a * slope;                        // (behind it by a: the ray crosses its place at the height z)
        float tall = mix(0.030, 0.095, q.z * q.z) * 4.0 * life * (1.0 - life) + 0.004, wide = mix(0.012, 0.040, q.z) * (0.35 + 0.65 * life);
        if (z < -px || z > tall * 1.5 + px || abs(b) > wide * 1.4 + px * 2.0) continue;
        // (five thin jets that lean outwards, no two alike, each with a bead at its tip, and a breath of spray between them)
        float one = 0.0;
        for (int j = 0; j < 5; j++) {
            float r1 = fract(q.x * 7.3 + float(j) * 0.618), r2 = fract(q.y * 11.7 + float(j) * 0.382), high = tall * mix(0.45, 1.0, r1);
            float at = wide * cos((float(j) + 0.15 + 0.7 * r2) * 0.6283), up = saturate(z / high);
            float t = sqrt(sqr(mix(0.0038, 0.0016, up)) + px * px * 0.28);
            float jet = exp(-sqr((b - at * (0.40 + 0.60 * up)) / t)) * smoothstep(-px, px, z) * (1.0 - smoothstep(high - px, high + px, z)) * mix(0.0038, 0.0016, up) / t;
            float tb = sqrt(0.0034 * 0.0034 + px * px * 0.28);
            float bead = exp(-(sqr(b - at * 1.12) + sqr(z - high * 1.18)) / (tb * tb)) * sqr(0.0034 / tb) * 1.3;
            one = max(one, max(jet * 0.75, bead));
        }
        one += 0.16 * exp(-sqr(b / (wide * 0.8 + px))) * smoothstep(-px, px, z) * (1.0 - smoothstep(tall * 0.2, tall * 0.8 + px, z));
        sum = max(sum, one * (1.0 - life * 0.5));
    }
    return sum;
}
#endif

void surfaceWeather(inout GBufferData g, inout vec3 srgb, vec3 tint, vec3 wp, float reliefDeep, bool ownRelief) {
    int mat = g.material;
    float dist = length(wp - cameraPosition);
    float dry = 0.0;
#ifdef RAIN_ROOF
    if (max(soak, snowCover) > 0.005 && g.skyLight > 0.93) dry = rainRoof(wp - cameraPosition + g.flatNormal * 0.3);
#endif
#if defined RAIN_PUDDLES
    // Rain soaks what lies open to the sky. First everything darkens and takes on a sheen, then water
    // gathers in the low spots, and the longer it rains the further the puddles spread.
    // (full sky light only: under water and under a roof it is one step darker)
    // (and on lava no puddle ever stands)
    if (soak > 0.01 && g.skyLight > 0.93 && dry < 0.5 && mat != MAT_LAVA) {
        float open = smoothstep(0.935, 0.985, g.skyLight);
        if (matIsFoliage(mat)) {
            // dripping leaves: a little sheen, and a deeper green (deeper, not louder: under the sun that follows a shower a lawn with more colour in it turned to lime)
            float damp = soak * open;
            g.smoothness = mix(g.smoothness, mat == MAT_LEAVES ? 0.50 : 0.36, damp * 0.8);
            srgb = max(mix(vec3(luminance(srgb)), srgb, 1.0 + 0.04 * damp), vec3(0.0)) * (1.0 - (reliefDeep < 0.0 ? 0.12 : 0.18) * damp);
        } else {
            float up = smoothstep(0.55, 0.95, g.flatNormal.y);
            float wet = soak * open * mix(0.45, 1.0, up);
            float n = noise2(wp.xz * 0.19) * 0.52 + noise2(wp.xz * 0.47 + 5.0) * 0.30 + noise2(wp.xz * 1.6 + 11.0) * 0.18;
            // (a lawn drinks most of it: puddles prefer paths, rock and sand)
            bool turf = tint.g > tint.b * 1.12 && tint.g > 0.02 && mat == MAT_DEFAULT;
            float level = mix(0.80, turf ? 0.575 : 0.50, puddleFill);
            // (water finds the low places: the joints between the stones fill long before the stones go under)
            n += saturate(reliefDeep * 3.2) * 0.17 - 0.035 * smoothstep(0.0, 0.06, reliefDeep);
            float puddle = smoothstep(level, level + 0.035, n) * up * open * smoothstep(0.02, 0.25, puddleFill);
            float shore = smoothstep(level - 0.07, level, n) * up * open * puddleFill;       // sodden rim
            // wet soil is darker and richer in colour: light gets trapped in the film of water
            // (not what glows: a lamp is as bright in the wet as in the dry)
            float dull = 1.0 - saturate(g.emission), porous = (1.0 - smoothstep(0.25, 0.60, g.smoothness)) * dull;
            float l = luminance(srgb);
            srgb = mix(vec3(l), srgb, 1.0 + 0.16 * wet * porous);
            srgb *= mix(1.0, turf ? 0.74 : 0.62, saturate(wet * 0.70 + shore * 0.35) * mix(0.3 * dull, 1.0, porous)) * mix(1.0, 0.66, puddle * dull);
            srgb = max(srgb, vec3(0.0));
            // (wet earth, wet stone, wet grass: everything wears a film that holds a piece of the sky)
            g.smoothness = mix(g.smoothness, mix(max(g.smoothness, turf ? 0.54 : 0.68), 0.975, puddle), wet);
            // (a touch more mirror than water really has, or nobody looking down would ever see a puddle)
            g.f0 = max(g.f0, mix(0.045 * wet, 0.075, puddle));
            g.normal = normalize(mix(g.normal, g.flatNormal, max(puddle, (mat == MAT_PAVED || porous < 0.5 ? 0.86 : 0.45) * wet)));
#ifdef SURFACE_RIPPLES
            // drops falling into the puddles
            if (puddle > 0.05 && rainStrength > 0.05 && dist < 28.0) {
                vec2 rs = waterRainRipples(waterCoord(wp - cameraPosition), frameTimeCounter) * rainStrength * puddle * (1.0 - smoothstep(14.0, 28.0, dist));
                g.normal = normalize(g.normal + vec3(-rs.x, 0.0, -rs.y) * 0.40);
            }
            // ... and everywhere the crowns they throw up
            if (!turf && up > 0.5 && rainStrength > 0.05 && dist < 22.0 && wp.y < cameraPosition.y && g.emission < 0.2) {
                float crown = rainCrowns(wp, wp - cameraPosition) * rainStrength * (1.0 - snowStorm) * open * (1.0 - smoothstep(11.0, 22.0, dist));
                srgb = mix(srgb, vec3(0.90, 0.93, 0.96), saturate(crown * 1.5));      // (it lives for a few frames only, and the temporal filter eats half of it)
                g.normal = normalize(mix(g.normal, g.flatNormal, crown));
                g.smoothness = mix(g.smoothness, 0.30, crown);
            }
#endif
        }
    }
#endif

#if defined SNOW_COVER
    // Where it snows, snow stays: on the ground, on roofs and branches, a little on every leaf.
    if (snowCover > 0.005 && g.skyLight > 0.93 && dry < 0.5 && mat != MAT_SNOW && mat != MAT_WATER_PLANT && mat != MAT_LAVA && g.emission < 0.2) {
        float open = smoothstep(0.935, 0.985, g.skyLight);
        // (from a mountain top the valleys stay green: there is a snow line not far below. Not in winter)
        // (only for whoever stands high up, on a mountain: from a tower in a snowy plain the ground below turned green, and the snow line went up and down with him)
        open *= mix(1.0, smoothstep(72.0, 92.0, wp.y), smoothstep(112.0, 150.0, cameraPosition.y) * (1.0 - winterSnow));
        open *= 1.0 - smoothstep(0.74, 0.90, g.blockLight);                  // lamps keep their surroundings bare
        vec3 an = abs(g.flatNormal);
        vec2 sc = an.y > 0.5 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
        bool leaf = mat == MAT_LEAVES;
        // (a turf block wears its green over the edge: that lip turns white with the top)
        bool lip = an.y < 0.5 && mat == MAT_DEFAULT && tint.g > tint.b * 1.12 && tint.g > 0.02;
        float catches = lip ? 1.0 : smoothstep(0.35, 0.80, g.flatNormal.y);
        if (leaf) catches = mix(0.50, 1.0, saturate(g.flatNormal.y));
        else if (mat == MAT_VINE) catches = 0.40;
        else if (matIsFoliage(mat)) catches = reliefDeep < 0.0 ? mix(0.42, 1.0, -reliefDeep) : mix(0.34, 0.72, fract(wp.y + 0.001));        // the tips are whitest
        float n = noise2(sc * 1.7 + 3.0) * 0.40 + noise2(sc * 5.3 + 9.0) * 0.32 + noise2(sc * 0.21) * 0.28;
        n -= saturate(reliefDeep * 3.0) * 0.30 * step(0.5, an.y);                                   // (it gathers in the joints)
        float cover = smoothstep(0.0, 0.20, snowCover * 1.30 * catches * mix(0.40, 1.0, open) - n) * smoothstep(0.0, 0.30, open);
        if (cover > 0.0) {
            float grain = 0.955 + 0.045 * noise2(sc * 31.0);
            srgb = mix(srgb, vec3(0.885, 0.912, 0.950) * grain, cover);
            g.smoothness = mix(g.smoothness, 0.30, cover);
            g.normal = normalize(mix(g.normal, g.flatNormal, cover * 0.8));
            g.ao = mix(g.ao, 1.0, cover * 0.4);
            if (an.y > 0.5 && !matIsFoliage(mat)) {
                vec2 wave = snowDrift(wp.xz, dist) * cover;
                g.normal = normalize(g.normal - vec3(wave.x, 0.0, wave.y));
            }
            // (what lies on a roof of copper is snow. It kept the copper's way of mirroring, and lay there like dark, polished metal)
            if (cover > 0.5) { g.material = MAT_SNOW; g.f0 = 0.02; }
        }
    }
#endif
    if (mat == MAT_SNOW && !ownRelief && g.flatNormal.y > 0.5) {
        vec2 wave = snowDrift(wp.xz, dist);
        g.normal = normalize(g.normal - vec3(wave.x, 0.0, wave.y));
    }
}

#if defined SHORE_ON && defined SURFACE_SHORE
// Where the surf runs up the land (see shore.glsl) the sand stays dark after it
void surfaceShore(inout GBufferData g, inout vec3 srgb, vec3 wp) {
    vec3 p = wp - cameraPosition;
    float fade = shoreFade(p.xz);
    if (fade <= 0.0 || g.skyLight < 0.5 || !surfNear()) return;
    // (how high the water stands hereabouts is asked first: most of the land lies above all of this, and need not know how far it is to the shore)
    float level = abs(shoreTexel(p.xz - g.flatNormal.xz * 0.3).b) - 1000.0;
    if (level < -900.0 || abs(wp.y - (level + 1.0)) > 2.5) return;
    float d = 0.5 - shoreDistance(p.xz - g.flatNormal.xz * 0.3);             // blocks inland
    if (d < -1.2 || d > 14.0) return;
    float size = surfSize(shorePage(p.xz, 0).g);
    if (size <= 0.0) return;
    float over = wp.y - (level + 1.0);                                    // above the top of the blocks that lie level with the water
    float wet = 0.0;
    if (g.flatNormal.y > 0.6) {
        if (abs(over) > 0.14) return;
        wet = surfWet(p.xz, d, frameTimeCounter) * fade;
    } else if (g.flatNormal.y > -0.3 && over < 1.6) {
        // rock and earth at the waterline: wet as high as the waves climb
        float climb = (0.12 + 0.75 * surfTall(size)) * (0.75 + 0.5 * noise2(vec2(wp.x + wp.z, 3.0) * 0.9)) - 0.1;
        Shore s = shoreAt(p.xz - g.flatNormal.xz * 0.3);
        vec3 share = swellShare();
        float most = 0.0;
        for (int k = 0; k < 3; k++) most = max(most, swellHere(s, k, share, dot(s.n, SWELL_DIR[k])));
        climb *= mix(0.25, 1.0, most);
        wet = fade * (1.0 - smoothstep(climb - 0.25, climb, over)) * (1.0 - smoothstep(0.5, 1.4, d)) * 0.9;
    }
    if (wet <= 0.0) return;
    float porous = 1.0 - smoothstep(0.25, 0.60, g.smoothness);
    float l = luminance(srgb);
    srgb = max(mix(vec3(l), srgb, 1.0 + 0.22 * wet * porous), vec3(0.0)) * mix(1.0, 0.76, wet * mix(0.3, 1.0, porous));
    g.smoothness = mix(g.smoothness, max(g.smoothness, 0.80), smoothstep(0.35, 1.0, wet));
    g.f0 = max(g.f0, 0.030 * wet);
    g.normal = normalize(mix(g.normal, g.flatNormal, 0.65 * wet));
}
#endif

#ifdef STAGE_FRAGMENT
// Terrain beyond the game's own chunks, from texture, tint and light to the G-buffer: the same steps in the same
// order as gbuffers_terrain, minus what no eye could make out at that distance (relief, normal maps)
void farSurface(vec3 texel, vec3 tint, vec3 n, vec2 light, float ao, vec3 wp, int mat, out vec4 o1, out vec4 o2, out vec4 o3) {
    vec3 srgb = surfaceFoliage(texel * tint, tint, wp, mat);
    float molten = -1.0;
    vec3 nl = n;
    if (mat == MAT_LAVA) srgb = surfaceLava(texel, n, wp, LAVA_SWELL_MAX * LAVA_WAVE_HEIGHT, molten, nl);
    GBufferData g;
    g.material = mat;
    g.shade = 0;
    g.flatNormal = n;
    g.normal = nl;
    g.blockLight = light.x;
    g.skyLight = light.y;
    g.ao = ao;
    float sun = 1.0;
    if (mat == MAT_LEAVES) {
        // Up close a crown is leaves over leaves, and most of them lie in the shade of others. Out here it is a heap of smooth boxes that all look at the sun, twice as bright as the
        // tree it stands for. Give it back its hollows: clumps of lit leaves over dark gaps, and every layer hangs over the one below
        float clump = noise2(wp.xz * 0.71 + wp.y * vec2(0.53, -0.41)) * 0.55 + noise2(wp.xz * 1.9 + wp.y * vec2(-1.1, 1.5) + 9.0) * 0.45;
        float lit = smoothstep(0.40, 0.68, clump + 0.16 * (fract(wp.y + n.y * 0.02) - 0.5));
        g.ao *= mix(0.28, 0.64, lit);
        sun = mix(0.03, 0.55, lit);
    } else if (mat >= MAT_PLANT && mat <= MAT_PLANT_UPPER) { g.ao *= 0.66; sun = 0.62; }        // (blades stand in each other's shade as well)
    sun *= smoothstep(0.66, 0.95, light.y);                                                     // (no shadow map reaches out here: under a crown, a ledge or a roof the game's own light tells)
    g.shade = int(clamp((1.0 - sun) * 3.0 + blueNoise(gl_FragCoord.xy).a, 0.0, 3.0));
    surfaceMaterial(g, srgb, molten, -1.0);
    surfaceWeather(g, srgb, tint, wp, 0.0, false);
    encodeGBuffer(g, srgb, o1, o2, o3);
}
#endif

#endif // ALV_SURFACE

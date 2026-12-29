#ifndef ALV_FOLIAGE
#define ALV_FOLIAGE

/*
    What grows, close up: the outlines of a twig with its leaves, a frond of needles, a spray of blossom, an ear of wheat.
    They are drawn by formula inside a small patch of geometry (program/gbuffers_grass.glsl), so they stay sharp at any
    distance and need no picture.

    x: across the patch, y: along it (0 where it hangs on, 1 its tip), both in lengths of the patch. px: size of a pixel in
    the same measure, seed: what makes one differ from the next.
    -> x: how much of the pixel it covers, y: brightness, z: a number of its own for every single leaf
*/

// One leaf. u: along it 0..1, v: across, both in its own lengths, slim: how narrow it is.  How much of the pixel it covers ...
float leafCover(float u, float v, float slim, float s) {
    float w = slim * pow(max(u, 0.0), 0.62) * max(1.0 - u, 0.0) * 2.55;
    return smoothstep(-s, s, w - abs(v)) * step(-0.02, u) * step(u, 1.02);
}
// ... and how bright it is there: it is folded along its rib, one half faces the light a little more than the other. The rib is pale, and so are the veins. (Asked only of
// the leaf that wins the pixel)
float leafShade(float u, float v, float s) {
    float a = abs(v), rib = 1.0 - smoothstep(0.008, 0.030 + s, a), vein = smoothstep(0.70, 0.98, abs(fract((u - a * 0.9) * 7.0) - 0.5) * 2.0) * (1.0 - smoothstep(0.02, 0.07, s));
    return (1.0 + 0.13 * smoothstep(-0.03 - s, 0.03 + s, v) - 0.07) * (1.0 + 0.30 * rib * (1.0 - smoothstep(0.03, 0.12, s))) * (1.0 + 0.10 * vein);
}

float leafHash(float a, float b, float c) { return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453); }

// A twig: leaves to the left and to the right of a thin stem, one at its end. None is as long as the next, none stands at the same angle
vec3 twigShape(float x, float y, float px, float seed, float slim) {
    const float FIRST = 0.06, STEP = 0.205;
    float side = x < 0.0 ? 0.0 : 1.0, ax = abs(x), off = FIRST + side * STEP * 0.5;
    vec3 best = vec3(smoothstep(-px, px, 0.010 - ax) * step(y, 0.80), 0.62, 0.5);
    float guess = (y - ax * 0.78 - off) / STEP;
    for (int k = 0; k < 2; k++) {
        float i = floor(guess) + float(k);
        if (i < 0.0 || i > 3.5) continue;
        float h = leafHash(i, side, seed), g = leafHash(i + 7.0, side, seed);
        float a = mix(0.72, 1.18, h) - 0.07 * i, l = mix(0.34, 0.50, g) * (1.0 - 0.05 * i), dy = y - off - i * STEP;
        vec2 q = vec2(ax * sin(a) + dy * cos(a), dy * sin(a) - ax * cos(a)) / l;
        float f = leafCover(q.x, q.y, slim, px / l);
        if (f > best.x) best = vec3(f, leafShade(q.x, q.y, px / l), h);
    }
    if (y > 0.59) {                                        // (the leaf at the end begins there)
        const float l = 0.40;
        float f = leafCover((y - 0.60) / l, x / l, slim, px / l);
        if (f > best.x) best = vec3(f, leafShade((y - 0.60) / l, x / l, px / l), leafHash(9.0, 1.0, seed));
    }
    return best;
}

// A frond of a fir: side shoots along a stem, each of them a comb of needles
vec3 frondShape(float x, float y, float px, float seed) {
    const float STEP = 0.118;
    float side = x < 0.0 ? 0.0 : 1.0, ax = abs(x), off = 0.03 + side * STEP * 0.5, open = 1.0 - smoothstep(0.0025, 0.0085, px);
    vec3 best = vec3(smoothstep(-px, px, 0.013 - ax) * step(y, 0.93), 0.50, 0.5);
    float guess = (y - ax * 0.95 - off) / STEP;
    for (int k = 0; k < 2; k++) {
        float i = floor(guess) + float(k);
        if (i < 0.0 || i > 7.5) continue;
        float h = leafHash(i, side, seed), a = mix(0.68, 0.92, h), l = 0.46 * (1.0 - 0.092 * i) * mix(0.80, 1.12, leafHash(i + 3.0, side, seed)), dy = y - off - i * STEP;
        vec2 q = vec2(ax * sin(a) + dy * cos(a), dy * sin(a) - ax * cos(a));
        // (needles stand close, eight or ten to a finger's breadth, and no two are of one length: the outline of a branchlet is a brush, not a comb)
        float ruffle = leafHash(floor((q.x - abs(q.y) * 0.85) * 78.0) + 40.0 * i, side + (q.y < 0.0 ? 2.0 : 0.0), seed + 5.0);
        float u = q.x / l, v = abs(q.y), w = 0.050 * mix(1.0, mix(0.62, 1.08, ruffle), open) * smoothstep(-0.02, 0.10, u) * (1.0 - 0.50 * u) * step(u, 1.0);
        // (needles slant forward; where they are finer than a pixel only their share of it is left)
        float comb = abs(fract((q.x - v * 0.85) * 78.0) - 0.5) * 2.0, needles = mix(0.70, (1.0 - smoothstep(0.52, 0.86, comb)), open);
        float c = smoothstep(-px, px, w - v) * max(needles, 1.0 - smoothstep(0.004, 0.010 + px, v));
        if (c > best.x) best = vec3(c, 0.86 + 0.34 * saturate(v / 0.036), h);
    }
    return best;
}

// Blossom: a handful of flowers of five petals, and a leaf or two between them
vec3 blossomShape(float x, float y, float px, float seed) {
    vec3 best = vec3(0.0);
    for (int k = 0; k < 6; k++) {
        float fk = float(k), h = leafHash(fk, 3.0, seed), g = leafHash(fk, 11.0, seed);
        vec2 c = vec2((h - 0.5) * 0.52, 0.16 + 0.135 * fk + (g - 0.5) * 0.08), d = vec2(x, y) - c;
        float R = mix(0.115, 0.175, leafHash(fk, 5.0, seed)), r = length(d) / R, a = atan(d.y, d.x) + h * 6.283;
        float rim = 0.66 + 0.34 * sqrt(abs(cos(a * 2.5))), cover = smoothstep(-px / R, px / R, rim - r);
        if (cover > best.x) best = vec3(cover, mix(0.74, 1.10, smoothstep(0.08, 0.55, r)) * (0.94 + 0.12 * abs(cos(a * 2.5))), h);
    }
    return best;
}

// An ear of wheat. y: 0 its foot .. 1 the tips of its beard, x: -1..1 across the patch
// -> x: cover, y: brightness, z: 1 a grain, 0 the beard
vec3 earShape(float x, float y, float px, float seed) {
    float ax = abs(x), side = x < 0.0 ? 0.0 : 0.5, open = 1.0 - smoothstep(0.10, 0.34, px);
    float t = y / 0.72, w = 0.46 * smoothstep(-0.03, 0.10, t) * (1.0 - smoothstep(0.55, 1.02, t) * 0.78);
    // two rows of grains that overlap like tiles
    float g = fract(t * 7.0 + side - ax * 1.1), body = smoothstep(-px, px, w * mix(1.0, 0.80 + 0.34 * sin(g * 3.1416), open) - ax) * step(t, 1.03);
    float shade = mix(0.93, mix(0.62, 1.22, smoothstep(0.02, 0.55, g)) * (1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.10, ax))), open);
    // the beard: long bristles that leave every grain and spread
    float fan = ax / max(0.22 + 0.78 * y, 0.2), hair = abs(fract(fan * 4.2 + leafHash(1.0, side, seed) * 0.6 + y * 0.35) - 0.5) * 2.0;
    float beard = mix(0.05, smoothstep(0.24 + px * 2.4, 0.04, hair), open) * smoothstep(0.10, 0.34, y) * smoothstep(1.02, 0.96 - 0.16 * fract(fan * 4.2), y) * step(fan, 0.98);
    return body > beard ? vec3(body, shade, 1.0) : vec3(beard, 1.12, 0.0);
}

// The frond of a fern: thirteen pairs of toothed leaflets that get shorter towards the tip.  x: -1..1 across the patch
vec3 fernShape(float x, float y, float px, float seed) {
    float side = x < 0.0 ? 0.0 : 1.0, ax = abs(x), N = 15.0, t = (y - ax * 0.055) * N + side * 0.5, i = floor(t), h = leafHash(i, side, seed), open = 1.0 - smoothstep(0.06, 0.20, px);
    float reach = smoothstep(0.02, 0.24, y) * pow(max(1.0 - y, 0.0), 0.72) * 1.12 * mix(0.86, 1.05, h), u = ax / max(reach, 1e-3), v = abs(fract(t) - 0.5) * 2.0;
    float tooth = 0.14 * abs(fract(ax * 11.0) - 0.5) * 2.0, w = (0.90 - tooth) * sqrt(max(1.0 - u, 0.0)) * smoothstep(-0.01, 0.05, u);
    float cover = mix(step(u, 1.0) * 0.72, smoothstep(-px * 2.0, px * 2.0, w - v), open), rib = smoothstep(-px, px, 0.028 - ax) * step(y, 0.97);
    return rib > cover ? vec3(rib, 0.66, h) : vec3(cover, (0.86 + 0.22 * v) * (fract(t) > 0.5 ? 1.06 : 0.94), h);
}

// Flowers, seen from the front or (tulip, allium, lily of the valley) from the side.  p: -1..1 both ways
// -> x: cover, y: brightness, z: 0 petal .. 1 heart of the flower, w: a number of its own for every petal
vec4 flowerShape(vec2 p, float px, int species, float seed) {
    float r = length(p), a = atan(p.y, p.x), s = px + 0.02, far_ = smoothstep(0.10, 0.45, px);
    if (species == 0) {
        // a poppy: four wide petals like crumpled silk, black where they meet
        float k = a + seed * 0.7, rim = 0.87 + 0.07 * cos(4.0 * k) + 0.030 * sin(11.0 * k + seed) + 0.018 * sin(23.0 * k), fold = 0.5 + 0.5 * sin(k * 31.0 + 5.0 * sin(k * 7.0));
        float over = abs(fract(k * 4.0 / TAU) - 0.5) * 2.0;
        return vec4(smoothstep(-s, s, rim - r), mix((0.80 + 0.22 * fold * r) * mix(0.80, 1.0, smoothstep(0.0, 0.22, 1.0 - over)) * mix(0.82, 1.08, r), 0.95, far_), 1.0 - smoothstep(0.17, 0.33, r + 0.03 * sin(k * 17.0)), floor(k * 4.0 / TAU));
    }
    if (species == 1) {
        // a cornflower: a ring of small trumpets, each with teeth, round a violet tuft
        const float N = 9.0;
        float k = a * N / TAU + seed, i = floor(k), f = (fract(k) - 0.5) * 2.0, rim = 0.80 + 0.16 * leafHash(mod(i + 90.0, N), 2.0, seed) - 0.13 * abs(fract((f + 1.0) * 1.5) - 0.5) * 2.0;
        float w = mix(0.24, 0.92, smoothstep(0.30, 0.80, r));
        float c = smoothstep(-s, s, rim - r) * smoothstep(-s * 2.0, s * 2.0, w - abs(f)), tuft_ = smoothstep(-s, s, 0.34 + 0.05 * sin(a * 21.0) - r);
        return vec4(max(mix(c, step(r, 0.88) * 0.75, far_), tuft_), 0.80 + 0.30 * r - 0.14 * abs(f), tuft_, leafHash(i, 4.0, seed));
    }
    if (species == 2) {
        // a dandelion: some hundred thin tongues, ring over ring
        float ring = floor(r * 4.0), k = a * (12.0 + ring * 5.0) / TAU + ring * 0.37 + seed, f = abs(fract(k) - 0.5) * 2.0, rim = 0.92 - 0.10 * f;
        return vec4(smoothstep(-s, s, rim - r), mix(mix(1.06, 0.72, f * f) * mix(0.84, 1.06, fract(r * 4.0)), 0.92, far_), 1.0 - smoothstep(0.10, 0.42, r), leafHash(floor(k), ring, seed));
    }
    if (species == 3) {
        // an oxeye daisy: white tongues round a yellow button
        const float N = 19.0;
        float k = a * N / TAU + seed, i = floor(k), f = (fract(k) - 0.5) * 2.0, h = leafHash(mod(i + 190.0, N), 6.0, seed), rim = mix(0.86, 0.98, h) - 0.10 * f * f;
        float c = smoothstep(-s, s, rim - r) * mix(smoothstep(-s * 3.0, s * 3.0, 0.86 - 0.30 * (1.0 - smoothstep(0.20, 0.50, r)) - abs(f)), 0.85, far_), heart = smoothstep(-s, s, 0.285 - r);
        return vec4(max(c, heart), mix(mix(0.90, 1.0, h) * (1.0 - 0.13 * f * f) * mix(0.84, 1.0, r), 0.80 + 0.30 * (1.0 - smoothstep(0.0, 0.28, r + 0.02 * sin(a * 13.0 + r * 60.0))), heart), heart, h);
    }
    if (species == 4 || species == 7) {
        // small and simple: four round petals (a bluet), five longer ones (an orchid)
        float N = species == 4 ? 4.0 : 5.0, k = a * N / TAU + seed, f = (fract(k) - 0.5) * 2.0, rim = mix(0.52, 0.94, sqrt(max(1.0 - f * f, 0.0))), heart = smoothstep(-s, s, (species == 4 ? 0.17 : 0.13) - r);
        return vec4(smoothstep(-s, s, rim - r), mix(0.84, 1.04, r) * (1.0 - 0.10 * f * f), heart, leafHash(floor(k), 8.0, seed));
    }
    if (species == 5) {
        // an allium: a ball of little stars
        vec2 q = p * 5.2 + seed, c = floor(q), f = fract(q) - 0.5;
        float star = length(f) - 0.26 - 0.16 * abs(cos(atan(f.y, f.x) * 3.0)), ball = smoothstep(-s, s, 0.93 + 0.05 * sin(a * 17.0) - r);
        return vec4(ball * mix(mix(0.55, 1.0, (1.0 - smoothstep(-0.06, 0.06, star))), 0.9, max(far_, (1.0 - smoothstep(0.2, 0.75, r)))), mix(mix(0.62, 1.08, (1.0 - smoothstep(-0.12, 0.12, star))), 0.90, far_), 0.0, leafHash(c.x, c.y, seed));
    }
    if (species == 6) {
        // a tulip, from the side: a cup of three petals, one before the other two
        float y = p.y * 0.5 + 0.5, w = 0.74 * pow(max(y, 0.0) * 1.35, 0.42) * (1.0 - 0.30 * smoothstep(0.55, 1.0, y)), front = w * 0.62 * (1.0 - 0.35 * smoothstep(0.45, 0.95, y));
        float top = 0.93 - 0.15 * abs(sin(p.x * 4.4)), cup = smoothstep(-s, s, w - abs(p.x)) * smoothstep(-s, s, top - y) * smoothstep(-s, s, y - 0.02);
        return vec4(cup, abs(p.x) < front && y < 0.90 ? 1.02 - 0.22 * sqr(p.x / max(front, 0.05)) : 0.74, 0.0, seed);
    }
    // lily of the valley: bells along a stem
    float side = floor(p.y * 3.0 + 3.0), up = fract(p.y * 3.0 + 3.0), x0 = (mod(side, 2.0) * 2.0 - 1.0) * 0.40;
    vec2 q = vec2((p.x - x0) / 0.42, (up - 0.45) * 0.95);
    float bell = smoothstep(-s, s, 0.62 + 0.18 * (1.0 - smoothstep(-0.4, 0.0, q.y)) - length(q * vec2(1.0, 1.25)));
    return vec4(max(bell, smoothstep(-s, s, 0.05 - abs(p.x))), 0.80 + 0.25 * up, bell > 0.5 ? 0.0 : 1.0, side);
}

// What colour a flower is (sRGB). own: that of its picture, for those that come in several
vec3 flowerColor(int species, vec4 f, vec3 own) {
    float h = fract(f.w * 0.37 + 0.13);
    if (species == 0) return mix(mix(vec3(0.80, 0.105, 0.045), vec3(0.86, 0.20, 0.055), h), vec3(0.060, 0.035, 0.050), f.z);
    if (species == 1) return mix(mix(vec3(0.200, 0.285, 0.800), vec3(0.300, 0.360, 0.880), h), vec3(0.270, 0.120, 0.420), f.z);
    if (species == 2) return mix(vec3(0.920, 0.725, 0.075), vec3(0.870, 0.560, 0.040), f.z);
    if (species == 3) return mix(vec3(0.850, 0.850, 0.810), vec3(0.850, 0.590, 0.090), f.z);
    if (species == 4) return mix(vec3(0.760, 0.800, 0.860), vec3(0.840, 0.700, 0.200), f.z);
    if (species == 5) return mix(vec3(0.560, 0.330, 0.700), vec3(0.690, 0.480, 0.790), h);
    if (species == 8) return mix(vec3(0.860, 0.880, 0.830), vec3(0.330, 0.480, 0.200), f.z);
    return mix(own, species == 7 ? vec3(0.160, 0.560, 0.780) : own, 0.5) * (species == 7 ? mix(vec3(1.0), vec3(1.3, 1.2, 0.6), f.z) : vec3(1.0));
}

#endif // ALV_FOLIAGE

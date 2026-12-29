#ifndef ALV_ENDSKY
#define ALV_ENDSKY

/*
    The sky of the End: a cosmos, all around and below as well.

      - seven great nebulae, each of other elements and in other colours, with the river of a billion suns behind them. They are real
        volumes of gas and dust, rendered once by tools/gen_endsky.py and looked up here
      - galaxies (tools/gen_galaxy.py lets them grow from the birth and death of their stars), seen from above, tilted, edge on, and
        hundreds of smudges; clusters, stars
      - a black hole that lights the islands. Every ray that comes near it is followed along its bent path (Schwarzschild, the radius of
        the horizon is the unit of length), so that the far side of the falling gas is lifted over its shadow all by itself
      - a world that was torn to pieces around its glowing heart: the islands are crumbs of it
      - a giant with its moons, the shells of dead stars, the web of a supernova, a comet, a pulsar, shooting stars
      - rocks that drift through the void below

    Every one of them has a place of its own: nothing stands in front of anything else. Needs common.glsl, noise.glsl.
*/
uniform sampler2D endNebulaTex;
uniform sampler2D endGalaxyTex;
uniform sampler2D endPlanetTex;
uniform float endFlashIntensity;                                // (since 1.21.9 the sky of the End flares up now and then)

const float NEB_PEAK = 3.0, GAL_PEAK = 4.0;

// (where the hole stands: HOLE_DIR in lib/common.glsl, which also turns the light there)
const float HOLE_D  = 27.0;                                     // how far away it is
const vec3  DISC_N  = vec3(0.44871, 0.78973, -0.41832);         // the disc: seen ten degrees from above its plane, and leaning
const float DISC_IN = 2.55, DISC_OUT = 10.8;

float gas3(vec3 p) {     // cheap 3D noise: slices of the 2D one, blended
    float i = floor(p.z), f = fract(p.z);
    f = f * f * (3.0 - 2.0 * f);
    return mix(noise2(p.xy + i * vec2(37.0, 17.0)), noise2(p.xy + (i + 1.0) * vec2(37.0, 17.0)), f);
}
float pixelRad() { return 2.0 * gbufferProjectionInverse[1][1] / viewHeight; }
// Where d lies on the plane of the sky around an object: in units of its size. up: which way its y axis points
vec2 skyPlane(vec3 d, vec3 dir, vec3 up, float size) {
    vec3 ex = normalize(cross(dir, up)), ey = cross(ex, dir);
    return vec2(dot(d, ex), dot(d, ey)) / (size * max(dot(d, dir), 0.05));
}

// ---- the gas ---------------------------------------------------------------------------------------------------
vec4 endNebula(vec3 d) {
    vec2 uv = vec2(atan(d.z, d.x) / TAU + 0.5, clamp(asin(clamp(d.y, -1.0, 1.0)) / PI + 0.5, 0.001, 0.999));
    vec4 t = textureLod(endNebulaTex, uv, 0.0);
    return vec4(t.rgb * t.rgb * NEB_PEAK, t.a);
}

// ---- stars ---------------------------------------------------------------------------------------------------
vec3 starHue(float h) {
    return h < 0.30 ? vec3(0.62, 0.76, 1.00) : (h < 0.62 ? vec3(1.00, 0.97, 0.92) : (h < 0.84 ? vec3(1.00, 0.82, 0.58) : vec3(1.00, 0.58, 0.40)));
}
// scale: cells per unit, density: share of them with a star, size: radius, boost: how bright the rare bright ones are
vec3 endStars(vec3 d, float scale, float density, float size, float seed, float boost) {
    vec3 cell = floor(d * scale);
    vec3 h = hash33(cell + seed);
    if (h.x > density) return vec3(0.0);
    vec3 h2 = hash33(cell + seed + 7.7);
    vec3 sp = normalize(cell + 0.25 + 0.5 * h2);
    float a = acos(clamp(dot(d, sp), -1.0, 1.0));
    float px = 0.7 * pixelRad();                                                   // (never thinner than the screen can show)
    float w = max(size, px);
    float m = pow(h.y, 9.0) * boost + 0.05;
    return starHue(h.z) * exp(-sqr(a / w)) * m * sqr(size / w) * (0.85 + 0.15 * sin(gTime * (1.0 + 3.0 * h.z) + h.x * 900.0));
}
// The few brightest ones, with a glow and the cross that a lens draws through them
vec3 endBeacons(vec3 d) {
    vec3 sum = vec3(0.0);
    const float S = 5.0;
    vec3 cell = floor(d * S);
    vec3 h = hash33(cell + 61.0);
    if (h.x < 0.20) {
        vec3 sp = normalize(cell + 0.3 + 0.4 * hash33(cell + 13.0));
        float c = dot(d, sp);
        if (c > 0.996) {
            vec3 ex = normalize(cross(sp, vec3(0.31, 0.95, 0.05))), ey = cross(ex, sp);
            vec2 q = vec2(dot(d, ex), dot(d, ey)) / mix(0.6, 1.35, h.y);
            float r = length(q);
            float core = exp(-sqr(r / 0.0016)) * 5.0 + 0.0000045 / (r * r + 0.0000035) * 0.35;
            float cross4 = exp(-abs(q.x) * 1500.0) * exp(-abs(q.y) * 95.0) + exp(-abs(q.y) * 1500.0) * exp(-abs(q.x) * 95.0);
            sum = starHue(h.z) * (core + cross4 * 0.9) * smoothstep(0.996, 0.9985, c);
        }
    }
    return sum;
}

// ---- galaxies -------------------------------------------------------------------------------------------------
// q: place in its disc (radii), kind: 0 grand spiral, 1 barred, foot: how many radii one pixel covers
vec4 galaxyAt(vec2 q, float kind, float foot) {
    if (max(abs(q.x), abs(q.y)) > 0.985) return vec4(0.0, 0.0, 0.0, 1.0);
    vec2 u = q / 1.04 * 0.5 + 0.5;
    float lod = clamp(log2(max(foot * 512.0, 1.0)), 0.0, 4.0), l0 = min(floor(lod), 3.0);
    vec4 s = vec4(0.0);
    for (int i = 0; i < 2; i++) {
        // (the smaller versions stand in a column next to the picture)
        float l = l0 + float(i), n = exp2(-l), y0 = l < 0.5 ? 0.0 : 1.0 - exp2(1.0 - l);
        vec2 p = l < 0.5 ? u : vec2(1.0, y0) + u * n;
        float w = i == 0 ? 1.0 - (lod - l0) : lod - l0;
        if (w > 0.0) s += textureLod(endGalaxyTex, vec2(p.x / 1.5, (p.y + kind) * 0.5), 0.0) * w;
    }
    return vec4(s.rgb * s.rgb * GAL_PEAK, s.a);
}
// dir: where it stands, up: where its long axis points, size: radius (radians), flat: how much it is tilted away. Goes into sky
void galaxy(inout vec3 sky, vec3 d, vec3 dir, vec3 up, float size, float flat_, float kind, float turn_, float shine) {
    float c = dot(d, dir);
    if (c < cos(min(size * 1.45, 1.5))) return;
    vec2 q = skyPlane(d, dir, up, size);
    q.x /= flat_;                                                                 // (the long axis runs along up)
    if (dot(q, q) > 1.0) return;
    float a = turn_ + gTime * (6.2831853 / 3600.0), ca = cos(a), sa = sin(a);                  // (it turns, far too slowly to see)
    vec4 g = galaxyAt(vec2(ca * q.x - sa * q.y, sa * q.x + ca * q.y), kind, pixelRad() / (size * sqrt(flat_)));
    sky = sky * g.a + g.rgb * shine;
}
// One that is seen exactly from the side: a needle of light, split by its own dust
void galaxyEdge(inout vec3 sky, vec3 d, vec3 dir, vec3 up, float size, float shine) {
    if (dot(d, dir) < cos(size * 1.3)) return;
    vec2 q = skyPlane(d, dir, up, size);
    float x = abs(q.y), y = q.x;                                                  // along it, across it
    if (x > 1.15) return;
    float n = noise2(q * vec2(46.0, 13.0) + 5.0) * 0.6 + noise2(q * vec2(95.0, 31.0) + 19.0) * 0.4, m = noise2(q.yx * vec2(90.0, 260.0) + 3.0);
    float warp = y - 0.016 * x * x * sign(q.y);
    float disc = exp(-abs(warp) / (0.013 + 0.020 * x)) * exp(-x * 3.0) * (1.0 - smoothstep(0.6, 1.12, x));
    float bulge = exp(-pow(length(vec2(q.y, y * 1.25)) * 15.0, 0.85));
    vec3 col = mix(vec3(1.0, 0.80, 0.54), vec3(0.52, 0.66, 1.15), smoothstep(0.08, 0.60, x)) * disc * (0.65 + 0.8 * m) * 1.5 + vec3(1.0, 0.80, 0.54) * bulge * 2.2;
    float lane = exp(-sqr((warp + 0.006 * (n - 0.5)) / (0.0075 + 0.006 * n))) * (1.0 - smoothstep(0.25, 0.95, x));
    col *= mix(vec3(1.0), vec3(0.20, 0.10, 0.055), lane * 0.92);
    sky = sky * (1.0 - 0.8 * lane * disc) + col * shine;
}
// the rest of the universe: hundreds of smudges too far away to make out
vec3 farGalaxies(vec3 d) {
    const float S = 11.0;
    vec3 cell = floor(d * S);
    vec3 h = hash33(cell + 211.0);
    if (h.x > 0.20) return vec3(0.0);
    vec3 h2 = hash33(cell + 97.0);
    vec3 sp = normalize(cell + 0.3 + 0.4 * h2);
    float c = dot(d, sp);
    if (c < 0.9985) return vec3(0.0);
    vec3 ex = normalize(cross(sp, h2 - 0.5)), ey = cross(ex, sp);
    vec2 q = vec2(dot(d, ex), dot(d, ey) / mix(0.22, 0.85, h.y)) / mix(0.0035, 0.0115, h.z * h.z);
    float r = length(q);
    return mix(vec3(1.0, 0.78, 0.55), vec3(0.60, 0.74, 1.0), smoothstep(0.2, 1.6, r) * h2.x) * (exp(-r * 1.8) * 0.34 + exp(-r * r * 12.0) * 0.45);
}

// ---- what is left of stars ------------------------------------------------------------------------------------------
// The shell a dying star has blown off: teal inside, where its light is still hard, then gold, then red, with rays of shadow
vec3 deadStar(vec3 d, vec3 dir, vec3 up, float size, float lobes, float seed) {
    if (dot(d, dir) < cos(size * 2.1)) return vec3(0.0);
    vec2 q = skyPlane(d, dir, up, size);
    float r = length(q), a = atan(q.y, q.x);
    if (r > 2.0) return vec3(0.0);
    vec2 e = q / max(r, 1e-3);
    float n = noise2(q * 4.5 + seed) * 0.55 + noise2(q * 11.0 + seed + 7.0) * 0.30 + noise2(q * 26.0 + seed + 3.0) * 0.15;
    float ray = noise2(e * 9.0 + r * 0.9 + seed) * 0.6 + noise2(e * 21.0 + r * 1.3 + seed + 5.0) * 0.4;
    float rr = r * mix(1.0, 0.62 + 0.90 * abs(e.y), lobes) + (n - 0.5) * 0.28;                  // (some are round, some have two wings)
    float shell = exp(-sqr((rr - 0.66) / 0.15)), inner = (1.0 - smoothstep(0.15, 0.75, rr)), outer = exp(-sqr((rr - 0.98) / 0.24));
    vec3 col = vec3(0.06, 0.62, 0.72) * inner * (0.30 + 0.7 * n) * 0.65 + mix(vec3(0.22, 0.85, 0.62), vec3(1.0, 0.62, 0.16), smoothstep(0.50, 0.76, rr)) * shell * (0.35 + 1.0 * ray);
    col += vec3(1.0, 0.16, 0.13) * outer * (0.15 + 1.2 * ray * ray) * 0.62 + vec3(0.36, 0.10, 0.42) * exp(-r * 2.2) * 0.12;
    col += vec3(0.70, 0.85, 1.0) * exp(-sqr(r * size / max(0.0016, pixelRad() * 0.8))) * 3.0;
    return col * (1.0 - smoothstep(1.2, 2.0, r));
}
// A star that blew up a thousand years ago: a ball of burning threads around a blue glow
vec3 supernova(vec3 d, vec3 dir, float size) {
    if (dot(d, dir) < cos(size * 1.6)) return vec3(0.0);
    vec2 q = skyPlane(d, dir, vec3(0.2, 1.0, 0.1), size);
    q.y *= 1.18;
    float r = length(q);
    if (r > 1.5) return vec3(0.0);
    vec2 w = vec2(noise2(q * 2.6 + 3.0), noise2(q * 2.6 + 19.0)) - 0.5;
    float z = sqrt(max(1.0 - r * r, 0.0));
    vec3 b = vec3(q + w * 0.5, z);                                                             // (two sides of the ball, one behind the other)
    float t1 = 1.0 - abs(2.0 * gas3(b * 5.2 + 5.0) - 1.0), t2 = 1.0 - abs(2.0 * gas3(vec3(b.xy, -z) * 6.1 + 23.0) - 1.0), t3 = 1.0 - abs(2.0 * gas3(b * 13.0 + 41.0) - 1.0);
    float web = pow(t1, 7.0) + pow(t2, 7.0) * 0.8 + pow(t3, 6.0) * 0.45 * t1;
    float rim = smoothstep(1.06 + w.x * 0.22, 0.80 + w.x * 0.22, r);
    vec3 hot = mix(vec3(1.0, 0.30, 0.10), vec3(0.98, 0.72, 0.30), (1.0 - smoothstep(0.35, 0.95, r))), green = vec3(0.20, 0.80, 0.62);
    vec3 col = mix(hot, green, smoothstep(0.55, 0.8, noise2(q * 3.0 + 51.0))) * web * rim * (0.65 + 0.6 * smoothstep(0.3, 1.0, r));
    col += vec3(0.28, 0.46, 1.0) * exp(-r * r * 3.2) * (0.35 + 0.65 * noise2(q * 7.0 + w * 3.0)) * 0.62;
    return col * 0.85 + vec3(0.75, 0.85, 1.0) * exp(-sqr(r * size / max(0.0013, pixelRad() * 0.7))) * 2.2;
}
// A dead star that spins like a lighthouse
vec3 pulsar(vec3 d, vec3 dir) {
    if (dot(d, dir) < 0.975) return vec3(0.0);
    vec2 q = skyPlane(d, dir, vec3(0.5, 1.0, 0.0), 1.0);
    float r = length(q), th = gTime * (6.2831853 * 1089.0 / 3600.0), px = max(0.0011, pixelRad() * 0.7);
    vec2 ax = normalize(vec2(sin(0.45 * sin(th)) + 0.35, cos(0.45 * sin(th))));                // (the beam sweeps round: seen from here it swings)
    float along = dot(q, ax), across = abs(dot(q, vec2(-ax.y, ax.x)));
    float near_ = 0.5 + 0.5 * cos(th), beam = exp(-across / (0.0012 + 0.030 * abs(along))) * exp(-abs(along) / 0.065);
    float flash = pow(near_, 14.0);
    float rings = exp(-sqr((length(vec2(dot(q, vec2(-ax.y, ax.x)) * 0.42, along)) - 0.020) / 0.0035)) + 0.6 * exp(-sqr((length(vec2(dot(q, vec2(-ax.y, ax.x)) * 0.42, along)) - 0.035) / 0.005));
    return vec3(0.55, 0.70, 1.0) * (exp(-sqr(r / px)) * (2.0 + 9.0 * flash) + beam * (0.10 + 0.55 * near_) + 0.000035 / (r * r + 0.00003) * (0.10 + 0.5 * flash)) + vec3(0.40, 0.46, 1.0) * rings * 0.14;
}
// tail: where its tails point (away from the light)
vec3 comet(vec3 d, vec3 dir) {
    if (dot(d, dir) < 0.90) return vec3(0.0);
    vec3 away = normalize(dir - HOLE_DIR * dot(dir, HOLE_DIR));
    vec3 ex = normalize(away - dir * dot(away, dir)), ey = cross(dir, ex);
    vec2 q = vec2(dot(d, ex), dot(d, ey)) / dot(d, dir);
    float x = q.x, r = length(q);
    vec3 col = vec3(0.62, 1.0, 0.86) * (0.000055 / (r * r + 0.000022)) * exp(-r * 42.0);
    if (x > -0.004) {
        float xx = max(x, 0.0);
        float yd = q.y - xx * xx * 0.85, wd = 0.0026 + 0.135 * xx;                              // dust: wide, pale gold, curved
        float streak = 0.72 + 0.56 * noise2(vec2(yd / wd * 5.0 + 9.0, xx * 7.0));
        col += vec3(1.0, 0.84, 0.62) * exp(-sqr(yd / wd)) * exp(-xx / 0.105) * 0.50 * streak * smoothstep(-0.004, 0.006, x);
        float yi = q.y + xx * 0.06, wi = 0.0017 + 0.030 * xx;                                    // ions: narrow, blue, dead straight, with knots that fly along
        float knot = 0.45 + 1.1 * noise2(vec2(xx * 60.0 - gTime * 0.55, yi / wi * 1.6 + 3.0));
        col += vec3(0.26, 0.52, 1.0) * exp(-sqr(yi / wi)) * exp(-xx / 0.17) * 0.62 * knot * smoothstep(-0.004, 0.006, x);
    }
    return col * smoothstep(0.90, 0.93, dot(d, dir));
}
// shooting stars: every few seconds one crosses some part of the sky
vec3 shooting(vec3 d) {
    vec3 sum = vec3(0.0);
    for (int k = 0; k < 3; k++) {
        float life = gTime / 2.9 + float(k) * 0.37, n = floor(life), f = fract(life) * 3.2;
        if (f > 1.0) continue;
        vec3 h = hash33(vec3(n, float(k) * 7.0, 3.0)), h2 = hash33(vec3(n, float(k) * 7.0, 19.0));
        vec3 a = normalize(h - 0.5), b = normalize(cross(a, h2 - 0.5));
        vec3 at = normalize(a + b * (f * 0.34));
        if (dot(d, at) < 0.97) continue;
        vec2 q = vec2(dot(d - at, normalize(b - at * dot(b, at))), dot(d, cross(a, b)));
        float w = max(0.0007, pixelRad() * 0.55);
        sum += mix(vec3(0.80, 0.90, 1.0), vec3(1.0, 0.80, 0.60), h2.z) * exp(-sqr(q.y / w)) * exp(min(q.x, 0.0) * 15.0) * step(q.x, w * 2.0) * sin(f * PI) * 1.1;
    }
    return sum;
}

// everything that is infinitely far away, for the eye (fine) or for mirrors and the light on things
vec3 endDeep(vec3 d, bool fine) {
    vec4 gas = endNebula(d);
    vec3 sky = vec3(0.0);
    if (fine) {
        sky += farGalaxies(d) * 0.70;
        sky += endStars(d, 62.0, 0.120, 0.0013, 5.0, 3.0);
        sky += endStars(d, 128.0, 0.190, 0.0010, 19.0, 1.7) * 0.80;
        sky += endStars(d, 236.0, 0.330, 0.0008, 43.0, 0.9) * 0.60;
        // two globular clusters: a hundred thousand suns in a ball
        float gc = acos(clamp(dot(d, vec3(-0.43301, 0.86603, 0.25000)), -1.0, 1.0)) / 0.046, gd = acos(clamp(dot(d, vec3(0.71985, -0.64279, -0.26200)), -1.0, 1.0)) / 0.034;
        gc = min(gc, gd);
        if (gc < 3.0) sky += (endStars(d, 420.0, saturate(1.25 / (1.0 + gc * gc * 3.0)), 0.0008, 71.0, 1.6) * 2.4 + vec3(1.0, 0.86, 0.62) * 0.16 * exp(-gc * gc * 2.2)) * (1.0 - smoothstep(2.0, 3.0, gc));
        // and a young one: seven blue sisters in the dust they light
        float y = acos(clamp(dot(d, vec3(0.03188, 0.40674, -0.91299)), -1.0, 1.0)) / 0.050;
        if (y < 2.2) {
            vec3 b = vec3(0.0);
            for (int i = 0; i < 7; i++) {
                vec3 h = hash33(vec3(float(i), 5.0, 77.0)); vec3 s = normalize(vec3(0.03188, 0.40674, -0.91299) + (h - 0.5) * 0.085);
                float a = acos(clamp(dot(d, s), -1.0, 1.0)), px = max(0.0012, pixelRad() * 0.7);
                b += vec3(0.50, 0.70, 1.0) * ((exp(-sqr(a / px)) * 2.6 + 0.0000030 / (a * a + 0.0000030)) * (0.5 + h.z) + 0.10 * exp(-a * 62.0) * (0.35 + 1.1 * noise2(d.xy * 70.0 + d.z * 50.0)));
            }
            sky += b * (1.0 - smoothstep(1.6, 2.2, y));
        }
    }
    // (thin gas lies in front of the galaxies, thick gas hides them)
    vec3 far_ = vec3(0.0);
    galaxy(far_, d, vec3(-0.49808, 0.58779, -0.63751), normalize(vec3(0.62, 0.66, 0.10)), 0.335, 0.60, 0.0, 0.9, 0.95);
    galaxy(far_, d, vec3(-0.31891, -0.84805, -0.42321), normalize(vec3(0.75, 0.20, -0.40)), 0.270, 0.46, 1.0, 2.0, 0.85);
    galaxyEdge(far_, d, vec3(0.30732, 0.10453, 0.94585), normalize(vec3(0.55, 0.72, 0.10)), 0.165, 0.80);
    if (fine) {
        galaxy(far_, d, vec3(-0.06534, 0.88295, 0.46490), normalize(vec3(0.9, 0.1, 0.3)), 0.070, 0.42, 1.0, 1.0, 0.62);
        galaxy(far_, d, vec3(-0.98650, 0.13917, -0.08631), normalize(vec3(0.1, 0.9, 0.5)), 0.040, 0.30, 0.0, 4.0, 0.60);
        galaxy(far_, d, vec3(0.55667, 0.50000, 0.66341), normalize(vec3(0.3, 0.5, -0.8)), 0.050, 0.85, 0.0, 2.2, 0.55);
        galaxy(far_, d, vec3(0.17354, -0.03490, -0.98421), normalize(vec3(0.8, 0.5, 0.0)), 0.052, 0.36, 1.0, 5.1, 0.60);
        galaxy(far_, d, vec3(-0.33455, 0.20791, -0.91916), normalize(vec3(0.5, 0.9, 0.0)), 0.034, 0.70, 0.0, 3.1, 0.55);
        galaxy(far_, d, vec3(-0.60402, -0.76604, 0.21985), normalize(vec3(0.4, -0.2, 0.9)), 0.072, 0.55, 0.0, 0.3, 0.60);
        galaxyEdge(far_, d, vec3(-0.81380, 0.34202, -0.46985), normalize(vec3(0.25, 0.95, 0.10)), 0.050, 0.55);
        // the remains of stars
        far_ += deadStar(d, vec3(0.26709, -0.40674, 0.87363), normalize(vec3(0.3, 1.0, 0.0)), 0.047, 0.0, 3.0) * 0.46;
        far_ += deadStar(d, vec3(-0.57886, 0.80902, -0.10207), normalize(vec3(0.7, 0.4, 0.5)), 0.026, 0.0, 21.0) * 0.50;
        far_ += deadStar(d, vec3(-0.94192, 0.08716, -0.32433), normalize(vec3(0.2, 0.9, -0.5)), 0.038, 1.0, 47.0) * 0.50;
    }
    sky = (sky + far_) * gas.a + gas.rgb;
    if (fine) {
        sky += endBeacons(d) * 0.60 * sqrt(gas.a);
        sky += supernova(d, vec3(-0.73400, 0.15643, 0.66089), 0.085) * 0.44 * mix(gas.a, 1.0, 0.75);
        sky += pulsar(d, vec3(-0.06959, 0.06976, -0.99513)) * 0.55;
        sky += comet(d, vec3(-0.67596, 0.69466, -0.24603)) * 0.62;
        sky += shooting(d) * 0.8;
    }
    return sky;
}

// ---- the black hole ------------------------------------------------------------------------------------------------
// What the disc sends out at p (in its plane), seen along v. rgb: light, a: how much it hides
vec4 discGas(vec3 p, vec3 v) {
    float rho = length(p);
    if (rho < DISC_IN || rho > DISC_OUT) return vec4(0.0);
    vec3 e1 = normalize(cross(DISC_N, vec3(0.3, 0.1, 1.0))), e2 = cross(DISC_N, e1);
    float phi = atan(dot(p, e2), dot(p, e1));
    // The inner lanes race ahead of the outer ones. Left alone they would wind every pattern up into grooves like those of a
    // record: so two patterns take turns, each is let go before it is wound up, and the other one fades in
    const float PERIOD = 45.0;       // (whole rounds in an hour, after which the clock begins again)
    float speed = 1.9 / (rho * sqrt(rho)), life = gTime / PERIOD, n = 0.0, w2 = 0.0;
    for (int k = 0; k < 2; k++) {
        float f = life + 0.5 * float(k), age = fract(f), w = 1.0 - abs(2.0 * age - 1.0), seed = floor(f) * 5.3 + float(k) * 31.0;
        float a = phi - speed * (age - 0.5) * PERIOD + (rho - 6.0) * 0.10;
        vec3 q = vec3(vec2(cos(a), sin(a)) * 2.6 + seed, log(rho) * 7.5);
        // (long streaks along the orbit, torn by eddies that get finer inwards)
        float s = gas3(q) - 0.5;
        q.xy += s * 0.9;
        float m = s * 0.55 + (gas3(q * vec3(2.3, 2.3, 2.9) + 11.0) - 0.5) * 0.42 + (gas3(q * vec3(5.1, 5.1, 8.3) + 5.0) - 0.5) * 0.34 + (gas3(q * vec3(10.0, 10.0, 18.0) + 3.0) - 0.5) * 0.24;
        n += m * w; w2 += w * w;
    }
    n = n / sqrt(max(w2, 0.25)) + 0.5;
    float x = (rho - DISC_IN) / (DISC_OUT - DISC_IN);
    // (solid near the hole; further out it tears into streaks, and those get lost in the dark)
    float body = smoothstep(0.0, 0.035, x) * exp(-x * x * 2.6) * (1.0 - smoothstep(0.62, 1.0, x));
    float dens = saturate((n - 0.5) * 2.2 + body * 0.80) * smoothstep(0.0, 0.30, body);
    // white hot inside, then gold, then embers, and a last breath of rose
    float heat = pow(DISC_IN / rho, 1.9);
    vec3 col = mix(vec3(0.60, 0.060, 0.120), vec3(1.0, 0.34, 0.085), smoothstep(0.07, 0.24, heat));
    col = mix(col, vec3(1.0, 0.70, 0.36), smoothstep(0.22, 0.52, heat));
    col = mix(col, vec3(1.0, 0.93, 0.86), smoothstep(0.50, 0.98, heat));
    // what rushes towards us is brighter and bluer, what flees from us fades to red
    float beta = min(0.70 / sqrt(max(rho - 1.0, 0.5)), 0.55);
    float shift = 1.0 / (1.0 + beta * dot(cross(DISC_N, p / rho), v));
    float boost = pow(shift, 2.1);
    col = mix(col * vec3(1.0, 0.80, 0.66), mix(col, vec3(0.90, 0.95, 1.0) * maxOf(col), 0.35 * saturate(shift - 1.0)), smoothstep(0.72, 1.1, shift));
    float shine = (0.10 + 12.0 * heat * heat) * (0.30 + 1.4 * dens);
    return vec4(col * shine * boost * smoothstep(0.0, 0.22, dens) * (1.0 + 1.2 * endFlashIntensity), min(dens * 1.5, 1.0) * mix(0.98, 0.55, x));
}

// rd is bent on its way. light: what the disc adds, through: how much of the deep sky is still seen; returns false if the hole swallows the ray
bool throughHole(inout vec3 rd, float dither, out vec3 light, out float through) {
    light = vec3(0.0); through = 1.0;
    const float R = 15.0;
    float c = dot(rd, HOLE_DIR);
    float b2 = HOLE_D * HOLE_D * (1.0 - c * c);
    if (c < 0.0 || b2 > R * R) return true;
    vec3 x = -HOLE_DIR * HOLE_D + rd * (HOLE_D * c - sqrt(R * R - b2)), v = rd;
    vec3 am = cross(x, v); float h2 = dot(am, am);
    float side = dot(x, DISC_N), glow = 0.0, jet = 0.0;
    // (a ray that just misses the hole goes round it before it leaves. What has not left after this many steps never will)
    for (int i = 0; ; i++) {
        float r2 = dot(x, x), r = i < 128 ? sqrt(r2) : 0.0;
        if (r < 1.02) { light += (vec3(1.0, 0.55, 0.22) * glow + vec3(0.36, 0.46, 1.0) * jet) * through; return false; }
        if (r > R + 0.05 && dot(x, v) > 0.0) break;
        float dt = max(0.035, (r - 0.85) * 0.135) * (i == 0 ? 0.25 + 0.75 * dither : 1.0);
        // (the pull fades out towards the edge of the region that is followed: a step there would cut everything behind it in two)
        v += x * (-1.5 * h2 / (r2 * r2 * r)) * dt * smoothstep(R, R * 0.55, r);
        vec3 x1 = x + v * dt;
        float s1 = dot(x1, DISC_N);
        // the hot haze over the disc, and the two jets that leave along its axis
        glow += exp(-abs(s1) / (0.05 + 0.045 * r) - 0.62 * max(r - DISC_IN, 0.0)) * smoothstep(DISC_IN - 0.9, DISC_IN + 0.2, r) * dt * 0.50;
        // (the steps are much longer than a jet is wide: so the brightness of its whole profile along the step, not a sample of it)
        vec3 w0 = x - DISC_N * side, dw = (x1 - x) - DISC_N * (s1 - side);
        float L2 = max(dot(dw, dw), 1e-6), tm = -dot(w0, dw) / L2, up = abs(mix(side, s1, clamp(tm, 0.0, 1.0))), wide = 0.13 + 0.050 * up;
        float k = sqrt(L2) / wide, off2 = dot(w0 + dw * tm, w0 + dw * tm);
        jet += exp(-off2 / (wide * wide)) * (tanh(1.2 * k * (1.0 - tm)) + tanh(1.2 * k * tm)) * 0.886 / k * dt
             * smoothstep(1.0, 2.8, up) * exp(-up * 0.22) * (0.50 + 1.0 * noise2(vec2(up * 1.1 - gTime * 0.35, s1 > 0.0 ? 3.0 : 9.0))) * 0.34;
        if (side * s1 < 0.0) {
            vec4 g = discGas(mix(x, x1, side / (side - s1)), normalize(v));
            light += (g.rgb + vec3(0.36, 0.46, 1.0) * jet) * through; jet = 0.0;
            through *= 1.0 - g.a;
            if (through < 0.01) { through = 0.0; break; }
        }
        side = s1; x = x1;
    }
    light += vec3(1.0, 0.55, 0.22) * glow + vec3(0.36, 0.46, 1.0) * jet * through;
    rd = normalize(v);
    return true;
}

// ---- worlds ------------------------------------------------------------------------------------------------------------
const vec3  GIANT_DIR = vec3(0.38458, 0.32557, -0.86377), BROKEN_DIR = vec3(0.23653, 0.58779, 0.77367);
const float GIANT_R = 0.098, BROKEN_R = 0.082;                    // how large they look (radians)
const vec3  GIANT_AXIS = vec3(0.3420, 0.9063, -0.2486);

// a ball with a skin. s: the point in front of it (x, y on the sky, in radii), returns how much it covers
float ball(vec3 rd, vec3 dir, float size, out vec3 n, out float rim) {
    float D = 1.0 / sin(size), c = dot(rd, dir), b2 = D * D * (1.0 - c * c), b = sqrt(b2), px = D * pixelRad() * 0.6;
    vec3 o = -dir * D;
    n = normalize(o + rd * (D * c - sqrt(max(1.0 - b2, 0.0))));
    rim = b;
    return c < 0.0 ? 0.0 : 1.0 - smoothstep(1.0 - px, 1.0 + px, b);
}
// The giant: a banded world of cloud (tools/gen_planet.py) with storms, air, polar lights, lightning in its night, and two moons
void giant(inout vec3 sky, vec3 rd, bool fine) {
    if (dot(rd, GIANT_DIR) < cos(GIANT_R * 2.9)) return;
    vec3 n; float b, cover = ball(rd, GIANT_DIR, GIANT_R, n, b);
    float day = dot(n, HOLE_DIR);
    if (fine) {
        for (int i = 0; i < 2; i++) {
            vec3 at = normalize(GIANT_DIR + (i == 0 ? vec3(-0.170, 0.030, -0.060) : vec3(0.150, -0.060, 0.075))), m; float mb;
            float mc = ball(rd, at, i == 0 ? 0.0135 : 0.0085, m, mb);
            if (mc > 0.0) {
                float cr = gas3(m * 4.0 + float(i) * 9.0) * 0.6 + gas3(m * 9.0 + 3.0) * 0.4;
                sky = mix(sky, mix(vec3(0.46, 0.42, 0.40), vec3(0.42, 0.50, 0.62), float(i)) * (0.45 + 0.9 * cr) * (vec3(1.0, 0.80, 0.60) * max(dot(m, HOLE_DIR), 0.0) * 0.85 + vec3(0.012, 0.010, 0.024)), mc);
            }
        }
    }
    // (the air shines through at the edge)
    vec3 haze = mix(vec3(1.0, 0.36, 0.22), vec3(0.40, 0.50, 1.0), smoothstep(-0.10, 0.12, day)) * exp(-max(b - 1.0, 0.0) / 0.016) * smoothstep(-0.30, 0.35, day);
    sky += haze * 0.55 * (1.0 - cover);
    if (cover <= 0.0) return;
    vec3 ax = normalize(cross(GIANT_AXIS, vec3(1.0, 0.0, 0.0))), ay = cross(GIANT_AXIS, ax), m = vec3(dot(n, ax), dot(n, GIANT_AXIS), dot(n, ay));
    vec2 uv = vec2(atan(m.z, m.x) / TAU + gTime * (2.0 / 3600.0) + 0.115, asin(clamp(m.y, -1.0, 1.0)) / PI + 0.5);
    vec4 tex = textureLod(endPlanetTex, uv, 0.0);
    if (fine) for (int i = 0; i < 3; i++) tex = mix(tex, textureLod(endPlanetTex, uv + vec2(i == 0 ? 0.0011 : -0.0011, i == 1 ? 0.0018 : -0.0018), 0.0), 1.0 / float(i + 2));
    vec3 paint = srgbToLinear(tex.rgb);
    float ndv = max(-dot(n, rd), 0.0), sun = smoothstep(-0.10, 0.16, day) * (max(day, 0.0) * 0.92 + 0.04);
    vec3 col = paint * mix(vec3(1.0, 0.42, 0.20), vec3(1.0, 0.86, 0.68), smoothstep(0.0, 0.34, day)) * sun * 1.5;
    col = mix(col, vec3(0.34, 0.40, 0.95) * (smoothstep(-0.16, 0.45, day) * 0.58 + 0.006), pow(1.0 - ndv, 2.6) * 0.70);
    float night = (1.0 - smoothstep(-0.16, 0.10, day)), pole = acos(clamp(abs(m.y), 0.0, 1.0));
    col += paint * vec3(0.020, 0.015, 0.042);
    col += mix(vec3(0.10, 0.95, 0.62), vec3(0.62, 0.20, 1.0), smoothstep(0.28, 0.44, pole)) * exp(-sqr((pole - 0.33) / 0.060)) * (0.35 + 1.0 * gas3(vec3(uv.x * 90.0, pole * 3.0, gTime * 0.12))) * night * 0.16;
    if (fine && night > 0.0) {
        vec2 g = uv * vec2(30.0, 16.0); vec3 h = hash33(vec3(floor(g), floor(gTime * 0.9)));
        if (h.x < 0.07) { vec2 q = fract(g) - (0.25 + 0.5 * h.yz); float f = fract(gTime * 0.9); col += vec3(0.62, 0.70, 1.0) * exp(-dot(q, q) * 50.0) * (exp(-f * 9.0) + 0.7 * exp(-abs(f - 0.28) * 26.0)) * night * (0.8 + 4.0 * endFlashIntensity); }
    }
    sky = mix(sky, col, cover);
}

// The broken world. Twenty shards, cut along straight cracks and pushed apart, float around what was its heart. Every shard is a piece of the
// ball: what lies nearer to its own seed than to any other - so a ray meets it between a few planes and a sphere
void brokenWorld(inout vec3 sky, vec3 rd, bool fine) {
    float c = dot(rd, BROKEN_DIR);
    if (c < cos(BROKEN_R * 3.0)) return;
    float D = 1.0 / sin(BROKEN_R);
    // the frame of the world: it sways, slowly, with its wound towards us
    float a = 0.55 + 0.45 * sin(gTime * (6.2831853 * 12.0 / 3600.0)); vec3 ez = -BROKEN_DIR, ex = normalize(cross(vec3(0.15, 1.0, 0.1), ez)), ey = cross(ez, ex);
    vec3 fx = ex * cos(a) + ez * sin(a), fz = -ex * sin(a) + ez * cos(a);
    mat3 M = mat3(fx, ey, fz);                                                     // world -> its own frame: v * M
    vec3 o = (-BROKEN_DIR * D) * M, v = rd * M, L = HOLE_DIR * M;
    float b2 = dot(o, o) - sqr(dot(o, v));
    // the glow of the heart, through the gaps
    sky += vec3(1.0, 0.34, 0.08) * (0.050 / (0.10 + b2 * 1.9)) * (1.0 - smoothstep(2.6, 5.8, b2)) * 0.55;
    const int N = 20;
    vec3 seed[N]; float push[N];
    for (int i = 0; i < N; i++) {
        float y = 1.0 - 2.0 * (float(i) + 0.5) / float(N), p = float(i) * 2.39996; vec3 h = hash33(vec3(float(i), 3.0, 9.0)) - 0.5;
        seed[i] = normalize(vec3(sqrt(1.0 - y * y) * cos(p), y, sqrt(1.0 - y * y) * sin(p)) + h * 1.15) * (0.66 + 0.55 * h.x);
        // (blown open on one side: there the shards are already far out)
        push[i] = 0.055 + 0.95 * pow(smoothstep(-0.25, 1.0, dot(normalize(seed[i]), normalize(vec3(0.80, 0.45, 0.28)))), 2.2) * (0.7 + 0.9 * (h.z + 0.5)) + 0.05 * (h.y + 0.5) + 0.012 * sin(gTime * 0.23 + float(i) * 1.7);
    }
    float best = 1e9; vec3 bn = vec3(0.0), bp = vec3(0.0); bool crust = false;
    // the heart
    { float B = dot(o, v), C = dot(o, o) - 0.1369, d = B * B - C; if (d > 0.0) { best = -B - sqrt(d); bp = o + v * best; bn = bp / 0.37; } }
    bool heart = best < 1e8;
    for (int i = 0; i < N; i++) {
        vec3 oi = o - seed[i] * push[i];
        float B = dot(oi, v), C = dot(oi, oi) - 1.0, d = B * B - C;
        if (d <= 0.0) continue;
        float t0 = -B - sqrt(d), t1 = -B + sqrt(d); vec3 n0 = oi + v * t0; bool skin = true;
        for (int j = 0; j < N; j++) {
            if (j == i) continue;
            vec3 pn = seed[j] - seed[i]; float k = 0.5 * (dot(seed[j], seed[j]) - dot(seed[i], seed[i])) - 0.009, den = dot(pn, v), num = k - dot(pn, oi);
            if (abs(den) < 1e-5) { if (num < 0.0) { t1 = -1.0; break; } continue; }
            float t = num / den;
            if (den > 0.0) t1 = min(t1, t); else if (t > t0) { t0 = t; n0 = normalize(pn); skin = false; }
            if (t0 > t1) break;
        }
        if (t0 < t1 && t0 < best && t1 > 0.0) { best = t0; bn = skin ? normalize(n0) : n0; bp = oi + v * t0; crust = skin; heart = false; }
    }
    if (best > 1e8) return;
    float r = length(bp), lit; vec3 col;
    if (heart) {
        float n = gas3(bp * 9.0 + gTime * 0.05) * 0.6 + gas3(bp * 21.0 - gTime * 0.04) * 0.4;
        col = mix(vec3(0.95, 0.16, 0.02), vec3(1.0, 0.72, 0.26), smoothstep(0.30, 0.66, n)) * (1.6 + 1.4 * smoothstep(0.45, 0.75, n));
    } else {
        vec3 w = vec3(gas3(bp * 5.0), gas3(bp * 5.0 + 17.0), gas3(bp * 5.0 + 41.0)) - 0.5;
        if (crust) {
            // pale stone with violet groves and dark seas of basalt: what the islands are made of
            float land = gas3(bp * 2.6 + w * 0.8 + 3.0) * 0.55 + gas3(bp * 6.5 + 9.0) * 0.30 + gas3(bp * 15.0 + 2.0) * 0.15, fineN = gas3(bp * 23.0 + 5.0) * 0.6 + gas3(bp * 51.0 + 7.0) * 0.4;
            col = mix(vec3(0.16, 0.12, 0.20), vec3(0.80, 0.75, 0.53), smoothstep(0.42, 0.50, land)) * (0.50 + 1.0 * fineN);
            col = mix(col, vec3(0.36, 0.15, 0.46), smoothstep(0.58, 0.72, gas3(bp * 4.1 + 31.0)) * 0.75);
            bn = normalize(bn + w * 0.9);
            lit = 1.0;
        } else {
            // a fresh wound: rock in layers, the deeper the hotter
            float lay = 0.5 + 0.5 * sin(r * 46.0 + w.x * 9.0);
            col = mix(vec3(0.15, 0.10, 0.10), vec3(0.30, 0.21, 0.18), lay) * (0.7 + 0.8 * gas3(bp * 13.0));
            bn = normalize(bn + w * 1.3);
            lit = 1.0;
        }
        float l = max(dot(bn, L), 0.0), core = max(dot(bn, -normalize(bp)), 0.0) / (0.35 + 1.6 * r * r);
        col *= vec3(1.0, 0.80, 0.58) * l * 1.25 + vec3(0.016, 0.013, 0.034) + vec3(1.0, 0.36, 0.09) * core * 0.75;
        if (!crust) {
            float heat = (1.0 - smoothstep(0.28, 0.86, r + w.y * 0.30)), vein = smoothstep(0.72, 0.93, 1.0 - abs(2.0 * gas3(bp * 7.0 + 51.0) - 1.0));
            col += mix(vec3(0.75, 0.06, 0.01), vec3(1.0, 0.50, 0.12), heat) * (heat * heat * 1.5 + vein * (1.0 - smoothstep(0.5, 1.05, r)) * 0.65);
        }
    }
    sky = mix(sky, col, 1.0);
    // crumbs
}

// ---- the rocks below -------------------------------------------------------------------------------------------------
// They drift in shoals, in a layer under the islands. Each square of it holds at most one
bool boulders(vec3 rd, vec3 amb, out vec3 col, out float far_) {
    const float CELL = 34.0, THICK = 34.0, LEVEL = -58.0;
    col = vec3(0.0); far_ = 0.0;
    float down = -rd.y;
    if (down < 0.03) return false;
    float H = cameraPosition.y - LEVEL;
    float t0 = max((H - THICK) / down, 2.0), t1 = min((H + THICK) / down, 900.0);
    if (t1 <= t0) return false;
    vec3 drift = vec3(0.55, 0.0, 0.20), rounds = hourly(drift, CELL);       // (whole squares in an hour, and the same rocks again)
    vec2 base = eyePlace().xz + drift.xz * mod(gTime, 3600.0);
    vec2 dir = rd.xz, pos = (base + dir * t0) / CELL, cell = floor(pos);
    vec2 inv = 1.0 / (abs(dir) + 1e-5), stp = vec2(dir.x < 0.0 ? -1.0 : 1.0, dir.y < 0.0 ? -1.0 : 1.0);
    vec2 side = (stp * (cell - pos) + stp * 0.5 + 0.5) * inv * CELL + t0;
    for (int i = 0; i < 32; i++) {
        vec2 one = mod(cell, rounds.xz);
        vec3 h = hash33(vec3(one, 17.0));
        if (h.x < 0.95 * smoothstep(0.48, 0.68, noise2(one * 0.17 + 5.0))) {
            vec3 h2 = hash33(vec3(one, 91.0));
            float r = mix(0.8, 11.0, pow(h.y, 4.0));
            vec3 ctr = vec3((cell.x + 0.5 + (h2.x - 0.5) * 0.45) * CELL - base.x, (h2.z - 0.5) * (THICK * 1.7 - r) - H, (cell.y + 0.5 + (h2.y - 0.5) * 0.45) * CELL - base.y);
            // a lump, not a ball: squeezed along two axes of its own, turning slowly
            vec3 a1 = normalize(h - 0.5 + 1e-3), a2 = normalize(cross(a1, h2 - 0.5 + 1e-3));
            float spin = gTime * (6.2831853 / 3600.0) * floor(17.0 + 57.0 * h.z) + h2.x * 6.0; a2 = a2 * cos(spin) + cross(a1, a2) * sin(spin);
            vec3 o = -ctr; float k1 = 0.35 + 0.9 * h2.y, k2 = 0.15 + 0.6 * h2.x;
            vec3 rs = rd + a1 * dot(rd, a1) * k1 + a2 * dot(rd, a2) * k2, os = o + a1 * dot(o, a1) * k1 + a2 * dot(o, a2) * k2;
            float A = dot(rs, rs), B = dot(rs, os), C = dot(os, os) - r * r, D = B * B - A * C;
            if (D > 0.0) {
                float t = (-B - sqrt(D)) / A;
                if (t > 1.0) {
                    vec3 q = os + rs * t, n = q / r;
                    n = normalize(n + a1 * dot(n, a1) * k1 + a2 * dot(n, a2) * k2);
                    vec3 g = vec3(dot(q, a1), dot(q, a2), dot(q, cross(a1, a2))) / r * 2.2 + h * 40.0;
                    vec3 b = vec3(gas3(g), gas3(g + 19.0), gas3(g + 41.0)) * 0.62 + vec3(gas3(g * 3.1), gas3(g * 3.1 + 7.0), gas3(g * 3.1 + 29.0)) * 0.38 - 0.5;
                    float crack = (1.0 - smoothstep(0.0, 0.10, abs(b.y))) * 0.45;
                    n = normalize(n + b * 2.6);
                    vec3 stone = mix(vec3(0.20, 0.17, 0.23), vec3(0.62, 0.58, 0.46), h.z * h.z) * (0.62 + 1.1 * (b.x + 0.5)) * (1.0 - crack);
                    col = stone * (vec3(1.0, 0.68, 0.37) * (max(dot(n, HOLE_DIR), 0.0) * 1.9) + amb * (0.45 + 0.22 * n.y));
                    col += vec3(1.0, 0.80, 0.55) * pow(max(dot(reflect(rd, n), HOLE_DIR), 0.0), 26.0) * 0.30;
                    far_ = t;
                    return true;
                }
            }
        }
        float m = min(side.x, side.y);
        if (m > t1) break;
        if (side.x <= m) { side.x += inv.x * CELL; cell.x += stp.x; } else { side.y += inv.y * CELL; cell.y += stp.y; }
    }
    return false;
}

// ---- all of it ---------------------------------------------------------------------------------------------------------
// fine: for the eye. Otherwise: for mirrors and for the light that the sky sheds on things
vec3 endSky(vec3 rd, float dither, bool fine) {
    vec3 light; float through; vec3 bent = rd;
    bool out_ = throughHole(bent, dither, light, through);
    vec3 sky = light;
    if (out_ && through > 0.0) sky += endDeep(bent, fine) * through;
    giant(sky, rd, fine);
    brokenWorld(sky, rd, fine);
    if (fine) {
        vec3 rock; float tr;
        if (boulders(rd, vec3(0.085, 0.060, 0.150), rock, tr)) {
            float fade = 1.0 - smoothstep(380.0, 860.0, tr);
            sky = mix(sky, mix(rock, sky, 0.50 * smoothstep(80.0, 700.0, tr)), fade);
        }
    }
    return sky;
}

#endif // ALV_ENDSKY

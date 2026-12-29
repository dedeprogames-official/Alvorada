#ifndef ALV_WATER
#define ALV_WATER

/*
    Water.

    The surface is an FFT ocean (Tessendorf spectrum) baked into a time-looping 3D texture and
    re-used as four cascades of different size. Deep water dispersion is scale invariant if time is
    scaled with the square root of the size, so every cascade moves with physically correct speed.
    The same texture carries a caustic irradiance pattern that was produced by tracing refracted rays
    through that very surface.

    The volume follows Beer-Lambert with the absorption spectrum of real sea water: red dies within a
    few metres, green next, blue last - which is where the turquoise shallows and the deep blue come from.
*/
#include "/lib/generated.glsl"
#include "/lib/noise.glsl"

#ifndef VOXY_PATCH
uniform sampler3D waterTex;
uniform float stillNight;       // 1 by night, when the wind has gone down .. 0 by day (custom uniform: the far terrain needs it too)
uniform float nearSea;          // 1 over oceans, beaches and rivers .. 0 inland (custom uniform, smoothed)
#define waterTap(p) textureLod(waterTex, p, 0.0)
#else
// (see noise.glsl: filtered by hand)
vec4 waterTap(vec3 uvw) {
    vec3 x = uvw * vec3(128.0, 128.0, 64.0) - 0.5;
    ivec3 i = ivec3(floor(x));
    vec3 f = x - vec3(i);
    const ivec3 M = ivec3(127, 127, 63);
    vec4 s = vec4(0.0);
    for (int k = 0; k < 8; k++) {
        ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2);
        vec3 w = mix(1.0 - f, f, vec3(o));
        s += texelFetch(waterTex, (i + o) & M, 0) * (w.x * w.y * w.z);
    }
    return s;
}
#endif

// Three waters: the clear blue sea; lakes and ponds, teal like those the mountains keep; and swamps, stained a dark olive
// green by everything that rots in them. (absorption and scattering per metre)
// (a coast is not the open ocean: what the rivers and the surf stir up keeps the floor to the first few metres, and further
// out the sea is a body of blue that mirrors the sky. Lakes keep their glass)
// Which of them it is, the biome says, and the biome knows nothing of water: a river as wide as a harbour that somebody dug through a jungle was a pond to it, still and
// dark. Where there is a chart of the coast (shore.glsl) the water is judged by its own size as well. gBroad: 0 a pond, a stream, a lake in a park .. 1 a great river, a bay
float gBroad = 0.0;
#define SEA_HERE max(nearSea, gBroad)
const vec3 SEA_ABSORB    = vec3(0.400, 0.108, 0.078) / WATER_CLARITY;
const vec3 SEA_SCATTER   = vec3(0.0070, 0.0190, 0.0290) / WATER_CLARITY;
const vec3 LAKE_ABSORB   = vec3(0.430, 0.172, 0.190) / WATER_CLARITY;
const vec3 LAKE_SCATTER  = vec3(0.0037, 0.0098, 0.0102) / WATER_CLARITY;   // (deep lake water is dark: it is the mirror that shows)
const vec3 MURK_ABSORB   = vec3(0.460, 0.215, 0.250) / WATER_CLARITY;
const vec3 MURK_SCATTER  = vec3(0.0060, 0.0125, 0.0105) / WATER_CLARITY;
#define WATER_SCATTER (mix(mix(LAKE_SCATTER, MURK_SCATTER, inSwamp), SEA_SCATTER, SEA_HERE))
#define WATER_EXT     (mix(mix(LAKE_ABSORB + LAKE_SCATTER, MURK_ABSORB + MURK_SCATTER, inSwamp), SEA_ABSORB + SEA_SCATTER, SEA_HERE))
const float WATER_F0     = 0.020;
const float WATER_IOR    = 1.333;

vec3 waterTransmittance(float d) { return exp(-WATER_EXT * max(d, 0.0)); }

// how much of each kind of wave a sheltered lake keeps (the long ones, the short ones, the capillaries that only blur)
#ifndef LAKE_CALM_BIG
#define LAKE_CALM_BIG 0.55
#endif
#ifndef LAKE_CALM_SMALL
#define LAKE_CALM_SMALL 0.18
#endif
#ifndef NIGHT_CALM
#define NIGHT_CALM 0.30
#endif
#ifndef LAKE_CALM_MICRO
#define LAKE_CALM_MICRO 0.3
#endif

// high precision horizontal position, wrapped to a period every cascade tiles on
const float WATER_WRAP = 320.0;
vec2 waterCoord(vec3 playerPos) {
    vec2 base = mod(vec2(cameraPositionInt.xz), WATER_WRAP) + cameraPositionFract.xz;
    return base + playerPos.xz;
}

struct WaterSurface {
    vec2 slope;      // dh/dx, dh/dz
    float height;    // metres, around 0
    float variance;  // slope variance that was filtered away (turn it into roughness)
};

// Bicubic (B-spline) filtering in the horizontal plane, linear in time. The big cascades are
// magnified a lot near the camera; plain bilinear slopes would show up as creases in mirror
// reflections, the spline keeps the surface perfectly smooth.
vec4 waterTexSmooth(vec2 uv, float z) {
    const vec2 res = vec2(128.0);
    vec2 pt = uv * res - 0.5;
    vec2 f = fract(pt);
    vec2 ip = floor(pt);
    vec2 f2 = f * f;
    vec2 f3 = f2 * f;
    vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
    vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
    vec2 w3 = f3 / 6.0;
    vec2 w2 = 1.0 - w0 - w1 - w3;
    vec2 g0 = w0 + w1;
    vec2 g1 = w2 + w3;
    vec2 c0 = (ip - 1.0 + w1 / g0 + 0.5) / res;
    vec2 c1 = (ip + 1.0 + w3 / g1 + 0.5) / res;
    return g0.y * (g0.x * waterTap(vec3(c0.x, c0.y, z)) + g1.x * waterTap(vec3(c1.x, c0.y, z)))
         + g1.y * (g0.x * waterTap(vec3(c0.x, c1.y, z)) + g1.x * waterTap(vec3(c1.x, c1.y, z)));
}

float gWaterOpen = 1.0;              // 0: in a hall or a cave, where the storm outside does not reach it
// xz: waterCoord(). dist: distance from the camera (for filtering). t: seconds.
WaterSurface waterSurface(vec2 xz, float t, float dist, float pixelAngle, float cosView) {
    WaterSurface w;
    w.slope = vec2(0.0);
    w.height = 0.0;
    w.variance = 0.0;
    // footprint of one pixel on the water plane, metres
    float foot = dist * pixelAngle / max(cosView, 0.06);
    // Wind does not blow evenly: it ruffles the water in patches ("cat's paws") and leaves glassy
    // lanes in between. The patches act on the short waves; the swell underneath does not care.
    // (xz begins again every 320 blocks. The waves fit into that, the wind does not: it goes by the true place)
    vec2 there = xz + vec2(cameraPositionInt.xz) - mod(vec2(cameraPositionInt.xz), WATER_WRAP);
    float gust = noise2(there / 170.0 + t * 0.004) * 0.6 + noise2(there / 53.0 + 5.0 - t * 0.006) * 0.4;
    float storm = rainStrength * gWaterOpen;
    float gale = 1.0 + 0.45 * storm + 0.75 * thunderStrength * storm;       // storms whip it up
    float ruffle = mix(smoothstep(0.42, 0.80, gust), 1.0, 0.7 * storm);
    // A lake lies in the shelter of its shores: the long waves of the open sea never build up on it, and on a fair day the wind
    // only frets it here and there. Most of its face is glass that holds the hills and the sky.
    float calm = (1.0 - SEA_HERE) * (1.0 - storm);
    // (with the sun the wind goes down. By night the small waves lie half asleep, on the sea as well, and the water draws every lamp on the shore out into a long
    // trembling ribbon)
    float asleep = stillNight * (1.0 - storm);
    // As on a real sea, the long swells carry the height but hardly any slope; most of the slope -
    // which is all a reflection cares about - sits in the short wind waves and ripples.
    const float scales[5]  = float[5](10.0, 4.0, 1.0, 0.3125, 0.078125);
    const float weights[5] = float[5](0.095, 0.240, 0.460, 0.400, 0.170);
    for (int i = 0; i < 5; i++) {
        float tile = WATER_TEX_TILE * scales[i];
        float texel = tile / 128.0;
        // Fade a cascade out when a pixel no longer resolves its typical waves (a third of the tile long).
        // Its finest detail goes beyond the pixel grid before that; the temporal filter averages it, and
        // that is what keeps the wave pattern legible far out instead of melting into a blur.
        float keep = saturate(1.70 - foot / (texel * 8.0));
        float patchy = i < 2 ? 1.0 : (i == 2 ? mix(0.42, 1.12, ruffle) : (i == 3 ? mix(0.10, 1.18, ruffle) : mix(0.04, 1.10, ruffle)));
        float wgt = weights[i] * WATER_WAVE_SCALE * patchy * gale * mix(1.0, i < 2 ? LAKE_CALM_BIG : LAKE_CALM_SMALL, calm) * mix(1.0, i < 2 ? 0.55 : NIGHT_CALM, asleep);
        float rms = 0.156 * wgt;                         // (along one axis, as the glitter and the mirror take it: 0.22 is the two together)
        w.variance += rms * rms * (1.0 - keep * keep);
        if (keep <= 0.0) continue;
        vec2 uv = xz / tile + vec2(0.37, 0.61) * float(i);
        float z = t / (WATER_TEX_PERIOD * sqrt(scales[i]));
#ifdef VOXY_PATCH
        vec4 s = waterTap(vec3(uv, z));                     // (far away a texel is no bigger than a pixel)
#else
        vec4 s = i < 3 ? waterTexSmooth(uv, z) : waterTap(vec3(uv, z));
#endif
        w.slope += (s.rg * 2.0 - 1.0) * WATER_SLOPE_RANGE * wgt * keep;
        w.height += (s.b * 2.0 - 1.0) * WATER_HEIGHT_RANGE * scales[i] * wgt * keep;
    }
    // capillary ripples, always far too small to resolve: they only ever blur the mirror
    float micro = mix(0.003, 0.010, ruffle) * WATER_WAVE_SCALE * mix(1.0, LAKE_CALM_MICRO, calm) * mix(1.0, NIGHT_CALM, asleep);
    w.variance += micro * micro;
    return w;
}

// Quantile of the standard normal distribution (u in 0..1), Winitzki's approximation of erfinv.
float gaussQuantile(float u) {
    float x = 2.0 * u - 1.0;
    float l = log(max(1.0 - x * x, 1e-6));
    float tt = 4.3307 + 0.5 * l;                    // 2 / (pi * 0.147)
    return 1.41421356 * sign(x) * sqrt(max(sqrt(tt * tt - l / 0.147) - tt, 0.0));
}

// Rain drops: expanding, fading rings. Returns a slope perturbation.
vec2 waterRainRipples(vec2 xz, float t) {
    vec2 sum = vec2(0.0);
    for (int l = 0; l < 2; l++) {
        vec2 q = xz * (l == 0 ? 1.45 : 2.60) + float(l) * 17.3;
        vec2 cell = floor(q);
        vec2 f = fract(q);
        for (int b = -1; b <= 1; b++) {
            for (int a = -1; a <= 1; a++) {
                vec2 g = vec2(float(a), float(b));
                vec3 h = hash33(vec3(cell + g, float(l) * 5.0 + 1.0));
                float life = fract(t * (0.9 + 0.6 * h.z) + h.x * 9.0);
                vec2 c = g + 0.15 + 0.7 * h.xy - f;
                float d = length(c);
                float x = (d - life * 0.85) * 26.0;
                float ring = sin(x) * exp(-x * x * 0.22) * (1.0 - life) * (1.0 - life);
                sum += c / max(d, 1e-4) * ring;
            }
        }
    }
    return sum * 0.11;
}

// Water that falls: ropes and veils that slide down, finer ones faster. q: across, height (blocks)
float fallingVeil(vec2 q, float t) {
    float wander = (noise2(vec2(q.x * 0.7, q.y * 0.25 + t * 0.8)) - 0.5) * 0.16;
    return noise2(vec2((q.x + wander) * 2.3, q.y * 0.34 + t * 1.9)) * 0.48
         + noise2(vec2((q.x + wander) * 5.9 + 7.0, q.y * 0.62 + t * 3.6)) * 0.32
         + noise2(vec2(q.x * 13.0 + 3.0, q.y * 1.10 + t * 6.4)) * 0.20;
}
// x: how high its skin stands at q, y, z: how much higher a finger's breadth across and up
vec3 fallingShape(vec2 q, float t, float e) {
    vec3 h = vec3(0.0);
    for (int k = 0; k < 3; k++) h[k] = fallingVeil(q + (k == 0 ? vec2(0.0) : (k == 1 ? vec2(e, 0.0) : vec2(0.0, e))), t);
    return vec3(h.x, h.yz - h.x);
}
// (x and z begin again after 2560 blocks. All the patterns above fit into that without a seam, and the numbers stay small)
vec2 fallingCoord(vec3 playerPos, vec3 n) {
    vec3 a = abs(n);
    return vec2(a.x > a.z ? playerPos.z + cameraPositionFract.z + float(cameraPositionInt.z % 2560) : playerPos.x + cameraPositionFract.x + float(cameraPositionInt.x % 2560),
                playerPos.y + cameraPositionFract.y + float(cameraPositionInt.y));
}

// One byte of the water's record tells what is the matter with the surface: 1 it falls (a waterfall), from 0.5 up it is
// covered with foam, below that somebody has stirred it.  -> x: stirred, y: foam, z: 1 it falls, 2 it is the side of a tank
const float TOUCH_FALLS = 1.0, TOUCH_PANE = 0.976;       // (pane: the still side of a tank)
float packTouch(float stirred, float foam) { return foam > 0.02 ? 0.505 + 0.46 * saturate(foam) : 0.48 * saturate(stirred); }
vec3 unpackTouch(float v) {
    if (v > 0.985) return vec3(0.0, 0.0, 1.0);
    if (v > 0.968) return vec3(0.0, 0.0, 2.0);
    return v > 0.492 ? vec3(0.0, saturate((v - 0.505) / 0.46), 0.0) : vec3(v / 0.48, 0.0, 0.0);
}

vec3 waterNormal(WaterSurface w) {
    return normalize(vec3(-w.slope.x, 1.0, -w.slope.y));
}

// Caustic light multiplier (mean 1) for a point 'depth' metres below the surface.
// xz: waterCoord() of the point where the light ray crossed the surface.
float waterCaustics(vec2 xz, float t, float depth) {
#ifdef WATER_CAUSTICS
    float a = waterTap(vec3(xz / WATER_TEX_TILE, t / WATER_TEX_PERIOD)).a;
    float b = waterTap(vec3(xz / (WATER_TEX_TILE * 0.5) + 0.31, t / (WATER_TEX_PERIOD * sqrt(0.5)))).a;
    float c = (a * a * WATER_CAUSTIC_MAX) * 0.6 + (b * b * WATER_CAUSTIC_MAX) * 0.4;
    // Ripples gather the light a hand below the surface, waves a few metres down: the deeper the floor, the wider the meshes of the net. (On the floor of a hall the
    // net of the ripples was so fine that it looked like grain)
    float wide = smoothstep(0.7, 3.4, depth);
    if (wide > 0.0) {
        float d = waterTap(vec3(xz / (WATER_TEX_TILE * 2.5) + 0.17, t / (WATER_TEX_PERIOD * 1.581))).a, e = waterTap(vec3(xz / (WATER_TEX_TILE * 1.25) + 0.57, t / (WATER_TEX_PERIOD * 1.118))).a;
        c = mix(c, (d * d * WATER_CAUSTIC_MAX) * 0.68 + (e * e * WATER_CAUSTIC_MAX) * 0.32, wide * 0.88);
    }
    c = pow(c, 1.5) * 0.90;
    // rays have not converged right below the surface, and they blur out again in the deep
    float focus = smoothstep(0.0, 1.3, depth) * exp(-depth * 0.085);
    return mix(1.0, c, focus * 0.92 * min(WATER_WAVE_SCALE * 1.5, 1.0));
#else
    return 1.0;
#endif
}

float fresnelSchlick(float cosTheta, float f0) {
    return f0 + (1.0 - f0) * pow5(1.0 - saturate(cosTheta));
}
// exact dielectric Fresnel for unpolarised light; eta = n_transmitted / n_incident
float fresnelDielectric(float cosI, float eta) {
    float sin2T = (1.0 - cosI * cosI) / (eta * eta);
    if (sin2T >= 1.0) return 1.0;                    // total internal reflection
    float cosT = sqrt(1.0 - sin2T);
    float rs = (cosI - eta * cosT) / (cosI + eta * cosT);
    float rp = (eta * cosI - cosT) / (eta * cosI + cosT);
    return 0.5 * (rs * rs + rp * rp);
}

#endif // ALV_WATER

#ifndef ALV_CLOUDS
#define ALV_CLOUDS

/*
    Volumetric clouds.

    The sky in the order it has: small cumulus low down, and high above them, through their gaps, a second storey of wider and
    softer ones that shade the first (CLOUD_ALTO_LAYER, both in cumulus.glsl), a ray-marched volume on a curved planet; and far
    above both the tufts of cirrus (CLOUD_HIGH_LAYER). Storeys that sail past each other at their own pace give the sky its
    depth. (Optionally a field of small flat cumulus under the big ones, CLOUD_LOW_LAYER; above a rain deck an even grey veil.)

    Shape: a low frequency 2D "weather" field picks how much of the sky is covered and how tall the
    clouds may grow; a tiling 3D Perlin-Worley texture gives the cauliflower masses; a small 3D Worley
    texture erodes the edges (wisps at the base, billows at the top).

    Light: sun or moon with a cone-ish shadow march, an octave sum standing in for multiple scattering,
    a two-lobe phase function with a tight forward peak for the silver lining, and an SH1 ambient term
    from the clear sky so that twilight colours end up on the clouds.

    Lengths are metres (= blocks) in here. Needs atmosphere.glsl.
*/

#include "/lib/noise.glsl"

//#define CLOUD_OLD_CUMULUS    // (the soft cumulus of before 22/12, to compare)

uniform sampler3D cloudBaseTex;
uniform sampler3D cloudDetailTex;
uniform sampler3D cloudBillowTex;     // rgb: heaps of round bubbles, 5, 13 and 29 along the tile; a: soft noise (tools/gen_billow.py)

// The sky is drawn to a smaller scale than the land: one block stands for CLOUD_SCALE metres of
// cloud. The clouds keep their true proportions (and everything in this file is written in real
// metres, "cloud space"), but they hang a few hundred blocks up instead of a few thousand - near
// enough to tower over the landscape, to wrap mountain tops and to be flown through.
// Sea level is the fixed point of the scaling.
const float CLOUD_SEA      = 63.0;
const float PLANET_RADIUS  = 6371000.0;
const float CLOUD_BASE_ALT = CLOUD_SEA + (CLOUD_ALTITUDE - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_TOP_ALT  = CLOUD_BASE_ALT + CLOUD_THICKNESS * CLOUD_SCALE;
// The towers of a fair-weather cumulus (cumulus.glsl) climb to about twice the height of a rain deck
const float CU_TOP         = 1.95;
const float CU_TOP_ALT     = CLOUD_BASE_ALT + CLOUD_THICKNESS * CLOUD_SCALE * CU_TOP;
// The low field: small flat clouds just under the big ones (its top a few blocks below their base)
const float CLOUD_LOW_BASE_ALT = CLOUD_SEA + (max(CLOUD_ALTITUDE - 75.0, 110.0) - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_LOW_TOP_ALT  = CLOUD_SEA + (max(CLOUD_ALTITUDE - 5.0, 150.0) - CLOUD_SEA) * CLOUD_SCALE;
const float CLOUD_LOW_SIZE     = 0.30;       // its clouds are this much smaller across than the big ones
#ifdef CLOUD_LOW_LAYER
#define CLOUD_SHELL_BASE CLOUD_LOW_BASE_ALT
#else
#define CLOUD_SHELL_BASE CLOUD_BASE_ALT
#endif
const float CLOUD_LIFT     = 520.0;      // how much higher the highest fields hang than the lowest
const float CLOUD_JITTER   = 210.0;      // and how much one cloud of a field may sit above its neighbour
const float VEIL_ALT       = 3100.0;
const float CIRRUS_ALT     = 7400.0;
const float CLOUD_MAX_DIST = 42000.0;
const float CLOUD_SIGMA    = 0.068;      // extinction per metre at density 1

// A gentle sky: the big clouds cross a block and a half a second, the low ones half of that and from another quarter, so the
// two layers slide past each other. (Both keep the clock of the world, gCloudTime: see cloudClock in shaders.properties)
const vec3  CLOUD_WIND = vec3(1.0, 0.0, 0.34) * 3.5 * CLOUD_SPEED;
const vec3  CLOUD_LOW_WIND = vec3(0.80, 0.0, 0.62) * 1.9 * CLOUD_SPEED;
// (the wind turns with height: up there it blows from further round, and harder)
const vec3  CLOUD_ALTO_WIND = vec3(0.62, 0.0, 0.78) * 6.0 * CLOUD_SPEED;

// the camera in cloud space
#define CLOUD_CAM vec3(cameraPosition.x * CLOUD_SCALE, CLOUD_SEA + (cameraPosition.y - CLOUD_SEA) * CLOUD_SCALE, cameraPosition.z * CLOUD_SCALE)

struct Weather {
    float cumulus;   // coverage 0..1
    float tall;      // 0 flat fair-weather cumulus .. 1 towering
    float cirrus;    // cirrus coverage
    float upper;     // coverage of the upper storey (cumulus.glsl); 0.30 and less: there is none
    float wet;       // 0 dry .. 1 raining (darker, denser)
    float storm;     // 0 .. 1 thunderstorm
};

float weatherNoise(int cell, float f, float seed) {
    float a = hash11(float(cell % 8192) * 1.3713 + seed);
    float b = hash11(float((cell + 1) % 8192) * 1.3713 + seed);
    return mix(a, b, f * f * (3.0 - 2.0 * f));
}

// What kind of sky a half-day has. The numbers are coverages; the share of the land that lies under a cloud is 11 % at 0.36, 20 % at 0.42, 35 % at 0.50, 51 % at 0.58 (counted
// in the texture), and from the ground, where one sees the flanks as well, it looks like half as much again. In forty photographs of fair weather clouds cover 45 % of the
// sky, 20 to 76. So a third of the half-days are fair (a few heaps in a lot of blue), nearly half are broken, one in five is full.
float skyKind(float u) {
    return u < 0.34 ? mix(0.390, 0.430, u / 0.34) : (u < 0.80 ? mix(0.445, 0.500, (u - 0.34) / 0.46) : mix(0.520, 0.570, (u - 0.80) / 0.20));
}
// The upper storey: every fourth half-day none at all, then a few, then wide fields of it
float upperKind(float u) { return u < 0.26 ? 0.28 : (u < 0.70 ? mix(0.375, 0.430, (u - 0.26) / 0.44) : mix(0.445, 0.500, (u - 0.70) / 0.30)); }

// How much the clouds of the day brighten the sky between them (0 .. 1): every one of them throws light back into the air
float cloudGlow(Weather w) { return saturate(0.60 * saturate((w.cumulus - 0.40) / 0.16) + 0.55 * saturate((w.upper - 0.36) / 0.13)) * (1.0 - w.wet); }

Weather getWeather() {
    Weather w;
    float n0 = 0.460, n1 = 0.5, n3 = 0.55, n5 = 0.420;
#ifdef CLOUD_DYNAMIC_WEATHER
    // The sky changes twice per in-game day, smoothly, and is the same for everyone on a given day.
    float tt = float(worldTime) / 12000.0;
    int cell = worldDay * 2 + int(floor(tt));
    float f = fract(tt);
    n0 = mix(skyKind(hash11(float(cell % 8192) * 1.3713 + 11.0)), skyKind(hash11(float((cell + 1) % 8192) * 1.3713 + 11.0)), f * f * (3.0 - 2.0 * f));
    n1 = weatherNoise(cell, f, 47.0);
    n3 = weatherNoise(cell, f, 131.0);
    n5 = mix(upperKind(hash11(float(cell % 8192) * 1.3713 + 211.0)), upperKind(hash11(float((cell + 1) % 8192) * 1.3713 + 211.0)), f * f * (3.0 - 2.0 * f));
#endif
    // (never an empty sky, never a grey lid, unless it rains)
    w.cumulus = n0 + CLOUD_COVERAGE;
    w.cumulus -= 0.075 * (1.0 - gDayFactor);            // convection dies down at night: room for moon and stars
    w.tall    = 0.30 + n1 * 0.55 + 0.12 * smoothstep(0.42, 0.54, n0);
    // (high above there is nearly always something: streaks of ice or a field of small flakes. The blue between the big clouds is never quite empty)
    w.cirrus  = 0.22 + 0.78 * smoothstep(0.10, 0.80, n3);
    // (what kind of upper storey a half-day has: every third none at all; the more the lower one covers, the less there is above it, or no blue would be left)
    w.upper   = n5 - 0.80 * max(n0 - 0.490, 0.0) + CLOUD_COVERAGE;
    // The heaps of the day are gone or going when the sun gets low, and the warm air they have carried up spreads out in a sheet high above and breaks into flakes: the
    // mackerel sky of a fine evening (and of the morning after). It is what makes a sunset. The sun, below the horizon for everybody else, still shines on it from
    // underneath, and it burns from one end of the sky to the other: gold near the sun, then rose, then violet
    float late = (1.0 - smoothstep(0.30, 0.78, gSunDir.y)) * smoothstep(-0.32, -0.16, gSunDir.y);
    w.upper   = mix(w.upper, max(w.upper, 0.400 + 0.045 * n3), late);        // (in the evening more often than not a few: nothing else burns so long)
    w.cirrus  = mix(w.cirrus, max(w.cirrus, 0.60 + 0.25 * n3), late);
    // Rain closes the sky - but a rain deck is no lid: it is a mass of swollen cells grown into each
    // other, thick and dark in their middles, thin and bright where two of them meet. A thunderstorm
    // is the same thing with fewer, deeper, darker cells and hardly a gap left between them.
    w.wet     = rainStrength;
    w.storm   = thunderStrength * rainStrength;
    w.cumulus = mix(w.cumulus, mix(0.80, 0.90, w.storm), w.wet);
    w.tall    = mix(w.tall, 1.0, w.wet);
    w.cirrus  = mix(w.cirrus, 0.5, w.wet);
    w.upper   = mix(w.upper, 0.30, w.wet);
#ifndef CLOUD_ALTO_LAYER
    w.upper   = 0.0;
#endif
    return w;
}

// altitude of a camera-relative point (cloud space), corrected for the curvature of the planet
float cloudAltitude(vec3 p) {
    return p.y + CLOUD_CAM.y + dot(p.xz, p.xz) / (2.0 * PLANET_RADIUS);
}

// x: local coverage offset (-0.5..0.5), y: how tall clouds may grow here (0..1)
vec2 cloudWeatherMap(vec2 xz) {
    vec2 q = xz / 5200.0;
    float c = noise2(q) * 0.62 + noise2(q * 2.37 + 31.7) * 0.38;
    float t = noise2(q * 0.71 + 113.0);
    return vec2(c - 0.5, t);
}

/*
    Cumulus are born at one altitude - the condensation level. A 2D "footprint" says how vigorous the
    updraught is at each spot (round cells, a kilometre or so apart); the more vigorous, the higher the
    cloud domes above that level. Below they are round as well, only less so: a cloud hangs lowest where
    the updraught feeds it and climbs towards its rim, and lobes sag out of it. (Bases that all end at
    one height look as if a knife had gone through the sky.) Large 3D lumps turn each dome into a cluster
    of turrets and push its walls in and out, and cellular erosion carves the cauliflower: creases
    between round lobes on top, wisps where the cloud forms at the base.

    The field is written as a level set (> 0 inside) so that every stage moves the surface by a
    known distance; density only appears at the very end.
*/
// How thin a rain deck gets where two of its cells meet: light comes through there, the blue sky does not
float deckThin(Weather w) { return 0.26 + 0.08 * w.storm; }

// Level set of the un-eroded cumulus field. h: 0 at the base of the layer .. 1 at its top,
// wp: position in the wind-advected frame of the clouds, mass: how much water the air holds here
// (1 in a fair-weather cumulus; a rain deck thins out to a fraction of that between its cells).
float gCloudYoung = 0.0;      // 1: a shred that is only just forming or about to dissolve, 0: a grown cloud
float gCloudFloor = 0.0;      // h of the underside here
float gCloudSag   = 0.0;      // how far a lobe hangs out of it (0..1)
float gCloudLow   = 0.0;      // 1: the last sample was in the low field

#ifdef CLOUD_LOW_LAYER
/*
    The low field: fair-weather cumulus that never grew up. Flat-bottomed, wider than tall, a few hundred metres across, in
    flocks and streets with wide gaps between them; where the air is damp a few swell into small domes (mediocris), where it
    is dry they fray into shreds (fractus). The same cells as the big clouds, only smaller, on a pattern and a wind of their own.
    In rain they melt into the deck.
*/
float cloudShapeLow(vec3 p, float alt, Weather w, out float h, out vec3 wp, out float mass) {
    gCloudLow = 1.0;
    gCloudSag = 0.0;
    wp = (p + CLOUD_CAM + CLOUD_LOW_WIND * gCloudTime) * (1.0 / CLOUD_LOW_SIZE) + vec3(7300.0, 0.0, -5100.0);
    // (a field is born where the air is damp, not on a ruled line: its base rises and falls a little)
    float lift = 42.0 * noise2(wp.xz / 9100.0 + 3.0);
    h = (alt - CLOUD_LOW_BASE_ALT - lift) / (CLOUD_LOW_TOP_ALT - CLOUD_LOW_BASE_ALT);
    wp.y = (alt - lift) * (1.0 / CLOUD_LOW_SIZE);
    if (h <= 0.0 || h >= 1.0) return -1.0;
    vec2 wm = cloudWeatherMap(wp.xz * 0.6 + 2900.0);
    // (scattered flocks with wide gaps: never a lid of its own)
    float coverage = saturate(w.cumulus - 0.11 + wm.x * 0.70 + (smoothstep(-0.12, 0.12, wm.x) - 0.5) * 0.10) * (1.0 - w.wet);
    vec4 lumps = textureLod(cloudBaseTex, (wp * (1.0 / 2250.0)).xzy + vec3(0.61, 0.29, 0.0), 0.0);
    vec2 q = wp.xz * (1.0 / 3900.0) + h * vec2(0.05, 0.02);
    vec2 warp = (noise2v(q * 1.9 + 41.0) - 0.5) * 0.18 + (lumps.gb - vec2(0.44)) * 0.13;
    vec4 c = textureLod(cloudBaseTex, vec3(q + warp, 0.57 + gCloudTime * 0.0006 * CLOUD_SPEED), 0.0);
    float cells = c.g * 0.62 + c.r * 0.38;
    float foot = (cells - 0.95 * (1.0 - coverage)) / 0.30 + 0.12;
    gCloudYoung = 1.0 - smoothstep(0.10, 0.62, foot);
    // the underside: nearly level, a little higher towards the rim
    gCloudFloor = mix(0.05, 0.20, noise2(wp.xz * (1.0 / 2300.0) + 5.0)) * sqr(saturate(1.0 - foot * 1.1));
    float over = max(h - gCloudFloor * 0.85, 0.0);
    // a flat dome; in damp air (where the low field is thick) some swell up
    float swell = smoothstep(0.42, 0.78, noise2(wp.xz * (1.0 / 5200.0) + 77.0) + wm.y * 0.25);
    float dome = pow(over, 1.25) * mix(3.4, 1.55, swell);
    float turret = (lumps.r - 0.55) * mix(0.5, 1.0, swell) * smoothstep(0.03, 0.30, over) * (1.0 - gCloudYoung)
                 - gCloudYoung * 0.65 * smoothstep(0.06, 0.30, over);
    float d = min(foot - dome + turret, foot + 0.12);
    mass = mix(0.40, 1.10, smoothstep(0.10, 1.05, foot + (lumps.r - 0.55) * 0.9));
    d -= smoothstep(0.70, 1.0, h) * 1.6;
    float under = (h - gCloudFloor) * 6.0, k = max(0.34 - abs(d - under), 0.0);
    return min(d, under) - k * k * (0.25 / 0.34);
}
#endif

float cloudShape(vec3 p, Weather w, out float h, out vec3 wp, out float mass) {
    mass = 1.0;
    gCloudYoung = 0.0;
    float alt = cloudAltitude(p);
#ifdef CLOUD_LOW_LAYER
    if (alt < CLOUD_LOW_TOP_ALT) return cloudShapeLow(p, alt, w, h, wp, mass);
#endif
    gCloudLow = 0.0;
    wp = p + CLOUD_CAM + CLOUD_WIND * gCloudTime;
    // Clouds of one field share a level, but every field has its own; and here and there a whole company of smaller ones sails
    // far above the rest. (between two levels there is a gap: a cloud does not climb a staircase)
    float high = smoothstep(0.56, 0.72, noise2(wp.xz / 7900.0 + 97.0)) * (1.0 - w.wet);
    float lift = mix(200.0 * smoothstep(0.30, 0.80, noise2(wp.xz / 6100.0 + 61.0)) * (1.0 - w.wet), CLOUD_LIFT, high);
    // (and inside a field no two clouds sit at quite the same height: a cloud is a bubble of its own, some rise a little
    // higher before they condense, some a little lower)
    lift += noise2(wp.xz / 1900.0 + 23.0) * CLOUD_JITTER * (1.0 - w.wet);
    h = (alt - CLOUD_BASE_ALT - lift) / (CLOUD_TOP_ALT - CLOUD_BASE_ALT);
    wp.y = alt - lift;
    if (h <= 0.0 || h >= 1.0) return -1.0;

    vec2 wm = cloudWeatherMap(wp.xz);
    // (clouds keep company: wide fields of them and wide gaps, not one puff here and one puff there)
    float coverage = saturate(w.cumulus + wm.x * 0.62 + (smoothstep(-0.16, 0.16, wm.x) - 0.5) * 0.11 - 0.62 * high * (1.0 - high));
    // (a fair summer day is a field of cumulus whose shadows wander over the land: thin skies fill up towards one by day,
    // skies that already have one stay as they are, or they would close into a grey lid)
    coverage = coverage < 0.62 ? mix(coverage, 0.62, 0.08 * gDayFactor * (1.0 - w.wet)) : coverage;
    // (a lone cloud in a dry sky stays flat and wide; towers rise out of a crowd, where the air is moist)
    float crowd = smoothstep(0.36, 0.62, coverage);
    float tall = saturate(w.tall * 0.55 + wm.y * 0.75) * mix(0.30, 1.0, crowd) * (1.0 - 0.45 * high);
    // (and its own height: a flat one next to one that is building up)
    tall = saturate(tall * mix(0.45, 1.45, noise2(wp.xz / 2300.0 + 51.0)));

    // ---- footprint: a horizontal slice of the cellular texture, nudged out of its grid. The slice
    // drifts slowly through the texture, so clouds are born, grow and dissolve instead of just sliding.
    // (the lumps shove it about, differently at every height: walls bulge and hang over, none stands upright)
    vec4 lumps = textureLod(cloudBaseTex, (wp * (1.0 / 2250.0)).xzy + vec3(0.37, 0.11, 0.0), 0.0);
    vec2 q = wp.xz * (1.0 / 3900.0) + h * vec2(0.036, 0.012);      // (columns lean a little downwind)
    vec2 warp = (noise2v(q * 1.9 + 3.0) - 0.5) * 0.15 + (lumps.gb - vec2(0.44)) * 0.115 * (1.0 - w.wet);
    vec4 c = textureLod(cloudBaseTex, vec3(q + warp, 0.31 + gCloudTime * 0.0004 * CLOUD_SPEED), 0.0);
    float cells = c.g * 0.62 + c.r * 0.38;
    float foot = (cells - 0.95 * (1.0 - coverage)) / 0.30 + 0.12;
    // (a narrow peak of the footprint would shoot up as a chimney)
    foot -= 0.55 * sqr(max(foot - 0.75, 0.0)) / (0.35 + max(foot - 0.75, 0.0)) * (1.0 - w.wet);
    gCloudYoung = 1.0 - smoothstep(0.10, 0.62, foot);

    // ---- the underside: how high it lies here
    float sag = saturate((textureLod(cloudBaseTex, vec3(wp.xz * (1.0 / 2700.0) + warp * 1.4, 0.83), 0.0).b - 0.20) * 1.9);
    sag *= sqr(saturate(foot * 1.5 + 0.1));
    gCloudSag = sag;
    // (and no two alike: one is a soft bag, the next nearly level, a third hangs in rags)
    vec2 kind = noise2v(wp.xz * (1.0 / 3700.0) + 29.0);
    gCloudFloor = mix(0.10, 0.27, kind.x) * sqr(saturate(1.0 - foot * 1.15)) + mix(0.05, 0.17, kind.y) * (1.0 - sag)
                + 0.115 * smoothstep(0.15, 0.85, noise2(wp.xz * (1.0 / 1500.0) + warp * 3.0 + 7.0));
    float over = max(h - gCloudFloor * 0.85, 0.0);
    // ---- dome: the higher up, the more footprint it takes to still be inside the cloud
    float dome = pow(over, mix(1.15, 1.6, crowd)) * mix(mix(3.6, 2.3, crowd), 1.05, tall);
    // ---- turrets: big 3D lumps, absent at the base
    float lump = lumps.r;
    // (a small cloud has no towers of its own: without this, lumps of it float above as round balls)
    float turret = (lump - 0.55) * 1.1 * smoothstep(0.03, 0.30, over) * mix(1.0, 0.25, gCloudYoung) - gCloudYoung * 0.75 * smoothstep(0.06, 0.30, over);
    float d = min(foot - dome + turret, foot + 0.12);
    // (a cloud is thin towards its rim and heavy in its middle: light comes through the one and not the other)
    mass = mix(0.42, 1.25, smoothstep(0.10, 1.05, foot + (lump - 0.55) * 0.9));
    // round off whatever reaches the top of the layer
    d -= smoothstep(0.72, 1.0, h) * 1.6;
    // and below: a soft corner, where the two surfaces meet
    float under = (h - gCloudFloor) * 6.0, k = max(0.34 - abs(d - under), 0.0);
    d = min(d, under) - k * k * (0.25 / 0.34);

    // ---- rain: the cells fuse into one deck. Its underside sags where the cells are heavy and lifts
    // where they meet; there the deck is thin enough for the light to come through.
    if (w.wet > 0.0) {
        float heavy = smoothstep(0.32, 0.70, cells + wm.x * 0.45 + w.storm * 0.16);
        // swollen lobes hang from it in rolls across the wind, big ones with smaller ones on them, and
        // creases run in between
        vec2 u = vec2(wp.x + 0.34 * wp.z, (wp.z - 0.34 * wp.x) * 1.45) * (1.0 / 2500.0);
        u += (noise2v(u * 1.3 + 19.0) - 0.5) * 0.26;
        float swell = saturate((textureLod(cloudBaseTex, vec3(u, 0.63), 0.0).g - 0.22) * 2.2);
        float lobes = saturate((textureLod(cloudBaseTex, vec3(u * 2.1 + 0.31, 0.17), 0.0).b - 0.22) * 2.2);
        float sag = (1.0 - sqr(1.0 - swell)) * 0.120 + (1.0 - sqr(1.0 - lobes)) * 0.055;
        float bottom = 0.205 + (1.0 - heavy) * 0.13 - sag * mix(0.85, 1.15, w.storm);
        float top = mix(0.50 + 0.12 * w.storm, 0.95, heavy) + (lump - 0.55) * 0.18;
        float deck = min((h - bottom) * 7.0, (top - h) * 3.0);
        deck = min(deck, 1.0);
        // A shower is not a lid: between the heavy cells the deck tears open, in some stretches of sky more than in others,
        // and the sun gets through. The land lies in patches of light that sail past with the wind under a dark sky, the
        // look of rain that people photograph. Only a thunderstorm closes the sky
        float tear = smoothstep(0.40, 0.80, noise2(wp.xz * (1.0 / 8500.0) + 131.0) * 0.75 + wm.y * 0.35) * (1.0 - w.storm);
        // (mostly it only thins there, to a bright veil the sun shines through; where it thins the most it opens)
        float open = tear * (1.0 - smoothstep(0.0, 0.30, heavy));
        deck = deck * (1.0 - 0.75 * open) - 0.6 * open * open * open;
        float deckMass = mix(deckThin(w), 1.0, heavy * heavy);
        // scud: ragged shreds torn off it, racing along underneath
        if (h < 0.15) {
            vec3 sp = (wp + CLOUD_WIND * gCloudTime * 1.6) * (1.0 / 1500.0);
            float shred = textureLod(cloudBaseTex, sp.xzy + vec3(0.13, 0.57, 0.0), 0.0).r;
            float scud = min((shred - mix(0.80, 0.70, w.storm)) * 2.6, 0.42 - abs(h - 0.060) * 7.0);
            if (scud > deck) {
                deck = scud;
                deckMass = 0.34;
            }
        }
        mass = mix(1.0, deckMass, w.wet);
        gCloudYoung *= 1.0 - w.wet;
        // (the deck replaces the cumulus: their flat common base would hide its underside)
        d = mix(d, deck, w.wet);
    }
    return d;
}

float gCloudMass = 1.0;      // what the last density sample found
// (A compiler writes the whole of cloudShape out wherever it is asked for, and it is long. The march asks at one place, and hands on what it has found)
float cloudErode(float d, vec3 p, float h, vec3 wp, float mass, Weather w, bool detail) {
    float young = gCloudYoung, over = h - gCloudFloor * (1.0 - w.wet);                // (how far above the underside)
    gCloudMass = mass;
    if (d <= 0.0) return 0.0;

    // erosion bites the rim of the cloud, not its core
    float rim = saturate(1.0 - d * 0.9);
    if (detail) {
        // medium lobes (~240 m): spherical bumps with creases in between
        vec3 mp = wp * (1.0 / 1650.0) + vec3(0.0, -gCloudTime * 0.004 * CLOUD_SPEED, 0.0);
        vec4 m = textureLod(cloudBaseTex, mp.xzy, 0.0);
        float crease = 1.0 - saturate((m.b - 0.17) / 0.56);
        d -= crease * crease * 0.62 * rim;
        if (d <= 0.0) return 0.0;
        // fine crumbs (~85 m and ~40 m)
        // (the turbulence of the bigger swirls drags them along: crumbs on top, torn threads below)
        vec3 dp = wp * (1.0 / 340.0) + vec3(0.0, -gCloudTime * 0.011 * CLOUD_SPEED, 0.0);
        dp += (m.rgr - vec3(0.55, 0.45, 0.55)) * vec3(1.15, 0.45, -1.15) * mix(1.0, 0.45, saturate(over * 4.0));
        vec4 e = textureLod(cloudDetailTex, dp.xzy, 0.0);
        float fine = saturate((e.g * 0.7 + e.b * 0.3 - 0.16) / 0.56);
        // wisps where the cloud forms (base), round cauliflower where it billows (top)
        float er = mix(fine, 1.0 - fine, saturate(over * 5.0));
        d -= er * er * (0.52 + 0.30 * young) * mix(1.0, 0.72, CLOUD_SOFTNESS) * saturate(1.0 - d * 1.25);          // (young clouds are ragged)
        if (d <= 0.0) return 0.0;
        // close up, a last octave of fluff (~25 m and ~12 m) keeps the edges from looking out of focus
        float near = 1.0 - smoothstep(1200.0, 5200.0, length(p));
        if (near > 0.0) {
            vec4 u = textureLod(cloudDetailTex, dp.xzy * 3.37 + 0.41, 0.0);
            float fluff = saturate((u.g * 0.6 + u.b * 0.4 - 0.14) / 0.60);
            fluff = mix(fluff, 1.0 - fluff, saturate(over * 5.0));
            d -= fluff * fluff * mix(0.36, 0.20, CLOUD_SOFTNESS) * near * saturate(1.0 - d * 1.8);
            if (d <= 0.0) return 0.0;
        }
    } else {
        // the cheap version is used for shadows: shrink it by about what the erosion removes
        d -= 0.25 * rim;
        if (d <= 0.0) return 0.0;
    }
    // A cloud's edge is firmer where it boils (top) and frays where it forms (base), but it is never a skin: droplets
    // dry up at the rim, and the mist they leave lets the sky through
    float top = smoothstep(0.05, 0.45, over);
    // (the low clouds are near: the same rim drawn over a few metres instead of tens, or they look out of focus)
    float edge = mix(1.0, 2.2, gCloudLow);
    // (and a base seen from close below is a soft fringe a few metres deep, not a blur of tens: that reads as out of focus)
    float firm = saturate(d * mix(3.4, 6.0, top) * edge), soft = saturate(d * mix(1.6, 2.3, top) * edge);
    // (the small low clouds keep a firmer rim: they are near, and a soft one looks out of focus)
    // (a real cumulus is hard-edged where it boils, at its top, and soft only where it forms, below)
    float dens = mix(firm, soft * soft * (3.0 - 2.0 * soft), CLOUD_SOFTNESS * mix(0.80, 0.50, top) * mix(1.0, 0.55, gCloudLow));
    dens *= smoothstep(0.0, 0.03, h) * mix(0.42, 1.0, smoothstep(0.0, 0.20, over));
    dens *= mix(1.0, 0.38, young);                                                 // and thin
    return dens * mass * mix(1.0, 0.8, w.wet);
}
float cloudDensity(vec3 p, Weather w, bool detail) {
    float h, mass;
    vec3 wp;
    float d = cloudShape(p, w, h, wp, mass);
    return cloudErode(d, p, h, wp, mass, w, detail);
}

// ------------------------------------------------------------------------------------------------
// Geometry: where does a camera ray cross an altitude shell?  (paraboloid approximation of the sphere)
// ------------------------------------------------------------------------------------------------
// Solves alt(t) = H.  Returns the two roots (t0 <= t1); t1 < t0 if there is none.
vec2 shellRoots(vec3 rd, float H) {
    float a = dot(rd.xz, rd.xz) / (2.0 * PLANET_RADIUS);
    float b = rd.y;
    float c = CLOUD_CAM.y - H;
    if (a < 1e-12) {
        if (abs(b) < 1e-9) return vec2(1.0, -1.0);
        float t = -c / b;
        return b > 0.0 ? vec2(-1e20, t) : vec2(t, 1e20);
    }
    float disc = b * b - 4.0 * a * c;
    if (disc < 0.0) return vec2(1.0, -1.0);
    float s = sqrt(disc);
    float q = -0.5 * (b + (b >= 0.0 ? s : -s));
    float r0 = q / a;
    float r1 = abs(q) > 1e-20 ? c / q : r0;
    return vec2(min(r0, r1), max(r0, r1));
}
// First segment of the ray inside the shell [lo, hi]. x > y means "misses".
vec2 shellSegment(vec3 rd, float lo, float hi) {
    vec2 rHi = shellRoots(rd, hi);     // inside (below hi) for t in [rHi.x, rHi.y]
    if (rHi.y < rHi.x) return vec2(1.0, -1.0);
    vec2 rLo = shellRoots(rd, lo);     // below lo for t in (rLo.x, rLo.y)
    float t0 = max(rHi.x, 0.0);
    float t1 = rHi.y;
    if (rLo.y >= rLo.x) {
        if (rLo.x > t0) t1 = min(t1, rLo.x);                  // leaves through the bottom
        else if (rLo.y > t0) t0 = rLo.y;                      // we start below: enter through the bottom
    }
    // does the ray hit the ground before entering?
    vec2 rG = shellRoots(rd, 62.0);
    if (rG.y >= rG.x && rG.x > 0.0 && rG.x < t0) return vec2(1.0, -1.0);
    return vec2(t0, t1);
}
// the lowest cloud in blocks (the camera has to be at least this high for a cloud to stand between it and the land below)
float cloudShellBaseBlocks() { return CLOUD_SEA + (CLOUD_SHELL_BASE - CLOUD_SEA) / CLOUD_SCALE; }
// Distance in BLOCKS at which a view ray first enters the cumulus layer; negative if it never does.
float cloudLayerEntry(vec3 rd) {
    vec2 seg = shellSegment(rd, CLOUD_SHELL_BASE, max(CU_TOP_ALT + CLOUD_LIFT * 0.85 + CLOUD_JITTER, 3000.0));
    return seg.y > seg.x ? seg.x / CLOUD_SCALE : -1.0;
}
// true when something solid 'dist' blocks away along rd hides every cloud behind it
bool cloudsHiddenBy(vec3 rd, float dist) {
    float e = cloudLayerEntry(rd);
    return e < 0.0 || dist <= e;
}

// ------------------------------------------------------------------------------------------------
// Lighting
// ------------------------------------------------------------------------------------------------
struct CloudLight {
    vec3 lightDir;      // sun or moon (whichever dominates)
    vec3 lightIrr;      // its irradiance above the atmosphere (moon already scaled by phase)
    float moonAmount;   // 0 = lightDir is the sun, 1 = the moon
    SH1 skySH;          // clear-sky radiance, for ambient
    vec3 groundBounce;  // radiance leaving the ground (lights the cloud bases from below)
};

float cloudPhase(float c, float k) {
    // back lobe + forward lobe + a tight aureole lobe (silver lining)
    return mix(phaseHG(c, -0.22 * k), phaseHG(c, 0.80 * k), 0.70) * 0.94 + phaseHG(c, 0.955 * k) * 0.06;
}

#if defined CLOUD_LOW_LAYER || defined CLOUD_OLD_CUMULUS
#define CLOUD_FAIR_DECK            // (the loop that draws the rain deck draws the fair sky as well, and needs the two long looks below)
#endif
#ifdef CLOUD_FAIR_DECK
// optical depth from p towards the light
float cloudLightDepth(vec3 p, vec3 L, Weather w, float dither, int steps) {
    float od = 0.0;
    float t = 0.0;
    float stepLen = 26.0;
    for (int i = 0; i < steps; i++) {
        float s = stepLen * (1.0 + float(i) * 0.75);
        float tc = t + s * (i == 0 ? 0.35 + 0.45 * dither : 0.5);
        od += cloudDensity(p + L * tc, w, i < 2) * s;
        t += s;
    }
    // one long sample to feel the bulk of a deep cloud above
    float sFar = stepLen * (4.0 + float(steps));
    od += cloudDensity(p + L * (t + sFar * 0.5), w, false) * sFar * 0.75;
    return od * CLOUD_SIGMA;
}

// Optical depth of the cloud straight above p: how much of the open sky this point has lost. Taken
// from the smooth level set rather than the density, whose hard edges would show up as blotches.
float cloudSkyDepth(vec3 p, Weather w) {
    float h, mass, od = 0.0;
    vec3 wp;
    float l0 = cloudShape(p + vec3(0.0, 55.0, 0.0), w, h, wp, mass);
    od += saturate(l0 * 1.3) * mass * 120.0;
    float l1 = cloudShape(p + vec3(0.0, 235.0, 0.0), w, h, wp, mass);
    od += saturate(l1 * 1.3) * mass * 330.0;
    return od * CLOUD_SIGMA;
}
#endif

// The same two depths for a rain deck, straight from its construction: how thick it is here and how
// much water it holds. No marching; the deck is far too dense for the difference to show.
vec2 deckDepths(float h, float mass, Weather w, vec3 L) {
    float heavy = sqrt(saturate((mass - deckThin(w)) / (1.0 - deckThin(w))));
    float above = max(mix(0.50 + 0.12 * w.storm, 0.95, heavy) - h, 0.0) * (CLOUD_TOP_ALT - CLOUD_BASE_ALT) * mass * 0.8 * CLOUD_SIGMA;
    return vec2(above / max(abs(L.y), 0.16), above * 0.85);
}

// transmittance of the direct beam with the octave approximation of multiple scattering.
// Each octave stands for light that has scattered more often: it gets through thicker cloud, has
// forgotten more of its direction, and carries a part of the energy of the one before. Keeping the deep
// octaves weak is what leaves the body of a cloud in shade, for the sky to fill in with its own colour.
// A thick cloud gives back most of the sunlight that falls on it (an albedo of about 0.8: the light that goes in comes out
// again, after a few dozen bounces, near where it went in). So its sunlit side is as white as a white wall in the sun, and in
// every photograph the brightest thing in the sky. With half the energy per octave the sunlit side was a light grey: the
// octaves that come back out near the lit face now keep more of it, and fade a little faster into the cloud, so the shaded
// side stays as dark as it was.
#ifndef CLOUD_MS_FADE
#define CLOUD_MS_FADE 0.50
#endif
#ifndef CLOUD_MS_KEEP
#define CLOUD_MS_KEEP 0.62
#endif
float cloudOctaves(float od, float cosTheta, float keep) {
    float sum = 0.0;
    float a = 1.0, b = 1.0, c = 1.0;
    for (int i = 0; i < 7; i++) {
        sum += b * cloudPhase(cosTheta, c) * exp(-od * a);
        a *= CLOUD_MS_FADE;
        b *= keep;
        c *= 0.60;
    }
    return sum;
}
float cloudScatterIntegral(float od, float cosTheta) { return cloudOctaves(od, cosTheta, CLOUD_MS_KEEP); }

// Aerial perspective between the camera and a point at distance d (m) reached with direction rd
vec3 cloudAerialTransmittance(vec3 rd, float d) {
    float h0 = max(CLOUD_CAM.y - CLOUD_SEA, 0.0) * 0.001;
    float h1 = max(h0 + rd.y * d * 0.001, 0.0) + d * d * 1e-6 / (2.0 * ATM_RG);
    float dk = d * 0.001;
    float dh = h1 - h0;
    float fR = abs(dh) < 1e-3 ? exp(-h0 / ATM_HR) : ATM_HR * (exp(-h0 / ATM_HR) - exp(-h1 / ATM_HR)) / dh;
    float fM = abs(dh) < 1e-3 ? exp(-h0 / ATM_HM) : ATM_HM * (exp(-h0 / ATM_HM) - exp(-h1 / ATM_HM)) / dh;
    return exp(-(ATM_RAYLEIGH * fR + (ATM_MIE_SCA + ATM_MIE_ABS) * fM) * dk);
}

#include "/lib/cumulus.glsl"

// ------------------------------------------------------------------------------------------------
// High layers (single sample sheets)
// ------------------------------------------------------------------------------------------------
// The curl of a noise field: a divergence-free "flow" that swirls instead of bunching up.
vec2 curlNoise(vec2 x) {
    const float e = 0.11;
    float n1 = noise2(x + vec2(0.0, e));
    float n2 = noise2(x - vec2(0.0, e));
    float n3 = noise2(x + vec2(e, 0.0));
    float n4 = noise2(x - vec2(e, 0.0));
    return vec2(n1 - n2, n4 - n3) / (2.0 * e);
}
// Cirrus: ice, seven kilometres up. From the ground it is hardly a cloud at all: soft tufts, combed a little by the wind, that take the edge off the blue here and there. (It
// was drawn with a brush once, in long strokes that hooked and curled. They were the first thing one saw in the sky, and the last thing that belonged there)
float cirrusDensity(vec2 xz, Weather w) {
    vec2 q = (xz + CLOUD_WIND.xz * gCloudTime * 2.4) / 21000.0;
    float field = noise2(q * 0.9 + 5.0) * 0.50 + noise2(q * 2.1 + 23.0) * 0.32 + noise2(q * 4.7 + 47.0) * 0.18;
    float thr = mix(0.80, 0.47, w.cirrus);
    float body = smoothstep(thr, thr + 0.24, field);
    if (body <= 0.0) return 0.0;
    vec2 wd = normalize(CLOUD_WIND.xz + vec2(1e-4, 0.0));
    vec2 s = vec2(dot(q, wd), dot(q, vec2(-wd.y, wd.x)));
    s += curlNoise(q * 1.3 + 2.0) * 0.055 + curlNoise(q * 5.1 + 9.0) * 0.016;
    float tuft = noise2(s * vec2(6.3, 14.0) + 11.0) * 0.40 + noise2(s * vec2(14.0, 35.0) + 37.0) * 0.28 + noise2(s * vec2(31.0, 83.0) + 71.0) * 0.19 + noise2(s * vec2(67.0, 190.0) + 5.0) * 0.13;
    float veil = smoothstep(0.30, 0.75, noise2(s * vec2(2.1, 4.6) + 91.0) * 0.6 + noise2(q * 6.0 + 31.0) * 0.4);
    return saturate(body * (0.07 * veil + 0.46 * smoothstep(0.40, 0.80, tuft) * (0.30 + 0.70 * veil)));
}
// The even grey sheet that hangs above a rain deck
float veilDensity(vec2 xz, Weather w) {
    vec2 q = (xz + CLOUD_WIND.xz * gCloudTime * 1.6) / 5200.0;
    float n = noise2(q * 0.75 + 41.0) * 0.6 + noise2(q * 1.9 + 9.0) * 0.4;
    // (over a shower it is torn too: where it lies, the gaps in the deck below are white, where it does not they are blue)
    // (it closes the gaps when the deck is there, not before)
    return w.wet * smoothstep(0.28, 0.80, w.wet) * (0.75 + 0.5 * n) * mix(smoothstep(0.36, 0.60, n), 1.0, w.storm);
}

// ------------------------------------------------------------------------------------------------
// Main march.  Returns rgb = radiance added by the clouds (already attenuated by the air in front,
// and carrying the sky that the air in front of them would have added), a = transmittance.
// 'skyBehind' is the clear sky radiance in this direction. 'tLimit' (cloud space metres) is where
// the ray ends on something solid, 1e9 for open sky.
// ------------------------------------------------------------------------------------------------
vec4 renderClouds(vec3 rd, vec3 skyBehind, CloudLight cl, Weather w, float dither, int steps, int lightSteps, float tLimit) {
    vec3 scatter = vec3(0.0);
    float T = 1.0;
    float cosTheta = dot(rd, cl.lightDir);
    float tMean = 0.0;
    float tWeight = 0.0;

    // ---------------------------------------------------------------- cumulus (volume)
    vec2 seg = shellSegment(rd, CLOUD_SHELL_BASE, CLOUD_TOP_ALT + CLOUD_LIFT * 0.85 + CLOUD_JITTER);
    // (the cumulus of a fair day and a rain deck are two different things: cumulus.glsl draws the first, the loop below the second. For the few seconds in which the one turns into the other
    // both are drawn, and laid over each other. Every ray used to pick one of them by lot, and as long as it lasted the sky was full of white specks)
    float deckShare = smoothstep(0.0, 0.65, w.wet), fairT = 1.0, fairMean = 0.0, fairWeight = 0.0;
    vec3 fairScatter = vec3(0.0);
#ifdef CLOUD_FAIR_DECK
    deckShare = 1.0;
#endif
    if (deckShare < 1.0) {
        vec2 fs = shellSegment(rd, CLOUD_BASE_ALT, w.upper > 0.30 ? max(CU_LOW_ROOF, CU_UP_ROOF) : CU_LOW_ROOF);      // (its towers stand higher than the deck, and over them is another storey)
        if (fs.y > fs.x && fs.x < CLOUD_MAX_DIST) marchCumulus(rd, cosTheta, cl, w, dither, steps, lightSteps, fs.x, min(min(fs.y, CLOUD_MAX_DIST), tLimit), fairScatter, fairT, fairMean, fairWeight);
    }
    if (deckShare > 0.0 && seg.y > seg.x && seg.x < CLOUD_MAX_DIST) {
        // (What comes in is the deck as it will be, dark and heavy, more and more of it. Something halfway between a fair cloud and a rain deck is a thin white sheet with the sun on it, and so the sky
        // grew pale like milk before it grew dark. When a storm comes up it only ever grows darker)
        Weather wd = w;
        if (deckShare < 1.0) wd.wet = max(w.wet, 0.62);                       // (with the low field, or the old cumulus, this loop draws the fair sky as well: there it stays as fair as it is)
        float t0 = seg.x;
        float t1 = min(min(seg.y, CLOUD_MAX_DIST), tLimit);
        // Steps grow geometrically with distance (constant angular detail). Empty air is crossed with
        // big strides on the cheap density; on entering a cloud we back up and walk it with fine steps.
        float ratio = (t1 + 400.0) / (t0 + 400.0);
        float grow = pow(ratio, 1.0 / float(steps)) - 1.0;
        // (the blue that the shade on the ground is given would be laid on a sky that is blue already: half of it is enough up here)
        vec3 cloudTint = mix(gShadeTint, vec3(1.0), 0.55 * gGolden);
        vec3 ambUp = shIrradiance(cl.skySH, vec3(0.0, 1.0, 0.0)) * cloudTint;
        vec3 ambSide = shIrradiance(cl.skySH, normalize(vec3(-rd.x, 0.25, -rd.z))) * cloudTint;
        float t = t0;
        float coarse = (t + 400.0) * grow;
        t += coarse * dither;
        bool inside = false;
        int empty = 0;
        int budget = steps * 2;
        for (int i = 0; i < budget; i++) {
            if (t >= t1) break;
            coarse = (t + 400.0) * grow;
            vec3 p = rd * t, hp;
            float hh, hm, form = cloudShape(p, wd, hh, hp, hm);
            if (!inside) {
                if (form > 0.0) {
                    inside = true;
                    empty = 0;
                    t = max(t - coarse * 0.75, t0);       // we may have stepped over the boundary
                    continue;
                }
                t += coarse;
                continue;
            }
            float dt = coarse * 0.34;
            float d = cloudErode(form, p, hh, hp, hm, wd, true);
            if (d > 0.0) {
                empty = 0;
                float sag = gCloudSag, lowest = gCloudFloor, massHere = gCloudMass;
                float alt = cloudAltitude(p);
                float h = saturate((alt - CLOUD_BASE_ALT) / (CLOUD_TOP_ALT - CLOUD_BASE_ALT));
                float layerH = CLOUD_TOP_ALT - CLOUD_BASE_ALT;
#ifdef CLOUD_LOW_LAYER
                if (gCloudLow > 0.5) {
                    h = saturate((alt - CLOUD_LOW_BASE_ALT) / (CLOUD_LOW_TOP_ALT - CLOUD_LOW_BASE_ALT));
                    layerH = CLOUD_LOW_TOP_ALT - CLOUD_LOW_BASE_ALT;
                }
#endif
                float sigma = d * CLOUD_SIGMA;
                // (in a rain deck the two long marches towards sun and zenith are replaced by arithmetic)
                float deck = smoothstep(0.35, 0.60, wd.wet);
                vec2 dd = deck > 0.0 ? deckDepths(h, massHere, wd, cl.lightDir) : vec2(0.0);
                float od = dd.x;
#ifdef CLOUD_FAIR_DECK
                od = mix(deck < 1.0 ? cloudLightDepth(p, cl.lightDir, wd, dither, lightSteps) : 0.0, dd.x, deck);
#endif
                // local sun elevation (the planet curves away under distant clouds)
                float muL = cl.lightDir.y + dot(cl.lightDir.xz, p.xz) / PLANET_RADIUS;
                vec3 irr = cl.lightIrr * atmLightTransmittance(ATM_RG + alt * 0.001, muL);
                // dark creases facing the light: light has not scattered enough yet ("powder")
                float powder = 1.0 - exp(-(od * 2.2 + d * 2.0));
                float powderMix = mix(1.0, powder, 0.60 * saturate(0.55 - cosTheta * 0.5));
                vec3 direct = irr * cloudScatterIntegral(od, cosTheta) * powderMix * 3.3;
                // light that had to soak through a lot of cloud has mingled with the light of the sky:
                // at sunset only the rims burn, the bodies turn to slate and violet. (Not the blue of the shade times
                // an orange sun: that goes teal, a colour no cloud has. Deep inside, the hue is the slate's own)
                {
                    float soak = 1.0 - exp(-od * 0.28);
                    vec3 deep = direct * gShadeTint * gShadeTint * 0.78;
                    vec3 slate = luminance(direct) * vec3(0.78, 0.86, 1.10) * 0.60;
                    direct = mix(direct, mix(deep, slate, gGolden), soak);
                }
                // Sky light: the open sky above, minus what the cloud overhead keeps for itself (in
                // octaves again, light that scatters its way down). This is what paints the shaded
                // body of a cloud in the colour of the sky, and what leaves a thick base grey.
                float odUp = dd.y;
#ifdef CLOUD_FAIR_DECK
                odUp = mix(deck < 1.0 ? cloudSkyDepth(p, wd) : 0.0, dd.y, deck);
#endif
                float skyVis = (exp(-odUp) + 0.5 * exp(-odUp * 0.30) + 0.25 * exp(-odUp * 0.09)) * (1.0 / 1.75);
                // ... a little from the side we look at, and the ground glowing up into the base
                float below = d * h * layerH * CLOUD_SIGMA;
                // (under a closed sky there is neither a bright horizon nor a sunlit ground to fill in)
                float relief = 1.0;
                // (lobes that hang out of the underside catch light from all around, the folds between them do not)
                if (wd.wet < 0.5) relief = mix(1.0, 0.70 + 0.52 * sag, (1.0 - smoothstep(0.02, 0.16, h - lowest)) * (1.0 - 2.0 * wd.wet));
                // what lies round about: 0, 1 a little behind and a little before this spot, as the light of the rim comes; 2, 3 on the way to the lightning
                vec3 rim = normalize(vec3(cl.lightDir.x + 1e-3, -0.30 * length(cl.lightDir.xz) - 0.06, cl.lightDir.z)), toS = gStrikePos * CLOUD_SCALE - p;
                float rS = length(toS), sides = 0.0, occ = 0.0;
                vec3 sd = toS / max(rS, 1.0);
                for (int k = wd.wet > 0.0 ? 0 : 2; k < (gStrike > 0.01 ? 4 : 2); k++) {
                    float hA, mA;
                    vec3 wA, pA = p + (k < 2 ? rim * (k == 0 ? -60.0 : 60.0) : sd * (k == 2 ? min(60.0, rS * 0.4) : min(200.0, rS * 0.7)));
                    float lA = cloudShape(pA, wd, hA, wA, mA);
                    if (k < 2) sides += k == 0 ? lA : -lA;
                    else occ += cloudErode(lA, pA, hA, wA, mA, wd, k == 2) * (k == 2 ? 70.0 : 150.0);
                }
                if (wd.wet > 0.0) {
                    // Beneath a storm the light comes in low, from the paler rim of the sky: it catches
                    // the lobes that face it and leaves their far sides and the creases dark.
                    float face = saturate(0.30 + sides * mix(0.95, 1.15, wd.storm));
                    relief = mix(relief, mix(0.30, 0.14, wd.storm) + mix(1.15, 1.65, wd.storm) * face * face, wd.wet);
                }
                vec3 ambient = ambUp * (skyVis + 0.075 * wd.wet) * relief
                             + ambSide * 0.30 * exp(-d * 0.5) * (1.0 - 0.65 * wd.wet) * relief
                             + cl.groundBounce * 0.55 * exp(-below * 0.3) * (1.0 - 0.88 * wd.wet);
                if (gStrike > 0.01) {
                    // Lightning inside the cloud: a hot core and a wide glow that soaks through the mass,
                    // with the lumps in between standing dark against it.
                    occ *= CLOUD_SIGMA;
                    float through = 0.62 * exp(-occ * 0.30) + 0.30 * exp(-occ * 0.07) + 0.08;
                    float r2 = sqr(rS / CLOUD_SCALE);
                    ambient += STRIKE_COLOR * gStrike * through * (5.5 / (1.0 + r2 / 3600.0) + 1.7 / (1.0 + r2 / 70000.0) + 0.06);
                }
                // drops swallow a little light at every bounce: wet clouds are grey through and through
                // (a thunderstorm is kilometres of cloud deep: what reaches its underside is a fraction of what reaches a rain deck,
                // and noon under it looks like dusk)
                vec3 S = (direct * mix(1.0, 0.72 - 0.47 * wd.storm, wd.wet) * mix(1.0, relief, 0.6) + ambient * mix(1.0, 0.80 - 0.49 * wd.storm, wd.wet)) * sigma;
                // and the water of a storm kilometres deep drinks the red end first: the light that gets through it is
                // blue-green (why storm light can look green, Bohren)
                S *= mix(vec3(1.0), vec3(0.84, 0.95, 1.0), wd.storm);
                // (the heavy cells of a shower are a kilometre of cloud deep: their bases are dark, darker than the thin deck
                // between them and much darker than the torn edges where the sun comes in)
                if (wd.wet > 0.0) {
                    float heavyHere = sqrt(saturate((massHere - deckThin(wd)) / (1.0 - deckThin(wd))));
                    S *= 1.0 - 0.42 * heavyHere * wd.wet * (1.0 - wd.storm) * (1.0 - smoothstep(0.10, 0.45, h));
                }
                float Tstep = exp(-sigma * dt);
                scatter += T * (S - S * Tstep) / sigma;
                tMean += t * T * (1.0 - Tstep);
                tWeight += T * (1.0 - Tstep);
                T *= Tstep;
                if (T < 0.010) { T = 0.0; break; }
            } else {
                empty++;
                if (empty > 5) inside = false;
            }
            t += dt;
        }
    }
    if (deckShare < 1.0) {
        scatter = mix(fairScatter, scatter, deckShare); T = mix(fairT, T, deckShare);
        tMean = mix(fairMean, tMean, deckShare); tWeight = mix(fairWeight, tWeight, deckShare);
    }
    // aerial perspective on the cumulus: fade into the air in front of them
    if (tWeight > 1e-5) {
        float d = tMean / tWeight;
        vec3 Tap = cloudAerialTransmittance(rd, d);
        float far = smoothstep(CLOUD_MAX_DIST * 0.72, CLOUD_MAX_DIST, d);
        Tap *= 1.0 - far;
        scatter = scatter * Tap + skyBehind * (1.0 - Tap) * (1.0 - T);
    }

    // ---------------------------------------------------------------- thin sheets, from below upwards: the veil above a rain deck (no blue shows
    // through its gaps) and cirrus. (layer 0: veil, 1: cirrus)
    if (T > 0.01 && tLimit > 1e8) {
        for (int layer = 0; layer < 2; layer++) {
#ifndef CLOUD_HIGH_LAYER
            if (layer == 1) break;
#endif
            if (layer == 0 && w.wet <= 0.0) continue;
            float alt = layer == 0 ? VEIL_ALT : CIRRUS_ALT;
            vec2 r = shellRoots(rd, alt);
            if (r.y < r.x) continue;
            float t = CLOUD_CAM.y < alt ? r.y : r.x;
            if (t <= 0.0 || t > 160000.0) continue;
            vec2 g = shellRoots(rd, 62.0);
            if (g.y >= g.x && g.x > 0.0 && g.x < t) continue;
            vec3 p = rd * t;
            vec2 xz = p.xz + CLOUD_CAM.xz;
            float dens = layer == 0 ? veilDensity(xz, w) : cirrusDensity(xz, w);
            // (right before the disc it is burnt away: near the horizon the flakes are drawn out to lines, and a sun with stripes is no sun)
            if (layer != 0) dens *= 1.0 - 0.96 * smoothstep(0.99700, 0.99930, cosTheta);
            if (dens <= 0.0) continue;
            // slant path through a thin sheet
            float slant = min(1.0 / max(abs(rd.y + t / PLANET_RADIUS * length(rd.xz)), 0.08), 6.0);
            float od = dens * (layer == 0 ? 1.20 : 0.30) * slant;
            float muL = cl.lightDir.y + dot(cl.lightDir.xz, p.xz) / PLANET_RADIUS;
            // (how much the light comes in from beside and below: between the flakes there is room, and it gets in there)
            float sheetLow = 1.0 - smoothstep(0.06, 0.34, muL);
            float Ts = exp(-od);
            vec3 irr = cl.lightIrr * atmLightTransmittance(ATM_RG + alt * 0.001, muL);
            float selfShadow = exp(-dens * (layer == 0 ? 1.6 : 0.5) / max(abs(muL), 0.12) * 0.5);
            // (a low sun does not have to go through a sheet of flakes from above: it strikes them on their flanks and on their undersides, which are the sides we see)
            if (layer != 0) selfShadow = mix(selfShadow, exp(-dens * 0.45), sheetLow);
            float phaseSheet = mix(phaseHG(cosTheta, layer == 0 ? 0.55 : 0.42), 1.0 / (4.0 * PI), 0.5);
            vec3 direct = irr * phaseSheet * exp(-dens * (layer == 0 ? 0.9 : 0.25)) * selfShadow
                        * (layer == 0 ? 3.4 : 2.6);
            // (right beside the sun a sheet would be white paper: it shines there, but it keeps its flakes and its gold)
            if (layer != 0) direct /= 1.0 + 0.95 * max(luminance(direct) - 0.55, 0.0);
            vec3 ambient = shIrradiance(cl.skySH, vec3(0.0, 1.0, 0.0)) * 0.9;
            vec3 S = (direct + ambient) * (1.0 - Ts);
            vec3 Tap = cloudAerialTransmittance(rd, t);
            Tap *= 1.0 - smoothstep(90000.0, 160000.0, t);
            scatter += T * (S * Tap + skyBehind * (1.0 - Tap) * (1.0 - Ts));
            T *= Ts;
        }
    }
    return vec4(scatter, T);
}

// ------------------------------------------------------------------------------------------------
// Temporal upscaling. Only one pixel of every CLOUD_UPSCALE x CLOUD_UPSCALE block is marched per
// frame; the block is walked in an ordered-dither sequence and a full resolution history fills in
// the rest. Sharp clouds for a fraction of the cost.
// ------------------------------------------------------------------------------------------------
ivec2 cloudSubpixel(int frame) {
#if CLOUD_UPSCALE == 1
    return ivec2(0);
#elif CLOUD_UPSCALE == 2
    int i = (frame + (frame >> 2)) & 3;             // (a turn further every four frames, or each of the four would always meet the same shakes of the camera)
    return ivec2((i == 1 || i == 2) ? 1 : 0, (i == 1 || i == 3) ? 1 : 0);
#elif CLOUD_UPSCALE == 3
    const ivec2 order[9] = ivec2[9](
        ivec2(1, 1), ivec2(0, 0), ivec2(2, 2), ivec2(2, 0), ivec2(0, 2), ivec2(1, 0), ivec2(1, 2), ivec2(0, 1), ivec2(2, 1));
    return order[frame % 9];
#else
    const ivec2 order[16] = ivec2[16](
        ivec2(0, 0), ivec2(2, 2), ivec2(2, 0), ivec2(0, 2), ivec2(1, 1), ivec2(3, 3), ivec2(3, 1), ivec2(1, 3),
        ivec2(1, 0), ivec2(3, 2), ivec2(3, 0), ivec2(1, 2), ivec2(0, 1), ivec2(2, 3), ivec2(2, 1), ivec2(0, 3));
    return order[frame & 15];
#endif
}

// ------------------------------------------------------------------------------------------------
// Cloud shadow map (written by prepare into the atlas, read everywhere)
// Stores the direct light transmittance for a ray leaving sea level (y = 63) towards the light.
// ------------------------------------------------------------------------------------------------
const float CSHAD_RANGE = 4096.0;      // half extent in blocks
const float CSHAD_TEXEL = 2.0 * CSHAD_RANGE / 512.0;

vec2 cloudShadowCenter() {
    return floor(cameraPosition.xz / CSHAD_TEXEL) * CSHAD_TEXEL;
}
// light direction used for the projection: never flatter than ~4 degrees
vec3 cloudShadowDir(vec3 L) {
    L.y = max(L.y, 0.07);
    return normalize(L);
}
// A thick cloud still lets a good deal of diffuse light through (a storm cloud does not). And when the sun
// is low it shines in underneath the clouds: evenings would lose their light if every cloud between
// here and the horizon counted in full.
#ifndef CLOUD_LEAK
#define CLOUD_LEAK 0.10
#endif
float cloudShadowFloor(vec3 L) {
    // Under a thick cloud the disc of the sun is gone: what is left is the sky, and the little that soaks through (a cumulus thirty to sixty
    // scattering lengths deep passes 1 / (1 + 0.11 od): 13 to 23 %). That is the light of a real summer day, half the land in the sun and half in the
    // cool shade of a cloud, with a long, gentle step between the two
    float floorNow = mix(CLOUD_LEAK + 0.06, CLOUD_LEAK, smoothstep(0.06, 0.36, L.y));
    // (by night a moonlit land is worth more than a correct one)
    float f = mix(mix(0.40, floorNow, gDayFactor), 0.05, rainStrength);
    return saturate(1.0 - (1.0 - f) * CLOUD_SHADOW_STRENGTH);
}
// How much of the solar disc itself is left to see, given the value of cloudShadow()
float cloudBeam(float s) {
    float f = cloudShadowFloor(cloudShadowDir(gLightDir));
    return saturate((s - f) / (1.0 - f));
}
// worldXZ in blocks
float computeCloudShadow(vec2 worldXZ, vec3 L, Weather w) {
    L = cloudShadowDir(L);
    vec3 cam = CLOUD_CAM;
    float t0 = (CLOUD_BASE_ALT - CLOUD_SEA) / L.y;
    float t1 = (CLOUD_TOP_ALT + CLOUD_LIFT * 0.5 + CLOUD_JITTER * 0.5 - CLOUD_SEA) / L.y;
    const int N = 16;
    float dt = (t1 - t0) / float(N);
    float od = 0.0;
    vec3 origin = vec3(worldXZ.x * CLOUD_SCALE - cam.x, CLOUD_SEA - cam.y, worldXZ.y * CLOUD_SCALE - cam.z);
    float deckShare = smoothstep(0.0, 0.65, w.wet);
#if defined CLOUD_LOW_LAYER || defined CLOUD_OLD_CUMULUS
    deckShare = 1.0;
#endif
    if (deckShare > 0.0) {
        Weather wd = w;
        if (deckShare < 1.0) wd.wet = max(w.wet, 0.62);                       // (the deck that is seen, see renderClouds)
        for (int i = 0; i < N; i++) {
            vec3 p = origin + L * (t0 + (float(i) + 0.5) * dt);
            od += cloudDensity(p, wd, i % 2 == 0);
        }
        od *= dt * deckShare;
    }
    if (deckShare < 1.0)
        od += (cuShadowDepth(origin, L, w) + cuUpperDepth(origin.xz, CLOUD_SEA, L, w)) / CLOUD_SIGMA * (1.0 - deckShare);
#ifdef CLOUD_LOW_LAYER
    {
        float l0 = (CLOUD_LOW_BASE_ALT - CLOUD_SEA) / L.y, l1 = (CLOUD_LOW_TOP_ALT + 42.0 - CLOUD_SEA) / L.y;
        const int NL = 6;
        float dl = (l1 - l0) / float(NL);
        float odL = 0.0;
        for (int i = 0; i < NL; i++) odL += cloudDensity(origin + L * (l0 + (float(i) + 0.5) * dl), w, i % 2 == 0);
        od += odL * dl;
    }
#endif
    od *= CLOUD_SIGMA;
    // (a thin rim lets some sun through, and the step from sun to shade is wide: the edge of a cloud is a slope of thinning mist)
    // (the thin deck between the cells of a shower is a veil: a pale, watery sun comes through it and the land keeps soft
    // shadows; only the heavy cells and a thunderstorm put it out)
    float T = exp(-max(od - mix(0.35, 0.0, w.wet), 0.0) * 0.80 * mix(1.0, 0.33, w.wet * (1.0 - w.storm)));
    if (w.wet > 0.0) T *= exp(-veilDensity((origin + L * ((VEIL_ALT - CLOUD_SEA) / L.y)).xz + cam.xz, w) * 0.9);
#ifdef CLOUD_HIGH_LAYER
    T *= exp(-cirrusDensity((origin + L * ((CIRRUS_ALT - CLOUD_SEA) / L.y)).xz + cam.xz, w) * 0.28);
#endif
    return mix(cloudShadowFloor(L), 1.0, T);
}
// p: camera-relative position in blocks. Returns the fraction of direct light that gets through the clouds.
float cloudShadow(vec3 p, vec3 L) {
#if defined CLOUDS && defined CLOUD_SHADOWS
    L = cloudShadowDir(L);
    float y = p.y + cameraPosition.y;
    // The map holds whole columns of cloud. Inside the layer only the part above a point counts: take the column where it
    // starts and let it lighten towards the top. (Not "everything above the base is in the sun": under a rain deck that lit
    // the air as if the deck were not there, in steps wherever the samples of a ray crossed the base)
    float above = saturate((y - CLOUD_ALTITUDE) / CLOUD_THICKNESS);
    if (above >= 1.0) return 1.0;
    y = min(y, CLOUD_ALTITUDE);
    vec2 q = p.xz + cameraPosition.xz - L.xz * ((y - CLOUD_SEA) / L.y);
    vec2 uv = (q - cloudShadowCenter()) / (2.0 * CSHAD_RANGE) + 0.5;
    float edge = minOf(min(uv, 1.0 - uv));
    if (edge <= 0.0) return 1.0;
    float s = atlasSample(REGION_CSHAD, uv).r;
    return mix(mix(1.0, s, smoothstep(0.0, 0.06, edge)), 1.0, above * above);
#else
    return 1.0;
#endif
}

#endif // ALV_CLOUDS

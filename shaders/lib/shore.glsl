#ifndef ALV_SHORE
#define ALV_SHORE

/*
    Surf. Swell comes in from the open sea, each train of waves from a direction of its own. Where the water gets shallow
    it slows down and turns towards the beach, the next crest catches up, the water piles up, falls over itself, rolls on
    as white water and runs up the sand as a thin sheet, which sinks back and leaves it dark. What lies in the lee of the
    land stays calm. Nothing of this is ever out of step: the sheet on the sand is the same crest, still running.

    What a shader has to know for that is where the coast is. The map of the blocks around the camera (lib/voxel.glsl)
    tells which columns end in water and how deep it is; four compute passes a frame (shadowcomp_shore) turn that into a
    chart, one cell per block, three pages one above the other:

     0  r  distance to the waterline in blocks, > 0 on the water, < 0 on land (a smooth field)
        g  how open the water is: the farthest one can get from land here, a little less the farther away that place lies.
           A pond has 4, a river 8, a lake 20, the sea 60 - waves grow with it, and small waters have none
        b  world height of the water + 1000, negative on land (there: of the nearest water)
        a  1 the land behind the waterline is level with the water: a beach  .. 0 it stands higher: a wall
     1  rgb  how much of each of the three swells gets here, 0..1: they grow with the distance they have run over open
             water, land takes them away and they only slowly close again behind it
        a  depth of the water, smoothed
     2  r  depth of the water, as it is    g, b  1 where a boat floats, and around it (as it is, smoothed in time)
        a  1 nothing is known of this place: it goes on like the one before it

    Everything else is a pure function of that chart and of time, so the geometry of the water, its shading, its foam and
    the wet sand all tell the same story.

    Needs common, noise, voxel (only its layout), and nearSea (water.glsl).
*/

#if defined SHORE_WAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
    #define SHORE_ON
#endif

const int   SHORE_N      = 192;          // blocks (must match shaders.properties and VOX_SIZE)
const int   SHORE_PAGES  = 3;
const float SHORE_LAMBDA = 6.0;          // blocks: how far the smoothing of the distance field reaches

// ---- the three swells. Their wave vectors are whole numbers of cycles per 4096 blocks, which is where the coordinates
// wrap around; the period follows from the speed of 5.5 blocks a second over deep water
const vec2  SWELL_K[3]   = vec2[3](vec2(118.0, 31.0), vec2(-94.0, 99.0), vec2(-34.0, -126.0));
const vec2  SWELL_DIR[3] = vec2[3](vec2(0.967180, 0.254090), vec2(-0.688559, 0.725184), vec2(-0.260522, -0.965466));
const float SWELL_P[3]   = float[3](6.1042, 5.4552, 5.7064);
const float SURF_C0   = 5.5;             // speed over deep water, blocks per second
const float SURF_CS   = 2.6;             // ... and at the waterline
const float SURF_K    = 0.55;            // the square of the speed grows by twice this with every block: an even slope
const float SURF_DEEP = (SURF_C0 * SURF_C0 - SURF_CS * SURF_CS) / (2.0 * SURF_K);     // from here on a wave feels no bottom

#if defined SHORE_ON && !defined SHORE_WRITER
uniform sampler2D shoreTexA;
uniform bool isRiding;                   // (Iris 1.10 and newer, elsewhere it stays false)
uniform vec3 relativeEyePosition;        // camera minus the player's eyes
uniform sampler2D foamTex;               // tools/gen_foam.py
const float FOAM_SLOPE = 8.0;
#ifndef ALV_ATMOSPHERE
uniform sampler2D colortex4;
#endif

// Which swell matters on this stretch of coast (prepare, STATE_SURF): one of them leads, the others only murmur
vec3 swellShare() { return texelFetch(colortex4, ivec2(297, 512), 0).rgb; }
// and whether there is a coast within sight at all. In a wood, a town, a cave there is none: then nothing here needs to be worked out, for no pixel (it was a sixth of a frame)
bool surfNear() { return texelFetch(colortex4, ivec2(297, 512), 0).a > 0.9; }

vec4 shoreTexel(vec2 xz) { return texelFetch(shoreTexA, clamp(ivec2(floor(xz + cameraPositionFract.xz)) + SHORE_N / 2, ivec2(0), ivec2(SHORE_N - 1)), 0); }
vec4 shorePage(vec2 xz, int page) {
    vec2 p = clamp((xz + cameraPositionFract.xz) / float(SHORE_N) + 0.5, 0.5 / float(SHORE_N), 1.0 - 0.5 / float(SHORE_N));
    return textureLod(shoreTexA, vec2(p.x, (p.y + float(page)) / float(SHORE_PAGES)), 0.0);
}
// distance to the waterline (B-spline: no corners), x/z relative to the eye
float shoreDistance(vec2 xz) {
    vec2 p = clamp(xz + cameraPositionFract.xz + float(SHORE_N / 2) - 0.5, vec2(2.0), vec2(float(SHORE_N) - 4.0));
    vec2 i = floor(p), f = p - i, f2 = f * f, f3 = f2 * f;
    vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0, w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0, w3 = f3 / 6.0, w2 = 1.0 - w0 - w1 - w3;
    vec2 g0 = w0 + w1, g1 = w2 + w3;
    const vec2 S = 1.0 / vec2(float(SHORE_N), float(SHORE_N * SHORE_PAGES));
    vec2 c0 = (i - 0.5 + w1 / g0) * S, c1 = (i + 1.5 + w3 / g1) * S;
    return g0.y * (g0.x * textureLod(shoreTexA, vec2(c0.x, c0.y), 0.0).r + g1.x * textureLod(shoreTexA, vec2(c1.x, c0.y), 0.0).r)
         + g1.y * (g0.x * textureLod(shoreTexA, vec2(c0.x, c1.y), 0.0).r + g1.x * textureLod(shoreTexA, vec2(c1.x, c1.y), 0.0).r);
}
// 1 well inside the chart .. 0 at its border
float shoreFade(vec2 xz) { return 1.0 - smoothstep(float(SHORE_N / 2) - 26.0, float(SHORE_N / 2) - 6.0, maxOf(abs(xz))); }
vec2 shoreWorld(vec2 xz) { return eyePlace().xz + xz; }                 // (whole waves fit into 4096 blocks, and so into the 16384 after which it begins again)

// 0 for ponds, streams and the lake in a park .. 1 for a harbour, a great river, the sea. (xz: from the eye. Beyond the chart its border speaks for what lies behind)
float broadWater(vec2 xz) { return smoothstep(23.0, 34.0, shorePage(xz, 0).g); }

// 0 for ponds and rivers .. 1 for the sea
float surfSize(float open) {
    open = max(open, 44.0 * nearSea * smoothstep(13.0, 24.0, open));                 // (a strait between islands is still the sea)
    return smoothstep(9.0, 40.0, open);
}
// height of a full grown crest, blocks
float surfTall(float size) {
    return mix(0.16, 1.25, size * size) * (1.0 + 0.30 * rainStrength + 0.35 * thunderStrength * rainStrength) * SHORE_WAVE_HEIGHT;
}

// ------------------------------------------------------------------------------------------------ a place near the coast
struct Shore {
    float d;                 // blocks to the waterline, < 0 on land
    vec2  n;                 // towards the land; shorter than 1 where two coasts pull at it
    float size;              // 0 pond .. 1 sea
    float beach;             // 1 the land is level with the water .. 0 it is a wall
    float depth;             // blocks of water
    vec3  swell;             // how much of each swell gets here
    vec2  w;                 // position in the world, wrapped
};
Shore shoreAt(vec2 xz) {
    Shore s;
    s.d = shoreDistance(xz) - 0.5;
    vec2 g = 0.5 * vec2(shoreDistance(xz + vec2(1.0, 0.0)) - shoreDistance(xz - vec2(1.0, 0.0)), shoreDistance(xz + vec2(0.0, 1.0)) - shoreDistance(xz - vec2(0.0, 1.0)));
    s.n = -g / max(length(g), 0.5);
    vec4 c = shorePage(xz + s.n * min(s.d, 0.0), 0);
    s.size = surfSize(c.g);
    s.beach = smoothstep(0.35, 0.80, c.a);
    vec4 q = shorePage(xz - s.n * max(2.2 - s.d, 0.0), 1);                           // (the cells on land know nothing of the sea)
    s.swell = q.rgb;
    s.depth = q.a;
    s.w = shoreWorld(xz);
    return s;
}

// ------------------------------------------------------------------------------------------------ how the swell arrives
float surfSpeed(float d) { return min(sqrt(SURF_CS * SURF_CS + 2.0 * SURF_K * max(d, 0.0)), SURF_C0); }
// Seconds a crest has lost, d blocks from the shore, against one that never left deep water. By Snell's law, for an even
// slope; a: cosine of the angle between its course out at sea and the straight way to the land
float swellDelay(float d, float a) {
    if (d >= SURF_DEEP) return 0.0;
    d = max(d, 0.0);
    float s = sqrt(max(1.0 - a * a, 1e-3)), c = surfSpeed(d), q = s * c / SURF_C0;
    float out_ = 0.5 * SURF_C0 * (sqrt(max(1.0 - s * s, 0.0)) + asin(min(s, 0.99999)) / s);
    float here = 0.5 * (c * sqrt(1.0 - q * q) + asin(q) * SURF_C0 / s);
    return (out_ - here) / SURF_K - a * (SURF_DEEP - d) / SURF_C0;
}
// and the way it goes by then (unit vector)
vec2 swellCourse(float d, vec2 n, float a, vec2 dir) {
    if (d >= SURF_DEEP) return dir;
    vec2 v = dir - n * a + n * sqrt(max(sqr(SURF_C0 / surfSpeed(d)) - 1.0 + a * a, 0.0));
    return v / max(length(v), 1e-4);
}
// No two waves are alike, and none is as long as the coast. x: how strong this one is here (it has gaps and peaks, and
// waves come in sets: a few small ones, then the big ones), y: by how much of a period it is late here
vec2 swellCrest(int k, float i, vec2 w) {
    vec2 o = vec2(hash11(i * 0.317 + float(k) * 7.1 + 5.0), hash11(i * 0.731 + float(k) * 3.3 + 9.0)) * 251.0;
    float set = 0.80 + 0.20 * sin(i * 0.86 + float(k) * 2.0);
    float part = noise2(w * 0.026 + o) * 0.82 + noise2(w * 0.071 + o.yx) * 0.18;
    return vec2(set * mix(0.34, 1.22, smoothstep(0.22, 0.64, part)),
                (noise2(w * 0.034 + o.yx + 31.0) - 0.5) * 0.19 + (noise2(w * 0.12 + o) - 0.5) * 0.03);
}

// ------------------------------------------------------------------------------------------------ up the beach
// The front of a wave reaches the sand with the speed it has, and from then on it is only slowed down, evenly, like a ball
// that rolls up a ramp; the way back starts from rest and takes longer.  R: how far it will get, blocks
// -> x: first speed, y: seconds up, z: seconds back
vec3 surfRun(float R) {
    float v = clamp(sqrt(2.3 * R), 1.3, 3.3), up = 2.0 * R / v;
    return vec3(v, up, 1.05 * up + 0.4);
}
// blocks between a crest and the waterline, tau seconds after it got there (before that tau < 0); on the sand < 0
float surfCrest(float tau, float R, vec3 run) {
    if (tau <= 0.0) return (SURF_CS - 0.5 * SURF_K * tau) * -tau;
    if (tau < run.y) return -run.x * tau * (1.0 - tau / (2.0 * run.y));
    return -R * (1.0 - pow(min((tau - run.y) / run.z, 1.0), 1.7));
}
// Blocks inland that wave number i gets. The edge runs out in tongues, every time different ones
float surfReach(Shore s, float strength, float i) {
    vec2 q = s.w + fract(i * 0.137) * 97.0;
    float tongue = (noise2(q * 0.55 + 3.0) - 0.5) * 0.80 + (noise2(q * 1.7 + 8.0) - 0.5) * 0.30;
    return mix(0.40, 4.4, s.size) * smoothstep(0.35, 0.85, length(s.n)) * strength * (1.0 + tongue) * min(SHORE_WAVE_HEIGHT, 1.5) * s.beach;
}

// ------------------------------------------------------------------------------------------------ the shape of one wave
struct Breaker {
    float A0, A;             // its height if it had not broken, and what is left of it
    float lip;               // 0 whole .. 1 the lip has flown over the hollow face and touches the water
    float b;                 // .. 1 all of it has fallen: a rolling heap
    float Lb, Lf;            // length of its back, of its front
    float face;              // how steep the front has become
};
// h: its height out at sea, dc: from its crest to the waterline, z: the depth of the water under it, tau: seconds since it
// reached the waterline, run: see surfRun
Breaker surfBreaker(float h, float dc, float z, float beach, float tau, vec3 run) {
    Breaker w;
    w.A0 = h * (1.0 + 0.24 * (1.0 - smoothstep(7.0, 18.0, dc))) * (1.0 - smoothstep(16.0, 46.0, dc));
    // It begins to fall where the water is not even twice as deep as the wave is high, a good way out; and once it has fallen it
    // is a bore, as high as the water under it lets it be - so it keeps nearly its size at first, and shrinks as it climbs the slope
    float q = w.A0 / max(z, 0.05);
    w.face = smoothstep(0.24, 0.48, q);
    w.lip = saturate((q - 0.44) / 0.28);
    w.b = smoothstep(0.68, 0.98, q);
    w.A = mix(w.A0, min(w.A0, max(0.95 * z + 0.30, 0.10 + 0.30 * h)), w.b);
    w.Lb = mix(3.4, 1.9, (1.0 - smoothstep(4.0, 14.0, dc))) + 0.9 * w.b;
    w.Lf = mix(w.Lb, mix(0.12 + 0.68 * h, 0.20 + 0.30 * h, w.b), w.face);
    if (tau > 0.0) {
        // on the sand it sinks into a sheet; at a wall it stands up, and falls back
        float x = min(tau / max(run.y, 0.3), 1.0);
        w.A *= mix(exp(-tau * 2.2), (1.0 - 0.80 * x * (2.0 - x)) * exp(-tau / 3.0), beach);
        w.Lf = mix(w.Lf, 0.16, x);
    }
    return w;
}
vec2 bend(vec2 a, vec2 b, vec2 c, float t) { return mix(mix(a, b, t), mix(b, c, t), t); }
// The wave as it falls is a C: a thin lip, thrown forward like a stone, over a hollow face.  v: where a piece of the surface
// rests, in front of the crest; everything in heights of the wave.  Above the crest at 0 comes the top of the lip (to 0.5), its
// underside (to 0.95), the face (to 1.75), and then the trough that the wave has sucked up
vec2 surfCurl(float v, float lip) {
    vec2 tip = vec2(0.10 + 1.05 * lip, 0.985 - 0.93 * pow(lip, 1.9)), top = vec2(0.62 * tip.x, 1.015);
    vec2 hollow = vec2(0.02 + 0.06 * lip, 0.52 - 0.06 * lip), foot = vec2(1.05 + 0.30 * lip, -0.10);
    if (v < 0.50) return bend(vec2(0.0, 1.0), top, tip, v / 0.50);
    if (v < 0.95) {
        float t = (v - 0.50) / 0.45;
        vec2 a = tip + (top - tip) * vec2(0.75, 0.70) - vec2(0.01, 0.045), b = vec2(hollow.x - 0.02, 0.93 - 0.02 * lip);
        return mix(bend(tip, a, b, t), bend(a, b, hollow, t), t);
    }
    if (v < 1.75) return bend(hollow, vec2(hollow.x + 0.015, foot.y - 0.01), foot, (v - 0.95) / 0.80);
    float k = exp(-sqr((v - 1.75) / 0.9));
    return vec2(v + (foot.x - 1.75) * k, foot.y * k);
}
// u: blocks in front of the crest.  x: how far the surface is thrown ahead there, y: how far it is lifted
vec2 surfShape(Breaker w, float u) {
    if (u < 0.0) return vec2(0.0, w.A * mix(exp(-sqr(u / w.Lb)), exp(-sqr(u / (2.6 * w.Lb))) / (1.0 + sqr(u / (0.62 * w.Lb))), w.b));
    // a steep front, with the water before it drawn back and up into the face
    float tr = w.A0 * w.face * (1.0 - w.b) * exp(-sqr((u - 1.9 * w.Lf - 0.25) / (0.95 + 0.2 * w.A0)));
    vec2 r = vec2(-0.20 * tr, w.A * exp(-sqr(u / w.Lf)) - 0.12 * tr);
    float curl = smoothstep(0.0, 0.28, w.lip) * (1.0 - w.b);
    if (curl > 0.0) {
        float A = max(w.A0, 0.05);
        r = mix(r, surfCurl(u / A, w.lip) * A - vec2(u, 0.0), curl);
    }
    return r;
}
// White water, u blocks in front of the crest. It is born where the lip hits the water, at the foot of the wave, climbs up
// the front and over the crest, and is then drawn out behind it.  x: how much is covered, y: how thick it lies
vec2 surfWhite(Breaker w, float h, float dc, float u, float tau) {
    float born = smoothstep(0.0, 0.08, w.b);
    if (born <= 0.0) return vec2(0.0);
    float toe = mix(2.1 * w.A0, 1.5 * w.Lf, w.b);
    float tail = mix(mix(1.60, 0.40, smoothstep(0.0, 0.28, w.b)) * w.A0, -(0.15 + 0.75 * h) + 0.80 * min(dc, 0.0), smoothstep(0.24, 0.95, w.b));
    float k = born * (1.0 - smoothstep(toe - 0.08, toe + 0.06, u)) * smoothstep(tail - 0.45, tail + 0.10, u) * smoothstep(0.10, 0.45, h);
    float back = saturate((toe - u) / max(toe - tail, 0.2)), t = max(tau, 0.0);
    return vec2(k * mix(0.96, 0.46, back * back) * exp(-t / 4.2), k * mix(1.0, 0.50, back) * exp(-t / 1.6));
}

// ------------------------------------------------------------------------------------------------ against a wall
/*
    Where the land stands up out of deep water there is no beach to run up. What the sea does there instead:
      - the wave is thrown back. Coming and going waves meet, and in front of the wall the water heaves up and down in place
        (a "clapotis"): at the wall itself it rises to nearly twice the height of the wave, then sinks, and the reflected crest
        runs out to sea again, smaller, and meets the next one
      - a wave that is steep when it gets there, because the water at the foot of the wall is shallow or because it was about to
        break, does not simply rise: its trough races up the face of the wall faster than the crest comes on ("flip-through"),
        and a sheet of water is thrown straight up, several times as high as the wave, and falls back as spray
      - what falls back churns the water at the foot of the wall white, and the reflected wave carries that foam away
*/
struct WallHit {
    float rise;              // how high the water stands against the wall now (blocks above rest)
    float jet;               // height of the sheet that has been thrown up the wall (0: none at the moment)
    float fall;              // 0 while it rises .. 1 when it has all come down again
    float back;              // height of the reflected crest, and (back2) how far out it has got
    float out_;
    float steep;             // 0 it only heaves .. 1 it was about to break and slams into the wall
    float top;               // the highest the sheet gets
};
// h: height of the arriving wave, z: depth at the foot of the wall, tau: seconds since its crest reached the wall
WallHit wallHit(float h, float z, float tau) {
    WallHit r;
    r.steep = smoothstep(0.30, 0.85, h / max(z, 0.4));
    float lift = smoothstep(-0.50, 0.0, tau) * exp(-max(tau, 0.0) / mix(0.75, 0.50, r.steep));
    r.rise = h * mix(0.85, 1.25, r.steep) * lift;
    // the sheet: thrown up as high as Hj with the speed that takes against gravity, and falling back under it
    // (a rock face is never quite flat: even a wave that only heaves against it throws some water up where it hits a corner)
    float Hj = h * (1.55 + 2.4 * r.steep * r.steep), g = 9.8, v0 = sqrt(2.0 * g * Hj), T = 2.0 * v0 / g;
    r.top = Hj;
    r.jet = tau > 0.0 && tau < T ? max(v0 * tau - 0.5 * g * tau * tau, 0.0) : 0.0;
    r.fall = saturate((tau - 0.5 * T) / (0.5 * T + 1.4));
    // the reflected wave: it leaves when the crest has stood up against the wall, and loses height as it goes
    float age = max(tau - 0.35, 0.0);
    r.out_ = age * 3.4;
    r.back = h * mix(0.78, 0.55, r.steep) * smoothstep(0.0, 0.6, age) * exp(-age / 5.0);
    return r;
}

// ------------------------------------------------------------------------------------------------ all of them together
// how much of swell k there is at this place
float swellHere(Shore s, int k, vec3 share, float a) { return s.swell[k] * share[k] * smoothstep(-0.45, 0.70, a); }
// its phase at the waterline in front of (or behind) this place: wave number i arrives there when it reaches i
float swellAtShore(Shore s, int k, float a, float t) {
    return (t - swellDelay(0.0, a)) / SWELL_P[k] - dot(s.w + s.n * s.d, SWELL_K[k]) / 4096.0;
}
// the depth that matters to a wave dc blocks from the waterline: an even slope, a little less where the floor is higher
float surfDepth(float dc, float floor_, float beach) {
    float even = 0.12 + 0.30 * max(dc, 0.0);
    return mix(max(floor_, 0.5), clamp(floor_, 0.62 * even, even), beach);
}

// Room for the surf at this place: it dies down near the border of the chart and wherever a boat floats, because the game
// keeps that at the level of the water at rest.  p: the surface at rest
float surfLeave(vec3 p, float sky) {
    float k = shoreFade(p.xz) * smoothstep(0.35, 0.85, sky) * (1.0 - smoothstep(0.04, 0.60, shorePage(p.xz, 2).b));
    if (isRiding) k *= smoothstep(5.0, 15.0, length(p.xz + relativeEyePosition.xz));
    return k;
}
// it never closes over the eyes of somebody who is above the water
vec3 surfClear(vec3 p, vec3 shift) {
    float eye = -p.y;                                                          // eyes above the resting surface
    if (isEyeInWater == 1 || eye < 0.1) return shift;
    float r = length(p.xz + shift.xz);
    return shift * mix(min(1.0, max(eye - 0.28, 0.0) / max(shift.y, 1e-3)), 1.0, smoothstep(0.9, 3.2, r));
}

const float SAND = 0.111;                                                      // a beach is a ninth of a block higher than the sea
// How far the surf moves a piece of the surface from where it rests (p, relative to the eye), the normal of its waves, and
// foam: x how much is covered, y how thick it lies, z how opaque it still is, w how far it has been carried along (blocks);
// flow: xy the way to the land, z blocks from here to the edge of the sheet on the sand (< 0: beyond it, there is no water);
// wave: which wave that foam belongs to
vec3 surfMove(vec3 p, float sky, float t, out vec3 normal, out vec4 foam, out vec3 flow, out float wave) {
    normal = vec3(0.0, 1.0, 0.0);
    foam = vec4(0.0);
    flow = vec3(1.0, 0.0, 9.0);
    wave = 0.0;
    Shore s = shoreAt(p.xz);
    if (s.size <= 0.0 || s.d > 36.0) return vec3(0.0);
    float leave = surfLeave(p, sky) * (1.0 - smoothstep(27.0, 36.0, s.d));             // (they rise out of the sea by and by. Cut off at the last block, every crest drew a step along the coast)
    if (leave <= 0.002) return vec3(0.0);
    vec3 share = swellShare();
    float H = surfTall(s.size) * leave, c = surfSpeed(s.d), far_ = smoothstep(3.0, 7.0, s.d);
    vec2 land = s.n / max(length(s.n), 1e-3);
    flow.xy = land;

    // ---- how far up the sand the water stands at the moment: the rim of the sea is drawn out that far
    float X = 0.0;
    if (s.d < 1.9 && s.beach > 0.0) {
        for (int k = 0; k < 3; k++) {
            float a = dot(s.n, SWELL_DIR[k]), amp = swellHere(s, k, share, a);
            if (amp < 0.03) continue;
            float at = swellAtShore(s, k, a, t), i1 = floor(at) + 1.0;
            for (int j = 0; j < 3; j++) {
                float i = i1 - float(j);
                vec2 m = swellCrest(k, i, s.w);
                float tau = (at - i - m.y) * SWELL_P[k], h = H * amp * m.x, R = surfReach(s, amp * m.x * leave, i);
                if (tau < -1.0) continue;
                vec3 run = surfRun(R);
                if (tau > run.y + run.z) continue;
                float toe = 1.5 * mix(0.20 + 0.30 * h, 0.16, saturate(tau / max(run.y, 0.3))) * (1.0 - saturate((tau - run.y) / run.z));
                X = max(X, toe * s.beach - surfCrest(tau, R, run));
            }
        }
    }
    // (its outermost part slides up in one piece, so that the front keeps its shape, and a little farther than it has to:
    // the rim is as ragged as the blocks it comes from, so the true edge is cut out of it, pixel by pixel)
    vec2 slide = land * ((X + 0.95 * smoothstep(0.0, 0.2, X)) * (1.0 - smoothstep(0.45, 1.9, s.d)));
    float d = s.d;
    if (X > 0.01 && s.d < 1.9) d = shoreDistance(p.xz + slide) - 0.5;

    vec2 ahead = vec2(0.0), dU = vec2(0.0);                                    // (sums over all crests, and their slopes)
    vec3 dA = vec3(0.0);
    float up = 0.0, most = 0.0, surge = 0.0, jet = 0.0;
    for (int k = 0; k < 3; k++) {
        vec2 dir = SWELL_DIR[k];
        float a = dot(s.n, dir), amp = swellHere(s, k, share, a), P = SWELL_P[k];
        if (amp < 0.03) continue;
        vec2 course = swellCourse(s.d, s.n, a, dir);
        float straight = dot(course, s.n), at = swellAtShore(s, k, a, t);
        float ph = (t - swellDelay(s.d, a)) / P - dot(s.w, SWELL_K[k]) / 4096.0, i0 = floor(ph);
        for (int j = s.d < 6.0 ? -1 : 0; j < 2; j++) {                         // the crest that has passed, and the one to come
            float i = i0 + float(j);
            vec2 m = swellCrest(k, i, s.w);
            float h = H * amp * m.x, age = (ph - i - m.y) * P, tau = (at - i - m.y) * P;
            float R = s.d < 6.0 ? surfReach(s, amp * m.x * leave, i) : 1.0;
            vec3 run = surfRun(R);
            float dc = s.d - age * c * straight, u = -age * c;
            if (far_ < 1.0) {
                // close to the land everything follows the clock of the waterline
                float n = surfCrest(tau, R, run);
                dc = mix(n, dc, far_);
                u = mix(n - d, u, far_);
            }
            if (tau > run.y + run.z && s.d < 3.0) continue;
            float z = s.depth;
            if (u > 1.0 && u < 10.0) z = shorePage(p.xz - course * u - s.n * max(2.2 - dc, 0.0), 1).a;
            Breaker w = surfBreaker(h, dc, surfDepth(dc, z, s.beach), s.beach, tau, run);
            if (abs(u) < 10.0) {
                const float e = 0.05;
                vec2 r = surfShape(w, u), q = (surfShape(w, u + e) - r) / e;
                ahead += course * r.x;
                up += r.y;
                dU += course * q.y;
                dA += vec3(course.x * course.x, course.x * course.y, course.y * course.y) * q.x;
                vec2 f = surfWhite(w, h, dc, u, tau);
                float solid = exp(-max(tau - 1.8, 0.0) / 1.7);
                if (f.x * solid > most) { most = f.x * solid; foam.xyz = vec3(f, solid); wave = i + float(k) * 300.0; }
            }
            if (age > 0.0 && d > -0.3) {
                // where it has rolled over the water some of its foam stays behind, and thins out
                float b = surfBreaker(h, max(d, 0.0), surfDepth(d, s.depth, s.beach), 1.0, 0.0, run).b;
                float solid = exp(-age / 1.9), left = b * 0.62 * exp(-age / 1.7) * smoothstep(0.10, 0.45, h) * smoothstep(0.0, 0.3, age);
                if (left * solid > most) { most = left * solid; foam.xyz = vec3(left, 0.12 * exp(-age), solid); wave = i + float(k) * 300.0; }
            }
            // The foam runs with the front, half as fast as that; what drops behind stays where it is, which draws it out into
            // streaks; and when the water sinks back it takes everything along
            if (wave == i + float(k) * 300.0) foam.w = 0.42 * max(dc, d - 0.6) + (tau > run.y ? 0.5 * (R + dc) * s.beach : 0.0);
            if (s.beach < 0.98 && h > 0.02 && tau > -0.6 && tau < 12.0) {
                float wall = 1.0 - s.beach;
                WallHit hit = wallHit(h, max(s.depth, 0.5), tau);
                surge = max(surge, wall * hit.rise);
                jet = max(jet, wall * hit.jet);
                // the crest that goes back out to sea, a little wider the farther it gets
                float L = 1.7 + 0.28 * hit.out_, x = (s.d - hit.out_) / L, g = exp(-x * x);
                up += wall * hit.back * g;
                dU += land * (wall * hit.back * g * 2.0 * x / L);
                // white water: where the sheet comes down at the foot of the wall, and then on the back of the reflected crest
                float churn = wall * smoothstep(0.08, 0.45, h) * (0.35 + 0.65 * hit.steep);
                float foot = churn * smoothstep(0.0, 0.35, hit.fall) * exp(-max(tau - 1.6, 0.0) / 2.4) * exp(-max(s.d - 0.5 - 1.4 * max(tau - 0.3, 0.0), 0.0) / 0.9);
                float ride = churn * 0.75 * smoothstep(0.2, 1.0, hit.out_) * exp(-hit.out_ / 9.0) * exp(-x * x * 1.6);
                float f = max(foot, ride);
                if (f > most) { most = f; foam.xyz = vec3(f, mix(0.35, 0.95, foot / max(f, 1e-4)) * f, 1.0); wave = i + float(k) * 300.0 + 150.0; foam.w = 0.6 * max(tau, 0.0); }
            }
        }
    }
    // (the water heaves along the whole wall; the sheet that is thrown up is thin, and clings to it)
    up += surge * exp(-max(s.d, 0.0) / 1.3) + jet * exp(-max(s.d, 0.0) / 0.42) * smoothstep(-0.6, 0.1, s.d);
    vec3 px = vec3(1.0 + dA.x, dU.x, dA.y), pz = vec3(dA.y, dU.y, 1.0 + dA.z);
    vec3 nn = cross(pz, px);
    normal = nn / max(length(nn), 1e-5);
    // white water is lumpy
    if (foam.y > 0.02) up += foam.y * foam.x * (textureLod(foamTex, (s.w - land * t * 0.9) * 0.17, 0.0).g - 0.45) * 0.30 * max(up, 0.0);
    ahead += slide;
    float into = dot(ahead, land), room = max(s.d, 0.0) + mix(-0.04, 9.0, s.beach);           // (no wave goes through a wall)
    ahead -= land * max(into - room, 0.0);
    // (nor is the rim of the sheet drawn off the shore by the water that runs back: only the top of the water moves, its sides stay, and beside a step a slit opened there to the floor)
    ahead += land * max(-0.02 - dot(ahead, land), 0.0) * (1.0 - smoothstep(0.35, 1.1, s.d));
    float bed = (1.0 - smoothstep(0.55, 1.15, d)) * s.beach * smoothstep(0.0, 0.10, X);
    if (bed > 0.0) {
        // on land it lies on the sand, and tapers off towards its edge
        float film = (0.006 + 0.0005 * length(p.xz) + 0.010 * smoothstep(0.0, 0.5, X + d)) + max(up, 0.0) * smoothstep(-0.02, 0.22, X + d);
        up = mix(up, SAND + film, bed);
        flow.z = mix(9.0, X + d, step(d, 0.6));
    }
    up = max(up, -max(s.depth - 0.12, 0.0));          // (the hollow before a wave does not go down through the floor of the shallows)
    return vec3(ahead.x, up, ahead.y);
}
// How finely the surface has to be cut here.  x: 1 where a crest is near or the water runs up the sand .. 0 where it lies
// still, y: 1 where a lip is in the air (it is as thin as a hand, and would come out in splinters)
vec2 surfBusy(vec3 p, float t) {
    Shore s = shoreAt(p.xz);
    if (s.size <= 0.0 || s.d > 36.0) return vec2(0.0);
    vec3 share = swellShare();
    vec2 r = vec2(s.d < 1.9 ? 1.0 : 0.0, 0.0);
    float H = surfTall(s.size), c = surfSpeed(s.d);
    for (int k = 0; k < 3; k++) {
        float a = dot(s.n, SWELL_DIR[k]), amp = swellHere(s, k, share, a), P = SWELL_P[k];
        if (amp < 0.03) continue;
        float ph = (t - swellDelay(s.d, a)) / P - dot(s.w, SWELL_K[k]) / 4096.0;
        if (abs(ph - floor(ph + 0.5)) * P * c > 7.5) continue;                 // (the nearest crest, give or take its lag)
        float i = floor(ph + 0.5);
        vec2 m = swellCrest(k, i, s.w);
        float u = (i + m.y - ph) * P * c, h = H * amp * m.x;
        r.x = max(r.x, (1.0 - smoothstep(3.4, 6.0, abs(u))));
        Breaker w = surfBreaker(h, s.d + u, surfDepth(s.d + u, s.depth, s.beach), s.beach, 0.0, vec3(1.0));
        r.y = max(r.y, smoothstep(0.02, 0.12, w.lip) * (1.0 - smoothstep(0.7, 1.0, w.b)) * (1.0 - smoothstep(0.0, 0.35, max(-0.3 - u, u - 1.9 * w.A0))));
    }
    return r;
}

// How wet the sand still is (0..1) d blocks inland from the waterline
float surfWet(vec2 xz, float d, float t) {
    Shore s = shoreAt(xz);
    if (s.size <= 0.0 || s.beach <= 0.0) return 0.0;
    vec3 share = swellShare();
    float r = 0.0, H = surfTall(s.size), calm = 1.0 - smoothstep(0.04, 0.60, shorePage(xz, 2).b);
    for (int k = 0; k < 3; k++) {
        float a = dot(s.n, SWELL_DIR[k]), amp = swellHere(s, k, share, a) * calm, P = SWELL_P[k];
        if (amp < 0.03) continue;
        float at = swellAtShore(s, k, a, t), i1 = floor(at) + 1.0;
        for (int j = 0; j < 4; j++) {
            float i = i1 - float(j);
            vec2 m = swellCrest(k, i, s.w);
            float tau = (at - i - m.y) * P, R = surfReach(s, amp * m.x, i);
            if (tau < -0.4 || R < 0.05) continue;
            vec3 run = surfRun(R);
            float toe = 1.5 * mix(0.20 + 0.30 * H * amp * m.x, 0.16, saturate(tau / max(run.y, 0.3))), far_ = R + 0.24;
            float there = tau < run.y ? smoothstep(-0.05, 0.12, toe - surfCrest(tau, R, run) - d) : (1.0 - smoothstep(far_ - 0.22, far_ + 0.06, d));
            float gone = tau - run.y - run.z * pow(saturate(1.0 - max(d, 0.0) / far_), 0.59);
            r = max(r, there * exp(-max(gone, 0.0) / 3.6));
        }
    }
    return r;
}

#ifdef STAGE_FRAGMENT
// ------------------------------------------------------------------------------------------------ spray
float sprayNoise(vec3 p) {
    float i = floor(p.y), f = fract(p.y);
    f = f * f * (3.0 - 2.0 * f);
    return mix(noise2(p.xz + i * vec2(37.0, 17.0)), noise2(p.xz + (i + 1.0) * vec2(37.0, 17.0)), f);
}
// What a wall throws up, seen along rd up to tEnd blocks: rgb light, a how much it hides. sun, sky: the light that falls on it
#ifdef SPRAY_SHADOW
vec4 fogShadow(vec3 p, out float waterDepth);          // (lib/shafts.glsl)
#endif
const float SPRAY_TOP = 9.0 * max(SHORE_WAVE_HEIGHT, 1.0);         // (blocks above the sea: higher waves, higher spray)
vec4 wallSpray(vec3 rd, float tEnd, vec3 sun, vec3 sky, float t, float dither) {
    // (it lives in a slab of air above the sea: find where the ray crosses that, and stop at once if it never comes near a wall)
    float lvl = 62.9 - cameraPosition.y;
    float ta = 0.25, tb = min(tEnd, 56.0);
    if (abs(rd.y) > 1e-4) {
        float a = (lvl - 0.4) / rd.y, b = (lvl + SPRAY_TOP) / rd.y;
        ta = max(ta, min(a, b)); tb = min(tb, max(a, b));
    } else if (lvl > 0.4 || lvl < -SPRAY_TOP) return vec4(0.0);
    if (tb <= ta) return vec4(0.0);
    if (!surfNear()) return vec4(0.0);
    vec3 S = vec3(0.0); float T = 1.0;
    vec3 share = swellShare();
    // Long strides through open water, short ones where a wall is near: the sheet that climbs it is thinner than a block
    float tt = ta + dither * 0.9;
    for (int i = 0; i < 56; i++) {
        if (tt >= tb) break;
        vec3 p = rd * tt;
        vec4 c = shoreTexel(p.xz);
        if (abs(c.r) > 3.4 || c.a > 0.62 || shoreFade(p.xz) <= 0.0) { tt += 0.9; continue; }
        float dt = 0.17;
        tt += dt;
        Shore s = shoreAt(p.xz);
        if (s.size <= 0.25 || s.beach > 0.6 || s.d > 3.2) continue;                       // (the sea and great rivers. On the bank of a lake a puff of white is a bit of cotton wool)
        float wall = (1.0 - s.beach) * smoothstep(0.25, 0.50, s.size), level = abs(c.b) - 1000.0, yy = p.y + cameraPosition.y - level;
        float H = surfTall(s.size) * shoreFade(p.xz), dens = 0.0;
        // (of the waves that are at the wall just now the strongest one is all there is to see. Worked out for each of them, with all the noise that makes it drops, this was half the time the
        // whole program took to load)
        float best = 0.0, tau = 0.0, n = 0.0, kind = 0.0;
        WallHit hit;
        for (int m = 0; m < 6; m++) {
            int k = m >> 1;
            float a = dot(s.n, SWELL_DIR[k]), amp = swellHere(s, k, share, a), at = swellAtShore(s, k, a, t), i1 = floor(at) - float(m & 1);
            vec2 crest = swellCrest(k, i1, s.w);
            float tau1 = (at - i1 - crest.y) * SWELL_P[k], h = H * amp * crest.x;
            if (amp >= 0.03 && tau1 >= -0.2 && tau1 <= 4.5 && h >= 0.06) {
                WallHit hit1 = wallHit(h, max(s.depth, 0.5), tau1);
                float size = max(hit1.jet, hit1.top * (1.0 - hit1.fall * hit1.fall) * step(0.001, hit1.fall)) + 0.5 * hit1.rise;
                if (size > best) { best = size; hit = hit1; tau = tau1; n = i1; kind = float(k); }
            }
        }
        if (best > 0.0) {
            // (every wave and every stretch of wall a little different: it hits a corner here, a flat face there)
            float vary = noise2(s.w * 0.31 + n * 3.1 + kind * 9.0) * 0.7 + noise2(s.w * 0.83 + n * 1.7) * 0.3;
            vary = 0.25 + 2.3 * vary * vary;                                                  // (plumes, here and there, and low places between)
            float jetNow = hit.jet * vary, Hj = hit.top * vary;
            vec3 q = vec3(s.w.x, yy, s.w.y);
            float grain = sprayNoise(q * vec3(2.6, 1.9, 2.6) + vec3(0.0, -tau * 3.0, n * 7.3 + kind * 3.1)) * 0.65 + sprayNoise(q * 6.1 + vec3(5.0, -tau * 5.0, n * 3.7)) * 0.35;
            // a sheet that climbs the wall, thin and close to it, in strands, with a ragged top ...
            float strands = sprayNoise(vec3((s.w.x + s.w.y) * 3.1, yy * 0.45 - tau * 2.6, n * 5.0)) * 0.6 + sprayNoise(vec3((s.w.x - s.w.y) * 7.9, yy * 1.3 - tau * 4.0, n * 2.0 + 9.0)) * 0.4;
            float edge = jetNow * (0.55 + 0.80 * strands);
            float sheet = (1.0 - smoothstep(0.15, 0.95, s.d)) * smoothstep(hit.rise * 0.5 - 0.1, hit.rise * 0.5 + 0.35, yy) * (1.0 - smoothstep(edge - 0.45, edge + 0.25, yy)) * (1.0 - hit.fall) * smoothstep(0.05, 0.4, jetNow);
            // ... and the spray that comes down: drops that spread away from the wall as they fall
            float top = Hj * (1.0 - hit.fall * hit.fall) * (0.75 + 0.5 * strands), out_ = 0.35 + 2.4 * hit.fall;
            float cloud = (1.0 - smoothstep(out_ - 0.5, out_ + 0.7, s.d)) * (1.0 - smoothstep(top - 0.6, top + 0.8, yy)) * smoothstep(-0.3, 0.5, yy) * smoothstep(0.0, 0.25, hit.fall) * (1.0 - hit.fall);
            float drops = smoothstep(0.40, 0.74, grain);
            // (even a wave that only heaves against the wall wets it: a lace of white along the waterline)
            float lace = (1.0 - smoothstep(0.05, 0.60, s.d)) * exp(-sqr((yy - hit.rise) / 0.40)) * smoothstep(0.15, 0.5, hit.rise);
            dens = wall * (sheet * (0.35 + 1.2 * strands) * 3.2 + cloud * drops * 4.5 + cloud * 0.35 + lace * drops * 1.6);
        }
        if (dens <= 0.002) continue;
        float sigma = dens * 2.4, Ts = exp(-sigma * dt);
        // water in drops is white: it throws back what falls on it, most of it forward
        float fwd = 0.45 + 0.9 * pow(saturate(dot(rd, gLightDir) * 0.5 + 0.5), 6.0);
#ifdef SPRAY_SHADOW
        // (in the shade of the cliff it is grey, and in that of a cloud)
        float under;
        vec3 lit = sun * fogShadow(p, under).rgb * (cloudShadow(p, gLightDir) * fwd * 0.62) + sky * 0.85;
#else
        vec3 lit = sun * fwd * 0.62 + sky * 0.85;
#endif
        S += T * lit * (1.0 - Ts);
        T *= Ts;
        if (T < 0.02) break;
    }
    return vec4(S, 1.0 - T);
}

// ------------------------------------------------------------------------------------------------ foam
// How much of this spot is covered.  p: where it is (shoreWorld), flow, f, wave: from surfMove, foot: blocks per pixel.
// slope: of the lumps it lies in, crease: 0 between two of them .. 1 on top
float surfFoam(vec2 p, vec2 flow, vec4 f, float wave, float t, float foot, out vec2 slope, out float crease) {
    slope = vec2(0.0);
    crease = 1.0;
    if (f.x * f.z < 0.012) return 0.0;
    // The map has a grain, the way the water runs. It cannot be turned with every bend of the coast (far from the origin the
    // pattern would spin), so there are three fixed directions, and one takes over from the next
    float at = atan(flow.y, flow.x) * (3.0 / PI), k0 = floor(at), over = smoothstep(0.36, 0.64, at - k0);
    float bare = 0.0, pores = 0.0, fine = (1.0 - smoothstep(0.012, 0.035, foot));
    vec3 lump = vec3(0.0);
    for (int j = 0; j < 2; j++) {
        float w = j == 0 ? 1.0 - over : over;
        if (w < 0.002) continue;
        float th = (k0 + float(j)) * (PI / 3.0);
        vec2 e = vec2(cos(th), sin(th)), n = vec2(-e.y, e.x);
        vec2 q = vec2(dot(p, e) + f.w, dot(p, n)) * 0.125 + vec2(hash11(wave * 0.713 + 1.0), hash11(wave * 0.391 + 7.0));
        float big = textureLod(foamTex, q * vec2(0.90, 1.0), 0.0).r;
        bare += w * mix(big, big * 0.70 + 0.30 * textureLod(foamTex, q.xy * vec2(2.3, 2.6) + 0.37, 0.0).r, fine);
        pores += w * textureLod(foamTex, q * vec2(5.3, 6.1) + 0.71, 0.0).r;
        if (f.y > 0.02) {
            // white water tumbles: two copies of the lumps, each carried along for a while, take turns
            for (int c = 0; c < 2; c++) {
                float x = fract(t * 0.9 + 0.5 * float(c)), v = 1.0 - abs(2.0 * x - 1.0);
                vec4 m = textureLod(foamTex, (q + vec2((0.5 - x) * 0.26 + float(c) * 0.41, float(c) * 0.23)) * 1.15, 0.0);
                vec2 g = (m.ba * 2.0 - 1.0) * FOAM_SLOPE;
                vec4 m2 = textureLod(foamTex, (q + vec2((0.5 - x) * 0.26, float(c) * 0.37)) * 3.7, 0.0);
                vec2 g2 = (m2.ba * 2.0 - 1.0) * FOAM_SLOPE;
                lump += w * v * vec3(m.g * (0.62 + 0.55 * m2.g), e * (g.x + g2.x * 0.7) + n * (g.y + g2.y * 0.7));
            }
        }
    }
    float share_ = saturate(f.x * (0.72 + 0.56 * noise2(p * 0.43 + 11.0)));
    // It is a heap of bubbles, not paint: thick in the middle, thinner towards every hole and edge, and full of pores. The
    // longer it lies, the thinner all of it gets
    float soft = 0.10 + 0.5 * smoothstep(0.02, 0.30, foot), edge = 1.0 - min(share_ * 1.12, 1.0);
    float cover = smoothstep(edge - soft, edge + mix(0.62, 0.22, saturate(f.y * 1.6)), bare);
    cover *= mix(1.0, mix(0.58, 0.90, saturate(f.y * 1.4)) + 0.52 * pores, fine * 0.9 + 0.1);
    cover = saturate(cover);
    cover = mix(cover, share_, smoothstep(0.10, 0.50, foot));
    if (f.y > 0.02) {
        crease = mix(1.0, lump.x, saturate(f.y * 1.3));
        slope = lump.yz * f.y * (1.0 - smoothstep(0.03, 0.20, foot));
    }
    return cover * f.z;
}
#endif
#endif

#endif // ALV_SHORE

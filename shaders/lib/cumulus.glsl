#ifndef ALV_CUMULUS
#define ALV_CUMULUS

/*
    The clouds of a fair sky. (Included by clouds.glsl; the rain deck lives there.)

    A cloud is not a thing with a skin, and a fair sky is not a number of clouds. It is air, kilometres of it, damp in some places and dry in others, and where there is water enough one sees
    it. For a long time these were surfaces with bubbles on them. Sharp, they looked cut out of cardboard; soft, they were lumps of clay. So this is a field:
      - from above it is a map: broad masses, heaps in the masses, tufts on the heaps, every size on a drift of its own, so that it is never the same twice. Between them the blue comes through
        in holes and lanes
      - cut upright it is a loaf: level and soft underneath, rounded on top, and higher where there is more of it
      - and dry air eats into it from outside, in round bites above and in threads below. It never gets to the heart: there a cloud is whole and quiet
    Its edge is as soft as it is in a photograph, and what gives it form is not an outline but the light. That comes in from the side of the sun and does not get far: what lies within some
    fifty blocks of the lit side is white, what lies deeper has only the sky, and is the blue grey that makes a cloud heavy. Every heap does this for itself. So there is relief in it from the
    great forms down to the small ones, and no line drawn anywhere.

    A sky has storeys. Whoever stands under one layer of cloud sees a ceiling, whatever its clouds look like. In nearly every photograph there is something near and, through the gaps of it,
    something further up: small heaps low down, their undersides in the shade; over them wider, deeper, softer ones, still white because nothing stands between them and the sun. The upper ones
    take the light from the lower ones where they pass over them, and that, more than anything, tells the eye how far one is behind the other.
*/
#ifndef CU_FULL
#define CU_FULL 0.0             // more of it (or less) in every sky
#endif
#ifndef CU_SLOPE
#define CU_SLOPE 0.150          // how gently a cloud begins, seen from above: the step of the map from the blue to the heart of a mass
#endif
#ifndef CU_LUMP
#define CU_LUMP 0.62            // how far the lumps stand out
#endif
#ifndef CU_KNOB
#define CU_KNOB 0.40            // ... and the smaller ones on them
#endif
#ifndef CU_BITE
#define CU_BITE 1.25            // how deep the dry air eats into it
#endif
#ifndef CU_FIRM
#define CU_FIRM 2.6             // how soon the mist is white on the way in
#endif
#ifndef CU_SUN
#define CU_SUN 5.6              // sunlight that comes back out of the cloud: on its lit side about what a white wall in the sun sends back
#endif
#ifndef CU_KEEP
#define CU_KEEP 0.50            // how much light each further round of scattering keeps. Less: more form between lit and shaded
#endif
#ifndef CU_REACH
#define CU_REACH 0.62           // how much the cloud takes from the light on its way in
#endif
#ifndef CU_SKYFILL
#define CU_SKYFILL 1.0          // sky light in the shaded parts, by day
#endif
#ifndef CU_AGAINST
#define CU_AGAINST 0.62         // ... of a cloud that has the sun behind it
#endif
#ifndef CU_BAGS
#define CU_BAGS 1.9             // how much darker its underside is where it hangs deep
#endif
#ifndef CU_FOLD
#define CU_FOLD 0.46            // how much darker the folds between its heaps are
#endif
#ifndef CU_GROUND
#define CU_GROUND 0.30          // the light of the land on its underside
#endif
const float CU_THICK    = CLOUD_TOP_ALT - CLOUD_BASE_ALT;
const float CU_LOW_ALT  = CLOUD_BASE_ALT;                                           // the lower storey: where it begins ...
const float CU_LOW_DEEP = CU_THICK * 0.38;                                          // ... and how deep it is (m)
const float CU_LOW_ROOF = CU_LOW_ALT + CU_LOW_DEEP;
const float CU_UP_ALT   = CLOUD_SEA + (CLOUD_BASE_ALT - CLOUD_SEA) * 1.95;          // the upper one
const float CU_UP_DEEP  = CU_THICK * 0.72;
const float CU_UP_ROOF  = CU_UP_ALT + CU_UP_DEEP;
const float CU_LOW_SIZE = 0.72, CU_UP_SIZE = 1.45;                                  // how large everything in it is drawn along the land

#if SUN_WINDOW > 0
// Every landscape photographer waits for the moment when the sun comes out where he stands, and the shade of the clouds lies on the land behind. So the field is a little
// thinner along the line from the eye to the sun: clouds that drift into it shrink to scraps, the big ones pass beside it. (The same field casts the shadows, so what
// one sees and what falls on the land agree)
// (It is made for whoever stands on the ground. Carried up into the sky with the eye it was a hole that opened in every cloud one flew at, and they stepped aside to let one pass)
// It is a lane and not a hole. A ray crosses the layer aslant: at noon within a few hundred metres, in the afternoon along four kilometres, in the hour of gold along
// ten and more, and if chance had its way it would meet a cloud every single time: the disc would hang in the sky, and nothing on the land would be lit by it.
// r: metres from the eye, base: altitude of the storey, deep: how thick it is
float cuLane(vec2 r, float base, float deep, float wide) {
    vec3 L = gSunDir;                                      // (not the light that casts the shadows: at sunset that jumps to the moon, and the lane with it)
    float high = length(L.xz), flat_ = max(high, 0.05), slope = max(L.y, 0.05) / flat_, late = 1.0 - smoothstep(0.32, 0.72, L.y);
    vec2 way = L.xz / max(high, 1e-4);
    float u = dot(r, way), v = dot(r, vec2(-way.y, way.x)), from = max((base - CLOUD_CAM.y) / slope, 0.0), to = from + deep / slope;
    float lane = exp(-sqr(v / (mix(400.0, 380.0, late) * wide + 0.036 * late * max(u, 0.0)))) * smoothstep(from * 0.55 - 300.0, from * 0.95, u) * (1.0 - smoothstep(to, to * 1.35 + 200.0, u));
    return 0.01 * float(SUN_WINDOW) * mix(1.0, 1.7, late) * lane * gDayFactor * smoothstep(0.004, 0.05, high) * smoothstep(60.0, 420.0, base - CLOUD_CAM.y);      // (straight overhead there is no direction for a lane)
}
#endif

vec2 cuDriftLow() { return CLOUD_CAM.xz + CLOUD_WIND.xz * gCloudTime; }
vec2 cuDriftUp()  { return CLOUD_CAM.xz + CLOUD_ALTO_WIND.xz * gCloudTime + vec2(41000.0, -27000.0); }

// The map. How much cloud stands over a place: below 0 there is none (and how far below says how far off the next one is), 1 is the heart of a mass.
// q: along the land, in the frame of the wind (m), r: metres from the eye
float cuMap(vec2 q, vec2 r, Weather w, bool up) {
    float size = up ? CU_UP_SIZE : CU_LOW_SIZE, slow = gCloudTime * CLOUD_SPEED;
    vec2 u = q / size;
    // masses, and wide gaps between them
    float mass = noise2(u * (1.0 / 5200.0) + (up ? 3.7 : 61.3)) * 0.60 + noise2(u.yx * (1.0 / 2100.0) + vec2(17.0, -slow * 0.0011)) * 0.40;
    vec2 warp = (noise2v(u * (1.0 / 1500.0) + 9.0) - 0.5) * 0.105;
    // ... and the heaps they are made of (the slice wanders through the noise, and so a cloud is born, swells and dissolves while one looks)
    vec4 a = textureLod(cloudBaseTex, vec3(u * (1.0 / 3900.0) + warp, (up ? 0.57 : 0.31) + slow * 0.00040), 0.0);
    float f = mass * 0.40 + (a.g * 0.62 + a.r * 0.38) * 0.60;
    // (what kind of day it is: see skyKind)
    float bar = up ? 0.510 - (w.upper - 0.375) * 0.80 : 0.492 - (w.cumulus - 0.40) * 0.62;       // (tools: out/lab/cobre.py counts what comes of it: 20 to 60 % of the land under each storey)
#if SUN_WINDOW > 0
    bar += 0.62 * (up ? cuLane(r, CU_UP_ALT, CU_UP_DEEP, 1.5) : cuLane(r, CU_LOW_ALT, CU_LOW_DEEP, 0.9));
#endif
    return (f - bar + CU_FULL) / CU_SLOPE;
}
// The loaf: the same place, h of the way up through the storey (0 .. 1), deep: how many metres that way is, q: the place itself (m, y: altitude).
// Lumps go through it, each as deep as it is wide: they make towers and hollows of the top and bags of the underside. (Smooth, all of it: this is what the light asks for)
float cuLoaf(float map, float h, float deep, vec3 q, float size) {
    if (h <= 0.0 || h >= 1.0) return -1.0;
    float h2 = h * h, top = min(exp(-0.55 * h), 1.0 - h2 * h2 * h), foot = 1.0 - sqr(sqr(1.0 - min(h * deep * (1.0 / 85.0), 1.0)));
    float v = min(map, 1.0) - (1.0 - top * foot);
    if (v < -0.42) return v;
    vec4 l = textureLod(cloudBaseTex, (vec3(q.x, q.y - gCloudTime * CLOUD_SPEED * 0.8, q.z) * (1.0 / (2050.0 * size))).xzy + vec3(0.37, 0.11, 0.0), 0.0);
    vec4 k = textureLod(cloudBaseTex, (vec3(q.z, q.y - gCloudTime * CLOUD_SPEED * 1.2, q.x) * (1.0 / (760.0 * size))).xzy + vec3(0.09, 0.53, 0.2), 0.0);
    return v + ((l.r - 0.55) * CU_LUMP + (k.r - 0.55) * CU_KNOB) * mix(0.50, 1.0, smoothstep(0.02, 0.30, h));
}
// ... and what the dry air leaves of it. v: the loaf here, q: the place (m, y: altitude), px: the smallest thing worth drawing (m)
float gCuCrease = 0.0;          // what cuEaten found: 0 on the crown of a heap .. 1 deep between two of them
float cuEaten(float v, vec3 q, float h, bool up, float px) {
    float size = up ? 1.30 : 0.85;
    float open = saturate(1.0 - v);
    // (the air rises: the bites wander upwards, and the crowns lean over with the wind)
    vec3 p = vec3(q.x, q.y - gCloudTime * CLOUD_SPEED * 1.6, q.z) / size;
    p.xz -= 60.0 * h * h * normalize(CLOUD_WIND.xz + vec2(1e-4, 0.0));
    vec4 n = textureLod(cloudBillowTex, p * (1.0 / 1150.0), 0.0);                                        // (round heaps of 230, 88 and 40 m; a: soft)
    vec3 keep = 1.0 - smoothstep(vec3(0.10), vec3(0.45), vec3(px / size) / vec3(230.0, 88.0, 40.0));
    vec3 crease = mix(vec3(0.46), 1.0 - n.rgb, keep);
    // (below, where it only just forms, there are no heaps, but threads and rags)
    float rag = (1.0 - smoothstep(0.02, 0.30, h));
    crease = mix(crease, mix(vec3(0.5), n.aaa, keep.y), 0.70 * rag);
    float bite = crease.x * 0.60 * sqrt(open) + crease.y * 0.42 * open + crease.z * 0.24 * open * open;
    gCuCrease = saturate(crease.x * 0.42 + crease.y * 0.36 + crease.z * 0.22);
    if (keep.z > 0.02 && px < 9.0) {                                                                      // (near by there is no end to it)
        float crumb = 0.5 - textureLod(cloudDetailTex, p * (1.0 / 95.0) + n.gbr * 0.35, 0.0).g;
        bite += crumb * 0.34 * open;
        gCuCrease = saturate(gCuCrease + crumb * 0.30);
    }
    return v - CU_BITE * bite * bite * mix(1.0, 1.25, rag);
}

// Water between a place and the light, along D. It asks for the loaf only: soft shade, from the great forms and from the heaps, and no noise in it
float cuInward(vec3 q, vec3 r, vec3 D, float alt, Weather w, bool up, float dither, int taps) {
    float base = up ? CU_UP_ALT : CU_LOW_ALT, deep = up ? CU_UP_DEEP : CU_LOW_DEEP, od = 0.0, a = 0.0, len = 26.0;
    for (int i = 0; i < taps; i++) {
        float s = a + len * (0.30 + 0.40 * dither), h = (alt + D.y * s - base) / deep;
        if (h >= 1.0) break;
        vec3 at = q + D * s;
        float v = cuLoaf(cuMap(at.xz, r.xz + D.xz * s, w, up), h, deep, at, up ? CU_UP_SIZE : CU_LOW_SIZE) - 0.16;
        od += saturate(v * CU_FIRM) * len;
        a += len;
        len *= 1.75;
    }
    return od * CLOUD_SIGMA * CU_REACH;
}
// What the upper storey takes from the light that comes down along D to a place r (metres from the eye) at the altitude alt below it
float cuUpperDepth(vec2 r, float alt, vec3 D, Weather w) {
    if (w.upper <= 0.30 || alt > CU_UP_ALT) return 0.0;
    r += D.xz * ((CU_UP_ALT + CU_UP_DEEP * 0.35 - alt) / max(D.y, 0.07));
    vec3 q = vec3(r.x, 0.0, r.y) + vec3(cuDriftUp(), 0.0).xzy;
    q.y = CU_UP_ALT + CU_UP_DEEP * 0.35;
    return saturate((cuLoaf(cuMap(q.xz, r, w, true), 0.35, CU_UP_DEEP, q, CU_UP_SIZE) - 0.10) * CU_FIRM) * CU_UP_DEEP * 0.55 * CLOUD_SIGMA;
}

// How much of the sun comes back out of it towards the eye, od: how deep the light had to go. First the light that was thrown once, then the light that has wandered: it gets further and has
// forgotten where it came from. It does not get far, and that is the point: a white shell, and a heart that has only the sky
float cuGlow(float od, float cosTheta) {
    return cloudPhase(cosTheta, 1.0) * exp(-od) + CU_KEEP * cloudPhase(cosTheta, 0.55) * exp(-od * 0.40) + CU_KEEP * CU_KEEP * cloudPhase(cosTheta, 0.25) * exp(-od * 0.14);
}

float gCloudPix = 0.0;          // metres that a pixel covers per metre of distance (0: ask the projection)

// One storey, from t0 to t1
void marchStorey(bool up, vec3 rd, float cosTheta, CloudLight cl, Weather w, float dither, int steps, int lightSteps, float t0, float t1,
                 inout vec3 scatter, inout float T, inout float tMean, inout float tWeight) {
    float base = up ? CU_UP_ALT : CU_LOW_ALT, deep = up ? CU_UP_DEEP : CU_LOW_DEEP, size = up ? CU_UP_SIZE : CU_LOW_SIZE;
    float pix = gCloudPix > 0.0 ? gCloudPix : 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
    float grow = pow((t1 + 500.0) / (t0 + 500.0), 1.0 / float(steps)) - 1.0, least = deep / float(steps) * (up ? 0.95 : 1.10);
    vec2 drift = up ? cuDriftUp() : cuDriftLow();
    vec3 cloudTint = mix(gShadeTint, vec3(1.0), 0.55 * gGolden);
    vec3 ambUp = shIrradiance(cl.skySH, vec3(0.0, 1.0, 0.0)) * cloudTint;
    vec3 ambSide = shIrradiance(cl.skySH, normalize(vec3(-rd.x, 0.25, -rd.z))) * cloudTint;
    // By day the clouds are the whitest thing in sight, and the eye (like the white balance of a camera) takes them for white: the sun on them has no yellow in it, and what the sun does not
    // reach shines in the blue of half a sky. With a low sun the light has its colour back
    float noon = gDayFactor * (1.0 - gGolden);
    vec3 skyFill = mix(vec3(1.0), CU_SKYFILL * vec3(0.93, 1.0, 1.10), noon);
    int taps = clamp(lightSteps - 1, 3, 6);
    // (whoever flies at the height of a storey sees it from within or from right beside: there the steps near the eye are small, or a cloud was one flat wall or nothing at all)
    float within = 1.0 - smoothstep(30.0, 220.0, max(base - CLOUD_CAM.y, CLOUD_CAM.y - base - deep));
    float t = t0 + max((t0 + 500.0) * grow, least) * dither, rnd = dither;
    vec3 J = vec3(0.0);
    bool ask = true;
    for (int i = 0; i < steps * 2; i++) {
        if (t >= t1) break;
        rnd = fract(rnd + 0.61803399);
        float px = t * pix, stride = max((t + 500.0) * grow, least);
        if (within > 0.0) stride = mix(stride, min(stride, 5.0 + 0.13 * t), within);
        vec3 p = rd * t;
        float alt = cloudAltitude(p), h = (alt - base) / deep;
        vec3 q = vec3(p.x + drift.x, alt, p.z + drift.y);
        float map = cuMap(q.xz, p.xz, w, up);
        // (in the clear air between the clouds there is nothing to ask for: on, as far as the map says that it is clear)
        if (map <= -0.30) { t += max(stride, min((-map - 0.30) * 170.0 * size, stride * 2.5)) * (0.85 + 0.30 * rnd); continue; }
        float v = cuLoaf(map, h, deep, q, size), d = 0.0;
        if (v > 0.0) d = saturate(cuEaten(v, q, h, up, px) * mix(CU_FIRM * 0.7, CU_FIRM * 2.0, smoothstep(0.10, 0.60, h)) * mix(1.60, 0.743, CLOUD_SOFTNESS));    // (firm where it boils, soft where it forms)
        if (within > 0.0 && t < 260.0 && v > -0.12) {
            // (mist is no even soup: banks and clear pockets a few steps wide, that stay where they are while one passes through them)
            float shred = textureLod(cloudDetailTex, (q + vec3(0.0, -gCloudTime * CLOUD_SPEED * 1.6, 0.0)) * (1.0 / 74.0), 0.0).r + 0.5 * textureLod(cloudDetailTex, q.zxy * (1.0 / 29.0), 0.0).g;
            d = mix(d, saturate(max(d, 0.10 * smoothstep(-0.12, 0.05, v)) * (2.6 * shred - 0.85)), within * (1.0 - smoothstep(90.0, 260.0, t)));
        }
        float crease = gCuCrease;
        float dt = stride * (0.62 + 0.76 * (1.0 - T));
        if (d > 0.003) {
            // (its underside is mist: one looks some way into it)
            d *= mix(0.22, 1.0, smoothstep(0.0, 0.30, h)) * (up ? 0.72 : 1.0);
            if (ask || T > 0.92) {
                float od = cuInward(q, p, cl.lightDir, alt, w, up, rnd, taps);
                // (the planet curves away under distant clouds: their sun stands lower or higher)
                float muL = cl.lightDir.y + dot(cl.lightDir.xz, p.xz) / PLANET_RADIUS;
                vec3 irr = cl.lightIrr * atmLightTransmittance(ATM_RG + alt * 0.001, muL);
                irr = mix(irr, vec3(luminance(irr)), 0.70 * noon * (1.0 - cl.moonAmount));
                // (light has not scattered enough yet in the outermost mist: away from the sun it is a soft grey that goes over into the blue, and not a white rim. Before the sun it burns)
                float skin = saturate(d * 0.75 + od * 0.9), front = saturate(0.62 - 0.60 * cosTheta);
                vec3 direct = irr * cuGlow(od + d * 0.35, cosTheta) * CU_SUN * mix(1.0, 0.42 + 0.58 * skin, front);
                // (light that had to soak through a lot of cloud has mingled with the light of the sky)
                float soak = 1.0 - exp(-od * 0.45);
                direct = mix(direct, luminance(direct) * mix(vec3(0.90, 0.98, 1.13), vec3(0.80, 0.88, 1.10) * 0.72, gGolden), soak * 0.85);
                direct *= 1.0 / (1.0 + 0.50 * max(luminance(direct) - 0.90, 0.0));
                // the light of the sky: from above it gets into the top of a cloud, and less and less of it further down
                float over = saturate(min(map, 1.0) * (1.0 - h)), skyVis = mix(1.0, 0.34, over * (2.0 - over));
                // (and the underside is no even grey: where it hangs deep it is dark, and where the cloud is thin the day comes through)
                skyVis *= mix(1.0, exp2(-CU_BAGS * saturate(v)), sqr(1.0 - h));
                if (!up) {
                    float shadeSun = cl.lightDir.y > 0.05 ? cuUpperDepth(p.xz, alt, cl.lightDir, w) : 0.0, shadeSky = cuUpperDepth(p.xz, alt, vec3(0.0, 1.0, 0.0), w);
                    direct *= mix(1.0, 0.26 + 0.74 * exp(-0.45 * shadeSun), smoothstep(0.05, 0.26, cl.lightDir.y));
                    skyVis *= 0.62 + 0.38 * exp(-0.30 * shadeSky);
                }
                vec3 ambient = (ambUp * 0.92 * skyVis + ambSide * 0.24 * mix(0.62, 1.0, exp2(-1.6 * saturate(v)))) * skyFill + cl.groundBounce * CU_GROUND * (1.0 - 0.65 * h);
                // (against the light a cloud shows its own shade: a dark, blue heart in a burning rim. The eye has narrowed for the bright sky around it)
                ambient *= mix(1.0, CU_AGAINST, smoothstep(0.10, 0.85, cosTheta) * gDayFactor * (1.0 - 0.5 * gGolden));
                // (between two heaps it is darker than on them: the light has a longer way in and a longer way out)
                float fold = 1.0 - CU_FOLD * smoothstep(0.22, 0.72, crease);
                J = direct * fold * mix(1.0, 1.0 + CU_FOLD * 0.35, 1.0 - smoothstep(0.10, 0.34, crease)) + ambient * mix(1.0, fold, 0.7);
            }
            ask = !ask;
            float Ts = exp(-d * CLOUD_SIGMA * dt);
            scatter += T * J * (1.0 - Ts);
            tMean += t * T * (1.0 - Ts);
            tWeight += T * (1.0 - Ts);
            T *= Ts;
            if (T < 0.012) { T = 0.0; break; }
        }
        t += dt * (0.85 + 0.30 * rnd);
    }
}
void marchCumulus(vec3 rd, float cosTheta, CloudLight cl, Weather w, float dither, int steps, int lightSteps, float t0, float t1,
                  inout vec3 scatter, inout float T, inout float tMean, inout float tWeight) {
    vec2 a = shellSegment(rd, CU_LOW_ALT, CU_LOW_ROOF), b = shellSegment(rd, CU_UP_ALT, CU_UP_ROOF);
    a = vec2(max(a.x, t0), min(a.y, t1)); b = vec2(max(b.x, t0), min(b.y, t1));
    bool first = b.x < a.x && b.y > b.x;                                            // (whoever flies above them meets the upper ones first)
    for (int k = 0; k < 2; k++) {
        bool up = (k == 0) == first;
        vec2 s = up ? b : a;
        if (s.y <= s.x || T <= 0.0 || (up && w.upper <= 0.30)) continue;
        marchStorey(up, rd, cosTheta, cl, w, dither, up ? steps * 3 / 4 : steps * 3 / 4, lightSteps, s.x, s.y, scatter, T, tMean, tWeight);
    }
}

// Water along a ray from the ground to the light, for the shadow on the land: the lower storey. (The bites are too small to show down there. The upper: cuUpperDepth)
float cuShadowDepth(vec3 origin, vec3 L, Weather w) {
    const int N = 5;
    vec2 drift = cuDriftLow();
    float od = 0.0;
    for (int i = 0; i < N; i++) {
        float h = (float(i) + 0.5) / float(N);
        vec3 p = origin + L * ((CU_LOW_ALT + h * CU_LOW_DEEP - CLOUD_SEA) / L.y);
        vec3 q = vec3(p.x + drift.x, CU_LOW_ALT + h * CU_LOW_DEEP, p.z + drift.y);
        od += saturate((cuLoaf(cuMap(q.xz, p.xz, w, false), h, CU_LOW_DEEP, q, CU_LOW_SIZE) - 0.16) * CU_FIRM);
    }
    return od * (CU_LOW_DEEP / float(N)) / max(L.y, 0.18) * CLOUD_SIGMA;
}

#endif // ALV_CUMULUS

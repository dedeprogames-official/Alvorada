#ifndef ALV_BIRDS
#define ALV_BIRDS

/*
    Birds. They are things of the world: each has its place, its height and its way, the eye is only somewhere among them. So one can fly up to them (they swerve, and are still there),
    look down on them from a tower, and they are drawn in front of whatever is further away than they are.

    Six ways cross the country, each with its own heading and speed. Who comes along a way is decided anew every time it has gone once round, far out of sight: most of the time nobody,
    now a skein of geese, a cloud of small birds that bound along, a pair, a single one, gulls where there is sea. The sixth way is slow and belongs to whoever circles.

    A bird flies where its nose points: the heading is the derivative of the path it takes, not something beside it. (It was once, and they flew sideways and backwards.)

    Needs common.glsl, atmosphere.glsl, noise.glsl, water.glsl (nearSea).
*/

const float BIRD_RANGE = 720.0;      // the ways repeat after this many blocks around the eye
const float BIRD_HOUR = 3600.0;      // frameTimeCounter begins again after this: everything here makes whole turns in that time, and nothing jumps

float segmentDistance(vec2 p, vec2 a, vec2 b, out float along) {
    vec2 ab = b - a;
    along = saturate(dot(p - a, ab) / max(dot(ab, ab), 1e-9));
    return length(p - a - ab * along);
}
// a swing that makes n whole turns in an hour: .x the swing (-1..1), .y how fast it goes (per second)
vec2 birdSwing(float t, float n, float phase) {
    float w = 6.2831853 * n / BIRD_HOUR;
    return vec2(sin(w * t + phase), w * cos(w * t + phase));
}

// How much of this pixel one bird covers. pos: from the eye (blocks), dir: its nose, bank: how far it leans (rad), flap and tip: angle of the wing and of its far end, size: half a wing span
// (blocks), wing: how broad the wing is for its length, tail: how much of a fan it has
float birdShape(vec3 rd, vec3 pos, vec3 dir, float bank, float flap, float tip, float span, float size, float wing, float tail, float pixelAngle) {
    float d = length(pos);
    vec3 to = pos / d;
    if (dot(rd, to) < cos(min(size * 1.4 / d + 2.5 * pixelAngle, 1.55))) return 0.0;
    vec3 side = normalize(cross(dir, vec3(0.0, 1.0, 0.0)) + vec3(1e-4, 0.0, 0.0));
    vec3 up = cross(side, dir);
    vec3 s = side * cos(bank) + up * sin(bank), u = up * cos(bank) - side * sin(bank);
    // the plane that faces the eye (looked at from straight above or below, "up" is no help to find it)
    vec3 ex = normalize(cross(abs(to.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), to));
    vec3 ey = cross(to, ex);
    vec2 p = vec2(dot(rd, ex), dot(rd, ey)) / max(dot(rd, to), 1e-3) * d;
    vec2 fore = vec2(dot(dir, ex), dot(dir, ey)) * size;
    float along;
    // a plump body that ends in a short wedge, a head on a neck. (A long thin one with a straight wing across it is an aeroplane)
    float m = segmentDistance(p, fore * 0.13, fore * -0.17, along) - size * mix(0.060, 0.125, 4.0 * along * (1.0 - along));
    m = min(m, length(p - fore * 0.27) - size * 0.062);
    m = min(m, segmentDistance(p, fore * 0.12, fore * 0.25, along) - size * 0.040);
    if (tail > 0.0) m = min(m, segmentDistance(p, fore * -0.15, fore * -0.34, along) - size * tail * mix(0.035, 0.115, along));
    // the wings in the shape of a gull's: broad at the body, the wrist held forward, the hand swept back to a point
    // (seen from above or below a wing is broad, seen edge on it is a line)
    float broad = mix(0.030, 0.165, abs(dot(to, u))) * wing;
    for (int k = -1; k <= 1; k += 2) {
        vec3 arm = s * float(k) * cos(flap) + u * sin(flap);
        vec3 elbow3 = arm * (0.44 * span * size) + dir * (0.17 * size);
        vec3 tip3 = elbow3 + (s * float(k) * cos(tip) + u * sin(tip)) * (0.58 * span * size) - dir * (0.40 * size);
        vec3 mid3 = mix(elbow3, tip3, 0.5) + dir * (0.07 * size);                 // (the leading edge is a curve)
        vec2 elbow = vec2(dot(elbow3, ex), dot(elbow3, ey)), end = vec2(dot(tip3, ex), dot(tip3, ey)), mid = vec2(dot(mid3, ex), dot(mid3, ey));
        float h;
        m = min(m, segmentDistance(p, fore * -0.02, elbow, h) - size * broad * mix(1.30, 0.95, h));
        m = min(m, segmentDistance(p, elbow, mid, h) - size * broad * mix(0.95, 0.62, h));
        m = min(m, segmentDistance(p, mid, end, h) - size * broad * mix(0.62, 0.06, h));
    }
    float soft = max(d * pixelAngle, 0.012);
    return smoothstep(soft * 0.75, -soft * 0.75, m);
}

// color: what is seen there now, maxDist: blocks to it, thin: what the clouds before a bird leave of it
void renderBirds(inout vec3 color, vec3 rd, float pixelAngle, float maxDist, float thin) {
    float day = smoothstep(0.02, 0.16, gSunDir.y) * (1.0 - smoothstep(0.02, 0.25, rainStrength));
    if (day <= 0.0 || isEyeInWater != 0) return;
    float t = mod(gTime, BIRD_HOUR);
    float cover = 0.0, far = 0.0;
    vec3 coat = vec3(0.0);
    for (int f = 0; f < 6; f++) {
        float ff = float(f);
        vec3 h = hash33(vec3(ff * 7.0 + 1.0, 3.0, float(worldDay % 64)));
        bool slow = f == 5;                                                   // (the way of those who circle)
        float heading = 6.2831853 * fract(h.x + ff * 0.381966), speed = slow ? 1.2 + 1.0 * h.y : 5.5 + 6.0 * h.y;
        // (whole rounds in an hour, along each axis)
        vec2 v = floor(vec2(cos(heading), sin(heading)) * speed * (BIRD_HOUR / BIRD_RANGE) + 0.5) * (BIRD_RANGE / BIRD_HOUR);
        vec2 across = vec2(-v.y, v.x) / max(length(v), 1e-3), sway = birdSwing(t, floor(28.0 + 30.0 * h.z), ff * 2.1);
        vec2 place = h.zy * BIRD_RANGE + v * t + across * sway.x * (slow ? 3.0 : 10.0);
        vec2 go = v + across * sway.y * (slow ? 3.0 : 10.0);
        vec2 rel = mod(place - cameraPosition.xz + 0.5 * BIRD_RANGE, BIRD_RANGE) - 0.5 * BIRD_RANGE;
        vec2 lap = floor((place - cameraPosition.xz + 0.5 * BIRD_RANGE) / BIRD_RANGE);       // (changes only when the way wraps round, 360 blocks off)
        vec3 who = hash33(vec3(lap + ff * 13.7, float(worldDay % 61) + 5.0 + ff * 0.71));
        if (who.x > (slow ? 0.60 : 0.46)) continue;                             // (most of the time nobody comes this way)
        // 0 geese, 1 small birds, 2 a pair, 3 one, 4 a circling one, 5 gulls
        int kind = slow ? 4 : (who.y < 0.20 ? 0 : (who.y < 0.45 ? 1 : (who.y < 0.66 ? 2 : (who.y < 0.84 ? 3 : (nearSea > 0.4 || inOcean > 0.4 ? 5 : 2)))));
#ifdef BIRD_TEST
        kind = f == 5 ? 4 : (f == 4 ? 5 : f);                                   // (to look at them: one kind on each way, see below)
#endif
        float room = kind == 0 ? 34.0 : (kind == 1 || kind == 5 ? 17.0 : (kind == 4 ? 34.0 : 7.0));
        vec2 rise = birdSwing(t, floor(40.0 + 40.0 * who.z), who.z * 40.0);
        float height = (kind == 0 ? 120.0 + 34.0 * who.z : (kind == 1 ? 84.0 + 24.0 * who.z : (kind == 4 ? 122.0 + 44.0 * who.z : (kind == 5 ? 72.0 + 22.0 * who.z : 92.0 + 46.0 * who.z))));
        vec3 C = vec3(rel.x, height + 4.0 * rise.x - cameraPosition.y, rel.y);
#ifdef BIRD_TEST
        // (all six a few dozen blocks before the eye, side by side)
        vec3 ahead = -gbufferModelViewInverse[2].xyz, sideways = gbufferModelViewInverse[0].xyz, upward = gbufferModelViewInverse[1].xyz;
        C = ahead * (22.0 + 5.0 * ff) + sideways * (mod(ff, 3.0) - 1.0) * 13.0 + upward * (ff < 3.0 ? 7.0 : -3.0);
#endif
        float D = length(C), reach = room + 12.0;
        if (D > 310.0 + room || (D > reach && dot(rd, C) < D * cos(min(reach / D, 1.5)))) continue;
        vec3 vel = vec3(go.x, 4.0 * rise.y, go.y);
        vec3 lead = normalize(vel), flank = normalize(cross(lead, vec3(0.0, 1.0, 0.0)) + vec3(1e-4, 0.0, 0.0));
        int count = kind == 0 ? 7 + int(who.z * 7.0) : (kind == 1 ? 8 + int(who.z * 8.0) : (kind == 2 ? 2 : (kind == 5 ? 3 + int(who.z * 4.0) : 1)));
        for (int i = 0; i < count; i++) {
            float fi = float(i);
            vec3 g = hash33(vec3(fi + 2.0, ff + lap.x * 0.31, 9.0 + lap.y * 0.17));
            vec3 pos = C, move = vel;
            float bank = 0.0, size = 0.7, wing = 1.0, span = 1.0, tail = 0.35, flap, tip;
            float beat, busy;
            if (kind == 0) {                                    // a skein of geese: a loose wedge behind the leader, everyone bobbing a little
                float rank = floor((fi + 1.0) * 0.5);
                vec2 bob = birdSwing(t, 420.0 + floor(200.0 * g.x), fi);
                pos += -lead * (rank * 3.6 + 1.3 * g.x) + flank * (rank * 3.0 + 0.9 * g.y) * (i % 2 == 0 ? 1.0 : -1.0) + vec3(0.0, 0.9 * g.z + 0.35 * bob.x, 0.0);
                move.y += 0.35 * bob.y;
                size = 0.95 * (0.9 + 0.2 * g.z); wing = 0.95; tail = 0.25;
                beat = t * (19.0 + 3.0 * g.y) + g.x * 40.0; busy = 1.0;
                flap = 0.12 + 0.52 * sin(beat); tip = 0.05 + 0.50 * sin(beat - 0.9);
            } else if (kind == 1) {                             // small birds: a cloud of them that tumbles along, beating hard and bounding with the wings shut
                vec2 a = birdSwing(t, 560.0 + floor(400.0 * g.x), g.y * 30.0), b = birdSwing(t, 700.0 + floor(400.0 * g.z), g.x * 30.0), c = birdSwing(t, 620.0 + floor(300.0 * g.y), g.z * 30.0);
                pos += (g - 0.5) * vec3(17.0, 6.0, 17.0) + vec3(a.x, 0.45 * b.x, c.x) * 2.0;
                move += vec3(a.y, 0.45 * b.y, c.y) * 2.0;
                size = 0.34 * (0.85 + 0.35 * g.y); wing = 1.45; tail = 0.55;
                beat = t * (50.0 + 10.0 * g.z) + g.x * 40.0; busy = smoothstep(-0.35, 0.05, birdSwing(t, 1500.0 + floor(400.0 * g.x), g.y * 20.0).x);
                flap = mix(-0.25, 0.80 * sin(beat), busy); tip = mix(-0.45, 0.60 * sin(beat - 0.8), busy); span = mix(0.30, 1.0, busy);
            } else if (kind == 4) {                             // one that circles on the warm air, the wings held, a beat now and then
                float n = floor(120.0 + 60.0 * g.x), w = 6.2831853 * n / BIRD_HOUR, a = w * t + g.y * 6.28, R = 20.0 + 12.0 * g.z;
                pos += vec3(cos(a), 0.0, sin(a)) * R;
                move += vec3(-sin(a), 0.0, cos(a)) * R * w;
                bank = -0.42; size = 1.45; wing = 1.55; tail = 0.95;
                beat = t * 9.0 + g.x * 40.0; busy = smoothstep(0.80, 0.93, birdSwing(t, 130.0, g.z * 17.0).x);
                flap = mix(0.14, 0.42 * sin(beat), busy); tip = mix(0.30, 0.45 * sin(beat - 0.8), busy);
            } else {                                            // a pair that weaves, one on its own, gulls that hang on the wind
                vec2 a = birdSwing(t, 230.0 + floor(200.0 * g.x), g.y * 30.0), b = birdSwing(t, 310.0 + floor(200.0 * g.z), g.x * 30.0);
                if (kind == 2) pos += flank * (i == 0 ? -1.3 : 1.3) + lead * (i == 0 ? 0.7 : -0.7);
                if (kind == 5) pos += (g - 0.5) * vec3(24.0, 8.0, 24.0);
                pos += flank * a.x * 1.6 + vec3(0.0, b.x * 0.9, 0.0);
                move += flank * a.y * 1.6 + vec3(0.0, b.y * 0.9, 0.0);
                bank = clamp(-a.x * 0.30, -0.35, 0.35);
                size = kind == 5 ? 0.92 : 0.55 + 0.25 * g.y; wing = kind == 5 ? 0.80 : 1.05; span = kind == 5 ? 1.12 : 1.0; tail = kind == 5 ? 0.45 : 0.35;
                beat = t * (kind == 5 ? 14.0 : 26.0 + 6.0 * g.z) + g.x * 40.0; busy = smoothstep(-0.20, 0.40, birdSwing(t, 300.0 + floor(150.0 * g.z), g.x * 17.0 + fi).x);
                flap = mix(0.16, 0.70 * sin(beat), busy); tip = mix(kind == 5 ? -0.18 : 0.10, 0.55 * sin(beat - 0.9), busy);
            }
            float d = length(pos);
            if (d < 22.0) {                                     // whoever comes too close: it swerves aside and up, and is still there
                float near = sqr(1.0 - d / 22.0);
                vec3 away = normalize(pos + vec3(0.0, 0.35 * d + 0.5, 0.0));
                pos += away * near * 9.0;
                move += away * near * 14.0;                        // (and it turns its nose that way, or it would slide)
                d = length(pos);
            }
            if (d > maxDist) continue;                          // (something nearer stands there)
            float c = birdShape(rd, pos, normalize(move), bank, flap, tip, span, size, wing, tail, pixelAngle) * (1.0 - smoothstep(190.0, 300.0, d));
            if (c > cover) {
                cover = c; far = d;
                coat = kind == 5 ? vec3(0.62, 0.64, 0.66) : (kind == 0 ? vec3(0.085, 0.070, 0.055) : (kind == 4 ? vec3(0.070, 0.045, 0.028) : vec3(0.050, 0.045, 0.042)));
            }
        }
    }
    cover *= day * thin;
    if (cover <= 0.0) return;
    // lit by the sky and a little by the sun, and further off more and more of the air before it
    vec3 lit = coat * (stateFetch(STATE_LIGHT) * 0.55 + shIrradiance(stateSkySH(), vec3(0.0, 1.0, 0.0)) * 0.85);
    color = mix(color, mix(lit, color, 0.85 * smoothstep(50.0, 320.0, far)), cover * 0.93);
}

#endif // ALV_BIRDS

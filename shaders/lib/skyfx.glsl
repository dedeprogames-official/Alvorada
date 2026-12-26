#ifndef ALV_SKYFX
#define ALV_SKYFX

/*
    The rare things in the sky: lightning bolts, the aurora, shooting stars.
    Needs common.glsl, atmosphere.glsl, noise.glsl.
*/

// ------------------------------------------------------------------------------------------------
// Birds. A few small flocks wander across the country on wide, slow curves. Each bird is two wings on a
// hinge: some beats, then a glide. Far away they are a speck, and fade into the air like everything else.
// ------------------------------------------------------------------------------------------------
float segmentDistance(vec2 p, vec2 a, vec2 b, out float along) {
    vec2 ab = b - a;
    along = saturate(dot(p - a, ab) / max(dot(ab, ab), 1e-9));
    return length(p - a - ab * along);
}
// Returns how much of the sky a bird hides in this direction, 0..1
float renderBirds(vec3 rd, float pixelAngle) {
    float day = smoothstep(0.02, 0.16, gSunDir.y) * (1.0 - smoothstep(0.02, 0.25, rainStrength));
    if (day <= 0.0 || rd.y < 0.0) return 0.0;
    const float RANGE = 460.0;                                  // the pattern of flocks repeats after this many blocks
    float cover = 0.0;
    for (int f = 0; f < 5; f++) {
        float ff = float(f);
        vec3 h = hash33(vec3(ff * 7.0 + 1.0, 3.0, float(worldDay % 64)));
        float w = (0.045 + 0.030 * h.x) * (h.y < 0.5 ? -1.0 : 1.0);            // turning rate
        float R = 60.0 + 90.0 * h.z;
        float a = gTime * w + ff * 1.9;
        vec2 hub = (h.yz + 0.17 * ff) * RANGE;
        vec2 c = hub + R * vec2(cos(a), sin(a)) + 34.0 * vec2(sin(a * 3.1 + ff), cos(a * 2.3));
        vec2 rel = mod(c - cameraPosition.xz + 0.5 * RANGE, RANGE) - 0.5 * RANGE;
        float alt = 104.0 + 40.0 * h.x + 7.0 * sin(a * 2.7) - min(cameraPosition.y, 90.0);
        vec3 flock = vec3(rel.x, alt, rel.y);
        float D = length(flock);
        if (D < 34.0 || D > 320.0 || dot(rd, flock) < D * cos(min(0.06 + 34.0 / D, 1.0))) continue;
        vec3 dir = normalize(vec3(-sin(a), 0.05 * cos(a * 2.7), cos(a)) * sign(w));
        vec3 side = normalize(cross(dir, vec3(0.0, 1.0, 0.0)));
        int count = 5 + int(h.y * 5.0);
        for (int i = 0; i < count; i++) {
            float fi = float(i);
            vec3 g = hash33(vec3(fi, ff, 9.0));
            // a loose wedge behind the leader, everyone bobbing a little
            float wing = floor((fi + 1.0) * 0.5);
            vec3 pos = flock - dir * (wing * 5.0 + 3.2 * g.x) + side * (wing * 4.3 + 2.4 * g.y) * (i % 2 == 0 ? 1.0 : -1.0)
                     + vec3(0.0, 2.4 * g.z + 0.7 * sin(gTime * (0.5 + g.x) + fi), 0.0);
            float d = length(pos);
            vec3 to = pos / d;
            float size = 1.45 * (0.85 + 0.3 * g.z);                        // half a wing span, blocks
            if (dot(rd, to) < cos(min(size * 1.3 / d + 2.0 * pixelAngle, 1.0))) continue;
            // the plane facing the eye
            vec3 ex = normalize(cross(vec3(0.0, 1.0, 0.0), to));
            vec3 ey = cross(to, ex);
            vec2 p = vec2(dot(rd, ex), dot(rd, ey)) / max(dot(rd, to), 1e-3) * d;
            float beat = gTime * (5.2 + 1.4 * g.y) + g.x * 40.0;
            float busy = smoothstep(-0.25, 0.35, sin(gTime * 0.55 + g.z * 17.0 + fi));        // beats, then glides
            float flap = mix(0.16, 0.75 * sin(beat), busy);
            float tipLag = mix(0.10, 0.55 * sin(beat - 0.9), busy);
            float px = d * pixelAngle;
            vec2 fore = vec2(dot(dir, ex), dot(dir, ey)) * size;
            float along;
            float m = segmentDistance(p, fore * 0.26, fore * -0.30, along) - size * mix(0.055, 0.085, 4.0 * along * (1.0 - along));
            // (seen from below a wing is broad, seen from the side it is a line)
            float broad = mix(0.030, 0.135, abs(to.y));
            for (int s = -1; s <= 1; s += 2) {
                vec3 arm = side * float(s) * cos(flap) + vec3(0.0, sin(flap), 0.0);
                vec3 elbow3 = arm * 0.46 * size + dir * 0.09 * size;
                vec3 tip3 = elbow3 + (side * float(s) * cos(tipLag) + vec3(0.0, sin(tipLag), 0.0)) * 0.56 * size - dir * 0.26 * size;
                vec2 elbow = vec2(dot(elbow3, ex), dot(elbow3, ey)), tip = vec2(dot(tip3, ex), dot(tip3, ey));
                float k;
                m = min(m, segmentDistance(p, fore * 0.03, elbow, k) - size * broad * mix(1.10, 0.92, k));
                m = min(m, segmentDistance(p, elbow, tip, k) - size * broad * mix(0.92, 0.07, k * k));
            }
            float soft = max(px, 0.012);
            float b = smoothstep(soft * 0.75, -soft * 0.75, m);
            cover = max(cover, b * (1.0 - smoothstep(170.0, 320.0, d)));
        }
    }
    return cover * day * 0.86;
}

// ------------------------------------------------------------------------------------------------
// Halos. Six-sided ice crystals bend light by at least 22 degrees, red a little less than blue: that draws
// a ring with a sharp, reddish inner edge around the sun, or the moon. Crystals that float flat like
// falling leaves put two bright, coloured "sun dogs" beside it, and from their undersides a low sun is
// mirrored into a pillar of light. ice: how much of it there is in this direction (0..1).
// ------------------------------------------------------------------------------------------------
vec3 renderHalo(vec3 rd, vec3 L, vec3 irr, float ice) {
    float c = dot(rd, L);
    if (c < 0.64 || ice <= 0.002) return vec3(0.0);
    const float DEG = 57.29578;
    float th = acos(min(c, 1.0)) * DEG;
    vec3 e = th - vec3(21.4, 21.9, 22.5);
    vec3 ring = smoothstep(vec3(-0.5), vec3(0.45), e) * exp(-max(e, vec3(0.0)) / vec3(2.2, 2.7, 3.4));
    vec3 outer = th - vec3(45.2, 46.0, 47.0);
    ring += 0.16 * smoothstep(vec3(-0.8), vec3(0.8), outer) * exp(-max(outer, vec3(0.0)) / 3.5);
    float alt = asin(clamp(L.y, -1.0, 1.0)) * DEG;
    float el = asin(clamp(rd.y, -1.0, 1.0)) * DEG - alt;
    vec2 a = normalize(rd.xz + vec2(1e-5, 0.0)), b = normalize(L.xz + vec2(0.0, 1e-5));
    float az = acos(clamp(dot(a, b), -1.0, 1.0)) * DEG * max(cos(alt / DEG), 0.05);
    float low = 1.0 - smoothstep(18.0, 42.0, alt);
    vec3 d = az - vec3(21.5, 22.2, 23.2);
    vec3 dogs = smoothstep(vec3(-0.6), vec3(0.6), d) * exp(-max(d, vec3(0.0)) / vec3(1.3, 1.9, 3.6)) * exp(-sqr(el / 1.5)) * low;
    float pillar = exp(-sqr(az / 1.1)) * exp(-abs(el) / 6.5) * (1.0 - smoothstep(1.5, 9.0, alt)) * smoothstep(-1.0, 1.0, rd.y * DEG);
    float moon = mix(2.0, 1.0, gDayFactor);                    // (faint light, but the eye is wide open)
    return irr * ice * moon * (ring * 0.045 + dogs * 0.40 + vec3(1.0, 0.72, 0.46) * pillar * 0.45);
}

// ------------------------------------------------------------------------------------------------
// Lightning bolt. The strike itself (where, when, how bright) is decided in common.glsl and shared by
// the clouds, the fog and the land; this draws the channel: a fractal line with a few branches that
// hangs from the cloud base, always at least a pixel wide.
// ------------------------------------------------------------------------------------------------
float noise1(float x) {
    float i = floor(x);
    float f = x - i;
    return mix(hash11(i), hash11(i + 1.0), f * f * (3.0 - 2.0 * f));
}
float boltPath(float s, float seed) {
    float x = 0.0, a = 0.16, f = 2.6;
    for (int i = 0; i < 6; i++) {
        x += (noise1(s * f + seed * 91.7 + float(i) * 37.0) - 0.5) * a;
        f *= 2.17;
        a *= 0.55;
    }
    return x;
}
// top, bottom: world heights between which it runs. Returns its brightness
float boltShape(vec3 rd, float pixelAngle, float top, float bottom, float scale) {
    if (gStrike <= 0.01 || gStrikeSeed.y < 0.5) return 0.0;
    float D = length(gStrikePos.xz);
    vec2 dir = gStrikePos.xz / max(D, 1.0);
    float fw = dot(rd.xz, dir);
    if (fw < 0.08) return 0.0;
    float y = cameraPosition.y + rd.y / fw * D;                     // height at which the ray meets the bolt's plane
    float u = (rd.z * dir.x - rd.x * dir.y) / fw * D;               // sideways distance from its axis
    float H = top - bottom;
    float s = (top - y) / H;
    if (s < 0.0 || s > 1.0 || abs(u) > H) return 0.0;
    float seed = gStrikeSeed.x;
    float px = D * pixelAngle;
    const float e = 0.003;
    float x0 = boltPath(s, seed);
    float dx = (boltPath(s + e, seed) - x0) / e;
    float d = abs(u - x0 * H) / sqrt(1.0 + dx * dx);
    float w = max(0.45 * scale, 0.85 * px);
    float v = exp(-sqr(d / w)) + 0.10 * w / (d + w) * exp(-d / (H * 0.10));
    for (int i = 0; i < 7; i++) {
        float h1 = hash11(seed * 53.0 + float(i) * 1.37);
        float h2 = hash11(seed * 31.0 + float(i) * 2.91 + 5.0);
        float sb = 0.06 + 0.72 * h1;
        float len = 0.10 + 0.30 * h2;
        float q = (s - sb) / len;
        if (q < 0.0 || q > 1.0) continue;
        float side = hash11(seed * 17.0 + float(i) * 4.1) < 0.5 ? -1.0 : 1.0;
        float own = float(i) * 0.31 + seed;
        float xb = boltPath(sb, seed) + side * (s - sb) * (0.35 + 0.75 * h2) + (boltPath(s, own) - boltPath(sb, own)) * 0.9;
        float xb2 = boltPath(sb, seed) + side * (s + e - sb) * (0.35 + 0.75 * h2) + (boltPath(s + e, own) - boltPath(sb, own)) * 0.9;
        float db = abs(u - xb * H) / sqrt(1.0 + sqr((xb2 - xb) / e));
        float wb = max(0.25 * scale, 0.75 * px);
        v += (exp(-sqr(db / wb)) + 0.05 * wb / (db + wb) * exp(-db / (H * 0.06))) * 0.55 * (1.0 - q);
    }
    return v;
}

vec3 renderBolt(vec3 rd, float pixelAngle) {
    if (gStrike <= 0.01) return vec3(0.0);
    return vec3(0.72, 0.80, 1.0) * boltShape(rd, pixelAngle, CLOUD_ALTITUDE + 50.0, 62.0, 1.0) * gStrike * 26.0 * exp(-length(gStrikePos.xz) / 3800.0);
}

// ------------------------------------------------------------------------------------------------
// Aurora. Curtains of light standing on a ring high above: a ridge in a swirling 2D field, extruded
// upwards. Oxygen glows green at the bottom, thins out through teal to red and violet at the top.
// ------------------------------------------------------------------------------------------------
float auroraAmount() {
#ifdef AURORA
    float night = (1.0 - smoothstep(-0.24, -0.10, gSunDir.y));
    if (night <= 0.0) return 0.0;
    // nearly every night in the cold, one night in six elsewhere
    float lucky = step(hash11(float(worldDay) * 1.618 + 3.0), 0.17);
    return night * max(coldSky, lucky * 0.75) * (1.0 - rainStrength) * AURORA_BRIGHTNESS;
#else
    return 0.0;
#endif
}
float auroraField(vec2 q, float t) {
    q += (noise2v(q * 0.55 + t * 0.020) - 0.5) * 2.4;
    q += (noise2v(q * 1.60 - t * 0.035 + 9.0) - 0.5) * 0.75;
    float n = noise2(q * vec2(0.55, 1.25) + 3.0);
    float ridge = 1.0 - abs(n * 2.0 - 1.0);
    return pow(ridge, 11.0);
}
vec3 renderAurora(vec3 rd, float dither) {
    float amount = auroraAmount();
    if (amount <= 0.003 || rd.y < 0.035) return vec3(0.0);
    const int N = 34;
    vec3 acc = vec3(0.0);
    float fade = smoothstep(0.035, 0.20, rd.y);
    for (int i = 0; i < N; i++) {
        float h = (float(i) + dither) / float(N);                 // 0 at the lower hem .. 1 at the top
        float alt = 1.0 + h * 1.15;
        vec2 q = rd.xz / (rd.y + 0.10) * alt * 2.1;
        float f = auroraField(q, gTime);
        if (f < 0.004) continue;
        // rays: fine vertical striation that races along the curtain
        float rays = 0.45 + 1.1 * noise2(q * 9.0 + vec2(gTime * 0.35, -gTime * 0.21));
        float prof = smoothstep(0.0, 0.07, h) * exp(-h * 3.4);
        vec3 c = mix(vec3(0.10, 1.00, 0.42), vec3(0.16, 0.62, 0.95), smoothstep(0.10, 0.42, h));
        c = mix(c, vec3(0.78, 0.22, 0.85), smoothstep(0.30, 0.80, h));
        acc += c * (f * rays * prof);
    }
    float breath = 0.55 + 0.65 * noise2(vec2(gTime * 0.06, 4.0));
    return acc * (3.0 / float(N)) * amount * fade * breath * 0.095;
}

// ------------------------------------------------------------------------------------------------
// Shooting stars: now and then one, somewhere, for half a second. (There was one every nine seconds, and nobody wishes for anything that often)
// ------------------------------------------------------------------------------------------------
vec3 renderMeteors(vec3 rd, float pixelAngle) {
#ifdef SHOOTING_STARS
    const float PERIOD = 5.5;
    float k = floor(gTime / PERIOD);
    float f = gTime - k * PERIOD;
    float h = hash11(k * 0.917 + 2.0);
    if (h > 0.15) return vec3(0.0);
    float life = (f - hash11(k * 3.3) * (PERIOD - 1.2)) / mix(0.45, 0.95, hash11(k * 7.7));
    if (life < 0.0 || life > 1.0) return vec3(0.0);
    float az = TAU * hash11(k * 1.73 + 0.5);
    float el = mix(0.35, 1.15, hash11(k * 2.91 + 0.2));
    vec3 a = vec3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
    vec3 side = normalize(cross(a, vec3(0.0, 1.0, 0.0)));
    float tilt = mix(-0.9, 0.9, hash11(k * 4.7));
    vec3 dir = normalize(side * cos(tilt) - cross(side, a) * sin(tilt) * sign(hash11(k * 5.1) - 0.35));
    vec3 rel = rd - a * dot(rd, a);
    if (dot(rd, a) < 0.5) return vec3(0.0);
    float along = dot(rel, dir);
    float across = length(rel - dir * along);
    float head = mix(-0.16, 0.16, life);
    float tail = 0.13 * smoothstep(0.0, 0.25, life);
    float q = (head - along) / max(tail, 1e-3);                  // 0 at the head, 1 at the end of the tail
    if (q < -0.02 || q > 1.0) return vec3(0.0);
    float w = pixelAngle * mix(0.9, 0.6, saturate(q));
    float b = exp(-sqr(across / w)) * pow(1.0 - saturate(q), 2.2) * sin(PI * life);
    return vec3(0.85, 0.95, 1.0) * b * 0.55 * (1.0 - smoothstep(-0.22, -0.08, gSunDir.y));
#else
    return vec3(0.0);
#endif
}

#ifdef ALV_CLOUDS
// ------------------------------------------------------------------------------------------------
// Rain seen from afar: grey shafts hanging from the heavy parts of the deck, leaning with the wind
// ------------------------------------------------------------------------------------------------
vec3 renderRainShafts(vec3 rd, vec3 color, float dither) {
    float amount = rainStrength * (1.0 - max(dryStorm, snowStorm));
    float hl = length(rd.xz);
    if (amount < 0.01 || rd.y < 0.0 || hl < 0.2) return color;
    vec2 dir = rd.xz / hl;
    vec2 side = vec2(-dir.y, dir.x);
    float slope = rd.y / hl;
    vec3 glow = stateFetch(STATE_HORIZON);
    float base = CLOUD_ALTITUDE + 34.0;
    for (int i = 0; i < 5; i++) {
        float D = 5600.0 * pow(0.66, float(i) + dither);            // (a few sheets at set distances would draw their tops as arcs)
        float y = cameraPosition.y + slope * D;
        float k = (y - 62.0) / (base - 62.0);
        if (k > 1.0) continue;
        vec2 P = cameraPosition.xz + dir * D;
        vec2 wxz = P * CLOUD_SCALE + CLOUD_WIND.xz * (gTime - (1.0 - k) * 14.0);
        vec2 wm = cloudWeatherMap(wxz);
        float n = noise2(wxz * (1.0 / 1300.0) + float(i) * 7.0) * 0.7 + noise2(wxz * (1.0 / 520.0) + 3.0) * 0.3;
        float heavy = smoothstep(0.52, 0.80, n + wm.x * 0.35 + 0.06 * thunderStrength);
        if (heavy <= 0.0) continue;
        // the streaks: fine across, long along the fall
        float u = dot(P, side) + (1.0 - k) * 46.0;
        float streak = noise2(vec2(u * 0.030, y * 0.004 + gTime * 0.55 + float(i) * 9.0)) * 0.6
                     + noise2(vec2(u * 0.105, y * 0.011 + gTime * 1.30)) * 0.4;
        // (a shaft has no top: it is the cloud itself coming down, so it melts into the base)
        float o = amount * heavy * (0.35 + 0.95 * streak) * mix(0.62, 1.0, k) * (1.0 - smoothstep(0.45, 1.0, k)) * 0.62 * smoothstep(0.0, 0.05, rd.y);        // (below the horizon there are none: no hard line there)
        vec3 c = glow * mix(0.46, 0.34, thunderStrength);
        if (gStrike > 0.01) {
            vec2 q = dir * D - gStrikePos.xz;
            c += STRIKE_COLOR * gStrike * 0.55 / (1.0 + dot(q, q) / 250000.0);
        }
        color = mix(color, c, saturate(o));
    }
    return color;
}
#endif

#endif // ALV_SKYFX

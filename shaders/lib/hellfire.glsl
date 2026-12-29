#ifndef ALV_HELLFIRE
#define ALV_HELLFIRE

#include "/lib/lava.glsl"

// ------------------------------------------------------------------------------------------------
// The violence of the Nether: fountains out of the sea, burning debris out of the roof, lightning in the smoke.
// Needs inferno, lava, skyfx (the bolt), gbuffer, colortex3 and the depth textures
// ------------------------------------------------------------------------------------------------

// is the surface of the lava at this point (relative to the eye) to be seen?
bool lavaInSight(vec3 p) {
    vec3 v = playerToView(p);
    if (v.z > -1.0) return false;
    vec2 uv = viewToScreen(v).xy;
    if (minOf(min(uv, 1.0 - uv)) < 0.0) return false;
    ivec2 q = ivec2(uv * viewSize());
    return (int(texelFetch(colortex3, q, 0).a * 255.0) & 63) == MAT_LAVA && abs(linearDepth(sceneDepth1(q)) + v.z) < 2.0 + -v.z * (0.03 + 1.4 / max(-p.y, 1.0));      // (the swell shifts it)
}
// ... and where the foot is outside of the picture, the map of the sea is asked: the spray must not go out because one looks a little higher
bool lavaThere(vec3 p) {
    vec3 v = playerToView(p);
    vec2 uv = viewToScreen(v).xy;
    if (v.z <= -1.0 && minOf(min(uv, 1.0 - uv)) >= 0.0) return lavaInSight(p);
#if !defined VOXY_PATCH && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && defined COLORED_LIGHT
    vec2 c = p.xz + cameraPositionFract.xz + 96.0;
    if (minOf(min(c, 192.0 - c)) > 2.0) { vec2 r = textureLod(lavaTex, c / 192.0, 0.0).rg; return r.y > 0.5 && r.x > LAVA_LEVEL + 24.0; }
#endif
    return false;
}

// A lump of melt at p (relative to the eye) that moves with v. heat 1 .. 0. It is a solid thing with an edge, no glow
// painted into the air: what light there is around it comes from the bloom, as with the lava itself.
void fireDrop(inout vec4 o, vec3 rd, float dist, float pixelAngle, vec3 p, vec3 v, float radius, float heat) {
    float along = dot(p, rd);
    if (along < 0.5 || along > dist + 0.3) return;
    vec3 off = p - rd * along, vt = v - rd * dot(v, rd);
    float vl = length(vt);
    // (it is drawn out along its path)
    vec3 dirV = vl > 1e-3 ? vt / vl : vec3(0.0);
    float a = dot(off, dirV), stretch = 1.0 + min(vl * 0.085, 1.8);
    float d = length(vec2(a / stretch, length(off - dirV * a)));
    float px = along * pixelAngle, r = max(radius, px * 0.5);
    float cover = (1.0 - smoothstep(r - px * 0.6, r + px * 0.6, d)) * min(sqr(radius / r), 1.0);
    if (cover <= 0.002) return;
    // brightest in the middle, where one looks deepest into it
    float deep = sqrt(max(1.0 - sqr(min(d / r, 1.0)), 0.0));
    float m = saturate(heat * (0.18 + 0.78 * deep * deep));
    vec3 c = mix(vec3(0.50, 0.035, 0.003), vec3(1.0, 0.205, 0.010), smoothstep(0.0, 0.46, m));
    c = mix(c, vec3(1.0, 0.56, 0.070), smoothstep(0.46, 1.0, m));
    cover *= 1.0 - o.a;
    o += vec4(c * (0.30 + 0.80 * m), 1.0) * cover;
}

// Every now and then the sea throws up a fountain (it bulges first: see lava.glsl)
void renderBursts(inout vec4 o, vec3 rd, float dist, float pixelAngle) {
    vec2 base = cameraPosition.xz;
    float flatR = max(length(rd.xz), 1e-3);
    vec2 last = vec2(1e9);
    for (int i = 0; i < 9; i++) {
        vec2 cell = floor((base + rd.xz / flatR * (12.0 + 21.0 * float(i))) / BURST_CELL);
        if (cell == last) continue;
        last = cell;
        vec4 b = lavaBurst(cell, gTime);
        float age = b.z - 0.7;
        if (age < 0.0 || age > 5.0) continue;
        vec3 site = vec3(b.x - base.x, LAVA_LEVEL - cameraPosition.y, b.y - base.y);
        // far from its axis there is nothing to see
        float s = dot(site.xz, rd.xz) / (flatR * flatR);
        if (s < 1.0 || length(rd.xz * s - site.xz) > 12.0 || rd.y * s < site.y - 4.0 || rd.y * s > site.y + 26.0) continue;
        if (!lavaThere(site)) continue;
        float power = mix(0.70, 1.20, b.w);
        for (int n = 0; n < 52; n++) {
            vec3 q = hash33(vec3(float(n) + 0.5, b.w * 91.0, 17.0));
            float t = age - 2.7 * q.x * sqrt(q.x) - 0.10 * q.y;
            if (t <= 0.0) continue;
            float a = TAU * q.z, out_ = mix(0.5, 3.6, q.y);
            vec3 v0 = vec3(cos(a) * out_, mix(7.0, 16.5, fract(q.x * 7.3)) * power, sin(a) * out_);
            vec3 p = site + v0 * t - vec3(0.0, 7.2 * t * t, 0.0);
            if (p.y < site.y - 0.1) continue;
            fireDrop(o, rd, dist, pixelAngle, p, v0 - vec3(0.0, 14.4 * t, 0.0), mix(0.050, 0.27, sqr(fract(q.z * 5.1))), 1.05 * exp(-t * 0.55));
        }
    }
}

// Burning rock breaks out of the roof and falls through the smoke: a lump, and the crumbs it loses
void renderDebris(inout vec4 o, vec3 rd, float dist, float pixelAngle) {
    const float PERIOD = 6.5;
    for (int j = 0; j < 2; j++) {
        float clock = gTime + float(j) * 3.1, k = floor(clock / PERIOD), t = clock - k * PERIOD;
        vec3 r = hash33(vec3(k, float(j), 71.0)), r2 = hash33(vec3(k, float(j), 93.0));
        if (r.x > 0.60 || t > 3.6) continue;
        vec3 v = vec3((r2.x - 0.5) * 13.0, -3.0, (r2.y - 0.5) * 13.0);
        // (a place in the world, in the square of 160 blocks one stands in: it used to be so many blocks from the eye, and the lump walked along)
        vec2 square = floor(cameraPosition.xz / 160.0), spot = (square + hash33(vec3(square + vec2(k, float(j) * 37.0), 5.0)).xy) * 160.0;
        vec3 p0 = vec3(spot.x - cameraPosition.x, 104.0 - cameraPosition.y, spot.y - cameraPosition.z);
        if (dot(p0.xz, p0.xz) < 400.0) continue;
        for (int n = 0; n < 14; n++) {
            float tt = t - float(n) * 0.038;                                             // the lump first, then its crumbs
            if (tt <= 0.0) break;
            vec3 p = p0 + v * tt - vec3(0.0, 5.5 * tt * tt, 0.0);
            if (p.y + cameraPosition.y < LAVA_LEVEL) continue;
            float f = (1.0 - float(n) / 14.0) * smoothstep(0.0, 0.35, t);                  // (it breaks loose, it does not appear)
            vec3 jitter = (hash33(vec3(float(n) + 0.5, k, 3.0)) - 0.5) * 0.9 * (1.0 - f);
            fireDrop(o, rd, dist, pixelAngle, p + jitter, v - vec3(0.0, 11.0 * tt, 0.0), n == 0 ? 0.34 * mix(0.7, 1.2, r2.z) : mix(0.03, 0.14, f * f), n == 0 ? 0.95 : 0.85 * f);
        }
    }
}

// lays it over the picture; returns how much of the pixel is fire now
float renderHellfire(inout vec3 color, vec3 rd, float dist, float pixelAngle) {
    float share = 0.0;
#ifdef NETHER_PARTICLES
    vec4 o = vec4(0.0);
    renderBursts(o, rd, dist, pixelAngle);
    renderDebris(o, rd, dist, pixelAngle);
    color = color * (1.0 - o.a) + o.rgb * (3.4 / max(stateFetch(STATE_EXPOSURE).r, 0.25));
    share = o.a;
#endif
    // lightning between the smoke and the land
    float toBolt = length(gStrikePos.xz), along = max(dot(rd.xz, gStrikePos.xz) / max(toBolt, 1.0), 0.08);      // (the bolt hangs in an upright plane: how far this ray runs to it)
    if (gStrike > 0.01 && dist > toBolt / along) {
        vec3 c = boltShape(rd, pixelAngle, 106.0, mix(34.0, 72.0, fract(gStrikeSeed.x * 11.0)), 1.0) * mix(HELL_STRIKE, vec3(1.0, 0.62, 0.30), 0.45) * gStrike * 5.0;
        share = max(share, saturate(luminance(c) / max(luminance(color + c), 1e-7)));
        color += c;
    }
    return share;
}

#endif // ALV_HELLFIRE

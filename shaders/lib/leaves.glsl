#ifndef ALV_LEAVES
#define ALV_LEAVES

/*
    Falling leaves. The air is cut into cells that sink and drift with the wind; some carry a leaf that
    sways and turns over on its way down. The map of nearby blocks (lib/voxel.glsl) decides which of them
    are really there: only those with the leaves of a tree above and nothing solid in between. The same
    map knows what colour that tree is.
    Needs common, noise, clouds, shadows, voxel; fireflies.glsl declares voxelTex.
*/

// The blade: three pairs of lobes, a pointed tip, a stalk, a midrib and veins. x across, y along (-1 foot,
// +1 tip), px: size of a pixel, all in half lengths of the leaf. Returns coverage and brightness
vec2 leafBlade(float x, float y, float px) {
    float ax = abs(x), t = saturate(y * 0.5 + 0.5);
    float w = 0.79 * sqrt(min(t * 1.9, 1.0)) * pow(1.0 - t, 0.72);
    w *= 0.88 + 0.22 * cos((t + 0.30 * ax) * 19.0 - 2.1);
    float s = px * 0.8 + 0.01;
    float blade = smoothstep(-s, s, w - ax) * smoothstep(-s, s, 1.0 - abs(y));
    float stalk = y < -0.8 ? smoothstep(-s, s, 0.045 + px * 0.25 - abs(x + 0.10 * sqr(y + 0.9))) * smoothstep(-1.36 - s, -1.36 + s, y) : 0.0;
    float rib = 1.0 - smoothstep(0.02, 0.075 + px, ax);
    float vein = smoothstep(0.80, 0.98, abs(fract((t - 0.55 * ax) * 6.0) - 0.5) * 2.0) * (1.0 - smoothstep(0.04, 0.14, px));
    float shade = (0.84 + 0.24 * smoothstep(-0.04 - px, 0.04 + px, x)) * (1.0 + 0.28 * rib) * (1.0 + 0.13 * vein);
    return vec2(max(blade, stalk), stalk > blade ? 0.70 : shade);
}
// A petal: small, rounded, with a notch at its tip
vec2 leafPetal(float x, float y, float px) {
    float e = 1.0 - length(vec2(x / 0.46, (y + 0.42 * max(y, 0.0) * exp(-sqr(x / 0.12))) / 0.60));
    float s = px * 1.6 + 0.02;
    return vec2(smoothstep(-s, s, e), 0.90 + 0.16 * saturate(0.5 - y));
}

// Returns premultiplied colour and coverage. amb: light of the sky from above
vec4 renderFallingLeaves(vec3 rd, float dist, float pixelAngle, vec3 sunC, vec3 amb) {
#if defined FALLING_LEAVES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
    if (isEyeInWater != 0 || dist < 0.5) return vec4(0.0);
    const float CELL = 1.8;
    const int STEPS = 28;
    const float LEN = 0.115;                                   // half length of a leaf, blocks
    const vec3 DRIFT = vec3(0.50, -0.78, 0.26);                // blocks per second
    float many = 0.17;                                         // (now and then one, not a shower of them: that is for the autumn)
    float autumn = 0.0;
#if SEASONS > 0
    autumn = smoothstep(2.0, 2.45, yearNow) * (1.0 - smoothstep(3.0, 3.4, yearNow));
    many = mix(many, 0.62, autumn) * (1.0 - 0.87 * smoothstep(3.1, 3.5, yearNow) * (1.0 - smoothstep(3.7, 4.0, yearNow)));
#endif
    many = min(many * (1.0 + 1.6 * thunderStrength * rainStrength), 0.8);
    vec3 base = eyePlace();
    vec3 origin = base - DRIFT * mod(gTime, 3600.0);           // the eye, seen from the sinking air
    vec3 pos = origin / CELL;
    vec3 cell = floor(pos);
    vec3 inv = 1.0 / (abs(rd) + 1e-5);
    vec3 stepDir = vec3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
    vec3 side = (stepDir * (cell - pos) + stepDir * 0.5 + 0.5) * inv;
    float far2 = min(dist, 30.0);
    for (int i = 0; i < STEPS; i++) {
        vec3 own = mod(cell, vec3(1000.0, 1560.0, 520.0));     // (the clock begins anew every hour, and the air has then moved by just so many cells: every leaf stays the one it was)
        vec3 h = hash33(own + 5.0);
        if (h.x < many) {
            vec3 h2 = hash33(own + 63.0);
            float t = gTime * (0.8 + 0.5 * h.y) + h.z * 60.0;
            vec3 c = (cell + 0.5) * CELL + (h2 - 0.5) * 0.7 + vec3(sin(t) * 0.34, 0.10 * cos(2.0 * t), sin(t * 0.83 + 1.0) * 0.28);
            vec3 rel = c - origin;
            float along = dot(rel, rd);
            float px = along * pixelAngle;
            if (along > 0.7 && along < far2 + 0.2 && dot(rel, rel) - along * along < sqr(LEN * 1.4 + px)) {
                // the plane of the leaf, turning over
                float a = t * (1.1 + 1.2 * h2.x);
                vec3 n = normalize(vec3(sin(a) * 0.9, cos(a * 0.8 + h2.y * 9.0) + 0.35, cos(a * 1.1) * 0.8));
                vec3 U = normalize(cross(n, vec3(h2.z - 0.5, 0.31, h2.x - 0.5)));
                vec3 W = cross(n, U);
                float dn = dot(rd, n);
                dn = abs(dn) < 0.12 ? (dn < 0.0 ? -0.12 : 0.12) : dn;      // (edge on it is still as thick as a leaf)
                vec3 q = rd * (dot(rel, n) / dn) - rel;
                vec2 uv = vec2(dot(q, U), dot(q, W)) / LEN;
                vec2 blade = leafBlade(uv.x, uv.y, px / LEN);
                vec2 bloom = leafPetal(uv.x * 1.9, uv.y * 1.9, 1.9 * px / LEN);      // (a petal is half the size of a leaf)
                if (max(blade.x, bloom.x) > 0.01) {
                    ivec3 v = ivec3(voxelCoord(rel));
                    uint tree = 0u;
                    if (insideVoxels(vec3(v)) && voxelKind(texelFetch(voxelTex, v, 0).r) == 0u) {
                        // back the way it came: straight up, or up and into the wind
                        vec3 from = voxelCoord(rel);
                        vec3 back = vec3(-DRIFT.x, 0.0, -DRIFT.z) / -DRIFT.y;
                        bool open0 = true, open1 = true;
                        for (int k = 1; k <= 17 && (open0 || open1); k++) {
                            vec3 q0 = from + vec3(0.0, float(k), 0.0);
                            vec3 q1 = q0 + back * float(k);
                            if (open0 && insideVoxels(q0)) {
                                uint up = texelFetch(voxelTex, ivec3(q0), 0).r;
                                if (voxelIsLeaf(up)) { tree = up; break; }
                                if (voxelKind(up) == VOX_SOLID) open0 = false;
                            }
                            if (open1 && insideVoxels(q1)) {
                                uint up = texelFetch(voxelTex, ivec3(q1), 0).r;
                                if (voxelIsLeaf(up)) { tree = up; break; }
                                if (voxelKind(up) == VOX_SOLID) open1 = false;
                            }
                        }
                    }
                    if (tree != 0u) {
                        vec3 pig = voxelLeafColor(tree) * 1.35;
                        // what falls is mostly dry: yellow, some of it brown (petals stay pink)
                        float l = luminance(pig);
                        bool petal = pig.r > pig.g * 1.1;
                        vec3 dry = mix(mix(vec3(1.45, 1.05, 0.22), vec3(1.55, 0.86, 0.40), h2.y),
                                       mix(vec3(1.75, 0.92, 0.12), vec3(2.60, 0.52, 0.14), h2.y), autumn);
                        float dried = mix(h.y < 0.35 ? 0.15 : 0.75, 0.95, autumn);
                        if (!petal && autumn < 0.5 && h2.z > 0.55) return vec4(0.0);          // (green trees hardly lose any)
                        if (!petal) pig = mix(pig, dry * l * 1.25, dried);
                        vec2 shape = petal ? bloom : blade;
                        // (one that drifts past the lens is out of focus and gone, not a disc across the picture)
                        float cover = shape.x * smoothstep(1.3, 3.2, along);
                        pig *= shape.y;
                        vec3 L = gLightDir;
                        float facing = abs(dot(normalize(n + W * uv.y * 0.45 + U * uv.x * 0.7), L));    // (it curls)
                        float through = pow4(saturate(dot(rd, L) * 0.5 + 0.5));      // the sun shining through it
                        vec3 sun = sunC * sampleShadowSimple(rel).rgb * cloudShadow(rel, L);
                        vec3 col = pig * (sun * (0.30 + 0.55 * facing + 1.1 * through) + amb);
                        cover *= 1.0 - smoothstep(22.0, 30.0, along);
                        return vec4(col * cover, cover);
                    }
                }
            }
        }
        float m = minOf(side);
        if (m * CELL > far2) break;
        vec3 mask = vec3(side.x <= m ? 1.0 : 0.0, side.y <= m ? 1.0 : 0.0, side.z <= m ? 1.0 : 0.0);
        side += mask * inv;
        cell += mask * stepDir;
    }
#endif
    return vec4(0.0);
}

#endif // ALV_LEAVES

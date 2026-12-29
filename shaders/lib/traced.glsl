#ifndef ALV_TRACED
#define ALV_TRACED

/*
    Traced light: the light of the shade, looked up instead of guessed.

    What lights a place the sun does not reach? The sky, as much of it as can be seen from there, and everything round about that stands in the sun and throws
    its light back. In a meadow half the world is sky. At the bottom of a street between towers it is a strip overhead, and most of the light comes from the
    sunny front across the road, in the colour of its stone. A rule that knows only "the sky is open above" lights both alike, and a city looks like a model
    of a city on a table.

    There is a map of the blocks around the camera already (voxel.glsl, made for the lamps). Rays are sent through it from every surface, spread the way a
    matt surface gathers light, cell by cell to the first block in the way or out to the open:
      - what gets out brings back the piece of sky it runs into, with the clouds in it
      - what hits a block brings back the light on that face: the colour of the block, times the sun if it shines there (the shadow map knows), times a
        share of the sky
      - leaves let some of it through and tint it, panes of glass as well
    A few rays per pixel are noise; gathered over some dozens of frames and evened out over neighbours on the same surface they are light.

    Needs common, atmosphere, clouds, shadows, voxel, lighting.
*/
#if defined TRACED_LIGHT && defined INDIRECT_LIGHT && AO_QUALITY > 0 && defined VOXEL_LIGHT && !defined NO_SKY_WORLD
    #define TRACED
#endif

#if defined TRACED && defined TRACER
uniform usampler3D voxelTex;
#define TRACED_MIRROR

#if AO_QUALITY >= 3
    #define TRACED_RAYS 3
    #define TRACED_STEPS 88
#else
    #define TRACED_RAYS 2
    #define TRACED_STEPS 60
#endif

// 1: this spot lies well inside the map, 0: at its border or beyond
float tracedShare(vec3 p) {
    vec3 c = voxelCoord(p), d = min(c, vec3(VOX_SIZE) - c);
    return saturate((minOf(d) - 3.0) / 14.0);
}

struct Around { vec3 sun, up, below; };
Around aroundNow() {
    Around a;
    LightEnv env = getLightEnv();
    a.sun = env.lightColor * SUN_STRENGTH;
    a.up = shIrradiance(env.sky, vec3(0.0, 1.0, 0.0)) * gShadeTint;
    vec3 level = a.sun * max(gLightDir.y, 0.0) + a.up;
    a.below = mix(level * vec3(0.10, 0.12, 0.07), level * 0.30, stateFetch(STATE_VOID).r);
    return a;
}
// what a ray meets that finds nothing in its way. open: how far the game itself lets daylight in here (a cave is no place for a sky that shines
// through a gap in the map)
vec3 lightFromAfar(vec3 D, Around a, float open) {
    vec3 L = D.y > 0.0 ? envSample(D) * gShadeTint : a.below;
    // (straight along the ground the view never ends in the pale rim of the sky: there is always another hill, another row of houses)
    if (D.y > 0.0) L *= mix(0.45, 1.0, smoothstep(0.02, 0.22, D.y));
    return L * open;
}

// Follows a ray from cell to cell to the first block in its way. Returns how far it got (-1: out into the open), the block, which way the face looks that
// was hit, and what the leaves and panes on the way have left of the light. p: camera-relative, already off the surface; lamps: do they stop the ray?
float gLeafAt;       // how far along the ray the first leaves stood (-1: none),
uint gLeafKind;      // and which
float walk(vec3 p, vec3 D, int steps, bool lamps, out vec3 face, out uint v, out vec3 T) {
    gLeafAt = -1.0;
    gLeafKind = 0u;
    vec3 c = voxelCoord(p);
    ivec3 cell = ivec3(floor(c)), way = ivec3(sign(D));
    vec3 inv = 1.0 / max(abs(D), vec3(1e-5));
    vec3 next = mix(c - vec3(cell), vec3(cell) + 1.0 - c, step(vec3(0.0), D)) * inv;      // distance to the next wall of the cell, each way
    T = vec3(1.0);
    face = vec3(0.0);
    v = 0u;
    for (int i = 0; i < steps; i++) {
        float t;
        if (next.x < next.y && next.x < next.z) { t = next.x; next.x += inv.x; cell.x += way.x; face = vec3(-float(way.x), 0.0, 0.0); }
        else if (next.y < next.z)               { t = next.y; next.y += inv.y; cell.y += way.y; face = vec3(0.0, -float(way.y), 0.0); }
        else                                    { t = next.z; next.z += inv.z; cell.z += way.z; face = vec3(0.0, 0.0, -float(way.z)); }
        if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOX_SIZE))) return -1.0;
        v = texelFetch(voxelTex, cell, 0).r;
        if (v == 0u) continue;
        uint kind = voxelKind(v);
        if (kind == VOX_SOLID || (lamps && kind == VOX_LIGHT)) return t;
        if (kind == VOX_TINT) {
            // (a crown is dense: a cell of it lets a third of the light by and adds the green of its own)
            if (voxelIsLeaf(v)) { if (gLeafAt < 0.0) { gLeafAt = t; gLeafKind = v; } T *= 0.42; if (T.g < 0.08) return t; }
            else T *= voxelTint(v);
        }
    }
    return -1.0;
}
// the light that falls on a face of a block out there (irradiance / pi)
vec3 gLampOnFace = vec3(0.0);          // the part of it that comes from lamps
vec3 lightOnFace(vec3 hit, vec3 face, Around a) {
    float NoL = dot(face, gLightDir);
    // (its share of the sky, and of what all the others throw back: between pale walls the light goes to and fro many times before it is spent)
    vec3 E = a.up * (0.60 + 0.26 * face.y) + a.sun * 0.035;
    if (NoL > 0.0) E += a.sun * sampleShadowSimple(hit).rgb * (NoL * cloudShadow(hit, gLightDir));          // (in the colours of the window it came through)
    // (and the lamps near it: the flood knows how much of their light there is in the air)
    gLampOnFace = voxelLight(hit + face * 0.5) * 0.9;
    return E + gLampOnFace;
}

// The light that comes in along a ray (radiance)
vec3 tracedLight(vec3 p, vec3 D, Around a, float open) {
    vec3 face, T;
    uint v;
    float t = walk(p, D, TRACED_STEPS, false, face, v, T);
    vec3 lit = vec3(0.0);
    if (gLeafAt >= 0.0) {
        // (what the leaves on the way take they do not keep: under a tree in the sun the light is green and gold, not grey)
        vec3 leaf = voxelLeafColor(gLeafKind), at = p + D * (gLeafAt + 0.4);
        lit = leaf * (a.up * 0.40 + a.sun * sampleShadowSimple(at).rgb * (0.30 * cloudShadow(at, gLightDir)) * vec3(1.10, 1.0, 0.80)) * (1.0 - min(T.g, 1.0));
    }
    if (t < 0.0) return lit + T * lightFromAfar(D, a, open);
    vec3 c = voxelLeafColor(v);
    return lit + T * c * (voxelIsLeaf(v) ? a.up : lightOnFace(p + D * t + face * 0.08, face, a)) * (INDIRECT_STRENGTH / 1.75);
}

// The light a matt surface gathers (irradiance / pi)
vec3 tracedFill(vec3 p, vec3 n, vec3 xi, float open) {
    Around a = aroundNow();
    vec3 t = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0))), b = cross(n, t);
    vec3 from = p + n * 0.55, sum = vec3(0.0);
    for (int r = 0; r < TRACED_RAYS; r++) {
        vec2 u = fract(xi.xy + (float(r) + xi.z) * vec2(0.75487767, 0.56984029));
        float ph = TAU * u.x, s = sqrt(u.y);
        sum += tracedLight(from, normalize((t * cos(ph) + b * sin(ph)) * s + n * sqrt(max(1.0 - u.y, 0.0))), a, open);
    }
    return sum / float(TRACED_RAYS);
}

/*
    What a mirror sees that is not in the picture: the house behind one's back, the tower across the street above the upper edge, the quay under the lower
    one. A search on the screen can not know them, and puts sky where there is a wall: a street of glass fronts mirrors nothing but clouds. The map
    knows every block, its colour and its light; the texture is lost, but a pane of glass, a wet road or a wave are no good mirrors either.
    rgb: radiance, a: how much of the view the blocks take (the rest is open sky, which others know better)
*/
float gMirrorLamp = 0.0;               // how much of what it has found is lamplight
vec4 tracedMirror(vec3 p, vec3 D) {
    gMirrorLamp = 0.0;
    float share = tracedShare(p);
    if (share <= 0.0) return vec4(0.0);
    vec3 face, T;
    uint v;
    float t = walk(p + D * 0.05, D, 128, true, face, v, T);
    Around a = aroundNow();
    if (t < 0.0) {
        // (only leaves and panes on the way)
        float left = luminance(T);
        return vec4(vec3(0.05, 0.09, 0.03) * a.up * (1.0 - left), (1.0 - left) * share);
    }
    vec3 hit = p + D * t + face * 0.08, c = voxelLeafColor(v);
    vec3 L;
    if (voxelKind(v) == VOX_LIGHT) L = voxelColor(v) * voxelLevel(v) * min(5.0, mix(4.0, 1.4, gDayFactor) / max(stateFetch(STATE_EXPOSURE).r, 0.25));          // (by day a candle is no match for the sky beside it. Any brighter, and a pool in a hall had orange grit on it: one ray in twenty meets the flame)
    else if (voxelIsLeaf(v)) L = c * a.up * 1.3;
    else L = c * lightOnFace(hit, face, a);
    if (voxelKind(v) == VOX_LIGHT) gMirrorLamp = 1.0;
    else if (!voxelIsLeaf(v)) gMirrorLamp = saturate(luminance(c * gLampOnFace) / max(luminance(L), 1e-9));
    return vec4(T * L, share * tracedShare(hit));
}
#endif

#endif // ALV_TRACED

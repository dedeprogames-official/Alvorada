#ifndef ALV_PACKRELIEF
#define ALV_PACKRELIEF

/*
    The relief that a texture pack brings along (LabPBR: normals.a, 1 the face of the block .. 0 the bottom, a quarter of a block below; and where a pack has normals but no
    heights, the heights that shadowcomp_carve.glsl has read off them).

    What the eye sees of a wall is not the spot where its ray meets the face, but the one where it meets the stone. So the ray is followed into the picture, texel by texel, to
    exactly that spot. The rest is what makes one believe it:
      - where the picture ends, the ray goes on in the picture that the next block wears (lib/wear.glsl). It used to come back in at the other side of the same one
      - the relief is as deep from twenty metres as from one. It used to fade in as one came nearer, and a wall swelled up in front of everybody who walked towards it
      - a picture of 64 texels and more is a photograph, and is read as one: smooth between its texels, not in little squares
      - a joint is dark because little of the sky and none of the sun gets into it: both are looked up in the relief
      - where the wall ends the stones end, not a ruler: a ray that leaves the block over an edge with nothing beside it goes on to whatever stands behind

    Needs common, voxel, wear, carve (reader). `normals` and `gtexture` must be declared.
*/
#ifndef PACK_GRID
#define PACK_GRID 64.0           // the ray walks on at most this many texels to a block. Finer things are pores, and those are the business of the normal map; and the outline of a stone is
                                 // a stair of texels: followed step by step it gave every stone a corrugated flank
#endif
#ifndef PACK_SEEN
#define PACK_SEEN 0.25           // (pixels) what lies less deep than this is lit like the face
#endif
#ifndef PACK_NEAR
#define PACK_NEAR 1.0            // (texels to a pixel) from here on nearer a photograph is read smoothly
#endif
#ifndef PACK_CELLS
#define PACK_CELLS 96
#endif

// What a face wears, and how to find what is worn beside it
struct Worn {
    ivec2 corner, size;          // in the atlas, in texels
    uint entry;                  // 0: nobody has written down what the blocks beside it wear
    ivec3 block, across, down;
    int side;
};
struct Relief {
    ivec2 ext;                   // texels across, on the level that is walked on
    int level;                   // of the pack's own heights
    int slot;                    // or the slot of the relief that was read off the normals; -1: none
    float start;                 // nothing stands higher than this deep under the face (0..1)
    Worn w;
};

// p: from the eye, n, T, B: the face and the ways u and v run
Worn wornHere(vec4 sprite, vec2 atlas, vec3 p, vec3 n, vec3 T, vec3 B) {
    Worn w;
    w.corner = ivec2(sprite.xy * atlas + 0.5);
    w.size = max(ivec2((sprite.zw - sprite.xy) * atlas + 0.5), ivec2(1));
    w.entry = 0u;
    w.block = w.across = w.down = ivec3(0);
    w.side = 0;
#ifdef WEAR
    if (dot(p, p) < sqr(WEAR_REACH) && maxOf(abs(n)) > 0.999) {
        w.side = wearSide(n);
        w.block = cameraPositionInt + ivec3(floor(p + cameraPositionFract - n * 0.03));
        uint e = wearAt(w.block, w.side);
        if (e != 0u && wearCorner(e) == w.corner && wearSize(e) == w.size.x && w.size.x == w.size.y && wearPoseOf(e) == wearPose(w.side, T, B)) {
            w.entry = e;
            wearSteps(e, w.side, w.across, w.down);
        }
    }
#endif
    return w;
}
// c: a texel, counted from the corner of this picture as far beyond it as one likes; ext: how many there are across. Returns where it lies in the picture that is worn there, and the corner of that.
// Where nothing of the kind is worn (another sort of block, the end of the wall) this picture turns back at its edge as in a mirror. (The ridge at its far side came round instead, and threw a
// shadow on this one; and the edge alone, drawn out, was a comb)
ivec2 wornTexel(Worn w, ivec2 c, ivec2 ext, out ivec2 corner) {
    corner = w.corner;
    if (all(greaterThanEqual(c, ivec2(0))) && all(lessThan(c, ext))) return c;
    ivec2 d = ivec2(floor(vec2(c) / vec2(ext)));
#ifdef WEAR
    if (w.entry != 0u) {
        uint e = wearAt(w.block + w.across * d.x + w.down * d.y, w.side);
        if (!wearSame(e, w.entry)) {
            c = ivec2(c.x < 0 ? -1 - c.x : (c.x >= ext.x ? 2 * ext.x - 1 - c.x : c.x), c.y < 0 ? -1 - c.y : (c.y >= ext.y ? 2 * ext.y - 1 - c.y : c.y));
            return clamp(c, ivec2(0), ext - 1);
        }
        corner = wearCorner(e);
    }
#endif
    return c - d * ext;
}

// fine: texels of the whole picture to a pixel. lot: 0..1, so that nobody sees where one level takes over from the next. own: the pack brings heights
Relief packRelief(Worn w, float fine, float lot, bool own, int slot, float top) {
    Relief r;
    r.w = w;
    r.start = 1.0 - top;
    r.slot = -1;
    r.level = 0;
    if (own) {
        float least = log2(max(float(max(w.size.x, w.size.y)) / PACK_GRID, 1.0));
        r.level = int(clamp(max(least, log2(max(fine, 1e-4))) + lot, least, max(least, 4.0)));
        while (r.level > 0 && (min(w.size.x, w.size.y) >> r.level) < 4) r.level--;                  // (a small picture has no small levels)
        if (r.level > 0 && textureSize(normals, r.level).x == 0) r.level = 0;                       // (mipmaps are turned off)
        r.ext = w.size >> r.level;
    } else {
        r.level = int(clamp(log2(max(fine * 64.0 / float(w.size.x), 1e-4)) + lot, 0.0, 2.0));
        r.ext = ivec2(64 >> r.level);
        r.slot = slot;
    }
    return r;
}
// c: counted from the corner of this picture, as far beyond it as one likes
float packTexel(Relief r, ivec2 c) {
    ivec2 at;
    c = wornTexel(r.w, c, r.ext, at);
    if (r.slot < 0) return texelFetch(normals, (at >> r.level) + c, r.level).a;
#if defined CARVED && defined CARVE_READER
    int s = at == r.w.corner ? r.slot : carveOfNormals(textureSize(gtexture, 0), at, r.w.size.x);   // (with no pack there is no atlas of normals)
    c += carveSlotAt(s < 0 ? r.slot : s) * 64;
    vec2 v = r.level == 0 ? texelFetch(carveTex, c, 0).rg : texelFetch(carveHor, r.level == 1 ? c : c + ivec2(32, 0), 0).rg;
    return (v.x * 256.0 + v.y) / 257.0;
#else
    return 1.0;                                                         // (no table of carvings where Iris has no images of its own)
#endif
}
// q: place in the picture, 0..1 across, and on into the next one
float packHeight(Relief r, vec2 q) {
    vec2 p = q * vec2(r.ext) - 0.5, i = floor(p), f = p - i;
    ivec2 c = ivec2(i);
    return mix(mix(packTexel(r, c), packTexel(r, c + ivec2(1, 0)), f.x), mix(packTexel(r, c + ivec2(0, 1)), packTexel(r, c + ivec2(1, 1)), f.x), f.y);
}

// which way it slopes at q, by the heights at e on either side
vec2 packSlope(Relief r, vec2 q, vec2 e) {
    vec2 slope = vec2(0.0);
    for (int k = 0; k < 16; k++) {
        float side = (k & 4) == 0 ? 1.0 : -1.0;
        bool u = (k & 8) == 0;
        vec2 p = (q + (u ? vec2(e.x * side, 0.0) : vec2(0.0, e.y * side))) * vec2(r.ext) - 0.5, i = floor(p), f = p - i;
        ivec2 o = ivec2(k & 1, (k >> 1) & 1);
        float h = packTexel(r, ivec2(i) + o) * (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) * side;
        if (u) slope.x += h; else slope.y += h;
    }
    return slope / (2.0 * e);
}

// What Depther says of a spot (shadowcomp_carve.glsl keeps it below the mips of the slot), smooth between the 64 points of a block
struct NetSpot { float rough, metal, glow; vec2 n; };
#if defined CARVED && defined CARVE_READER
void netTexel(Relief r, ivec2 c, float w, inout NetSpot s) {
    ivec2 at;
    c = wornTexel(r.w, c, ivec2(64), at);
    int slot = at == r.w.corner ? r.slot : carveOfNormals(textureSize(gtexture, 0), at, r.w.size.x);
    if (slot < 0 || (slot != r.slot && ((texelFetch(carveSlotTex, carveSlotAt(slot), 0).y >> 22) & 1u) == 0u)) slot = r.slot;     // (only slots the network made)
    vec4 v = texelFetch(carveHor, c + carveSlotAt(slot) * 64 + ivec2(0, 2048), 0);
    float metal = step(0.501, v.r);
    s.rough += w * clamp((v.r - 0.502 * metal) / 0.498, 0.0, 1.0);
    s.metal += w * metal;
    s.glow += w * v.g;
    s.n += w * (v.ba * 2.0 - 1.0);
}
NetSpot netSpot(Relief r, vec2 q) {
    NetSpot s = NetSpot(0.0, 0.0, 0.0, vec2(0.0));
    vec2 p = q * 64.0 - 0.5, i = floor(p), f = p - i;
    ivec2 c = ivec2(i);
    netTexel(r, c, (1.0 - f.x) * (1.0 - f.y), s);
    netTexel(r, c + ivec2(1, 0), f.x * (1.0 - f.y), s);
    netTexel(r, c + ivec2(0, 1), (1.0 - f.x) * f.y, s);
    netTexel(r, c + ivec2(1, 1), f.x * f.y, s);
    return s;
}
#endif

// One texel for four: which of them is drawn by lot, each as often as its share in the mixture. The memory of the picture finds the mean
float packLot(Relief r, vec2 q, vec2 lot) { return packTexel(r, ivec2(floor(q * vec2(r.ext) - 0.5 + lot))); }

// The eye's ray: from q on the face along slide (how far it runs over the picture on its way to the bottom, in pictures). Returns how deep it got: 0 the face .. 1 the bottom.
// (A graphics card's compiler writes the whole of packTexel out wherever it is asked for. It was asked for in forty places, and the ground took four seconds to load. Now each walk has one
// place for its next pair of texels, and comes in from two cells further back to fill the first four)
// g: the four texels round a cell, 00 10 01 11; the walk has just stepped to c, across u or v, one way or the other
#define PACK_STEP(g, r, c, acrossU, way) { \
    ivec2 on = acrossU ? ivec2(way.x > 0 ? 1 : 0, 0) : ivec2(0, way.y > 0 ? 1 : 0), by = acrossU ? ivec2(0, 1) : ivec2(1, 0); \
    float g0 = packTexel(r, c + on), g1 = packTexel(r, c + on + by); \
    g = acrossU ? (way.x > 0 ? vec4(g.y, g0, g.w, g1) : vec4(g0, g.x, g1, g.z)) : (way.y > 0 ? vec4(g.z, g.w, g0, g1) : vec4(g0, g1, g.x, g.y)); }
// Between four texels the stone is a bilinear patch, and 'stone minus ray' a quadratic: its first root is where the eye meets the stone. No step can jump over an edge, and nothing has
// to be dithered (as carveRay in carve.glsl; two of the four texels are known from the cell before)
float packRay(Relief r, vec2 q, vec2 slide) {
    vec2 n = vec2(r.ext), dir = slide * n, P = q * n - 0.5 + dir * r.start, inv = 1.0 / max(abs(dir), vec2(1e-6));
    ivec2 c = ivec2(floor(P)), way = ivec2(dir.x >= 0.0 ? 1 : -1, dir.y >= 0.0 ? 1 : -1);
    vec2 f = P - vec2(c);
    vec4 g = vec4(0.0);
    float d = r.start;
    int cells = int(min((abs(dir.x) + abs(dir.y)) * (1.0 - d) + 3.0, float(PACK_CELLS)));
    c.x -= 2 * way.x;
    bool acrossU = true;
    for (int i = -2; ; i++) {
        if (i < 0) c.x += way.x;
        else {
        float B = g.y - g.x, C = g.z - g.x, E = g.w - g.y - g.z + g.x;                                // height(u, v) = g.x + B u + C v + E u v
        float p0 = g.x + B * f.x + C * f.y + E * f.x * f.y - (1.0 - d);                               // (< 0: the ray is above the stone)
        if (p0 >= 0.0) return d;
        float p1 = B * dir.x + C * dir.y + E * (f.x * dir.y + f.y * dir.x) + 1.0, p2 = E * dir.x * dir.y;
        vec2 te = mix(f, 1.0 - f, step(vec2(0.0), dir)) * inv;
        float leave = max(min(te.x, te.y), 0.0), left = 1.0 - d, t = min(leave, left), disc = p1 * p1 - 4.0 * p2 * p0;
        if (disc >= 0.0) {
            float s = sqrt(disc), k = -0.5 * (p1 + (p1 >= 0.0 ? s : -s)), e = 1e9;
            if (abs(p2) > 1e-8 && k / p2 >= 0.0) e = k / p2;
            if (abs(k) > 1e-12 && p0 / k >= 0.0) e = min(e, p0 / k);
            if (e <= t * 1.0001 + 1e-6) return min(d + e, 1.0);
        }
        if (left <= leave) return 1.0;
        d += t;
        if (i + 1 >= cells) break;
        acrossU = te.x < te.y;
        if (acrossU) { f = vec2(way.x > 0 ? 0.0 : 1.0, f.y + dir.y * t); c.x += way.x; }
        else         { f = vec2(f.x + dir.x * t, way.y > 0 ? 0.0 : 1.0); c.y += way.y; }
        }
        PACK_STEP(g, r, c, acrossU, way)
    }
    return d;
}

// How much of the sun gets down to a spot of the relief. deep: how far down it lies (0..1), run: how far the light has come along the face since it passed the face itself (pictures)
// From cell to cell again, out of the joint: on every line between two texels it is seen how far the stone reaches into the beam. Close by its shadow is sharp, that of the higher stones farther
// off has a softer edge. (Picking texels by lot does for the sky, not here: on a slope the one above came up now and then, and every stone was ruled with its own shadow)
float packSun(Relief r, vec2 q, float deep, vec2 run, float D) {
    vec2 n = vec2(r.ext), P = q * n - 0.5, dir = run * n, inv = 1.0 / max(abs(dir), vec2(1e-6));
    ivec2 c = ivec2(floor(P)), way = ivec2(dir.x >= 0.0 ? 1 : -1, dir.y >= 0.0 ? 1 : -1);
    vec2 f = P - vec2(c);
    vec4 g = vec4(0.0);
    float h0 = 1.0 - r.start - deep, up = 0.0, lit = 1.0, far_ = length(run);
    int cells = int(min(abs(dir.x) + abs(dir.y) + 2.0, 28.0));
    c.x -= 2 * way.x;
    bool acrossU = true;
    for (int i = -2; i < cells; i++) {
        if (i < 0) c.x += way.x;
        else {
        vec2 te = mix(f, 1.0 - f, step(vec2(0.0), dir)) * inv;
        float t = max(min(te.x, te.y), 0.0);
        up += t;
        if (up >= 1.0) break;
        acrossU = te.x < te.y;
        f = acrossU ? vec2(way.x > 0 ? 1.0 : 0.0, f.y + dir.y * t) : vec2(f.x + dir.x * t, way.y > 0 ? 1.0 : 0.0);
        float over = (mix(mix(g.x, g.y, f.x), mix(g.z, g.w, f.x), f.y) - h0 - deep * up) * D;
        lit = min(lit, 1.0 - over / (0.0030 + 0.10 * far_ * up));
        if (lit <= 0.0) return 0.0;
        if (acrossU) { f.x = 1.0 - f.x; c.x += way.x; } else { f.y = 1.0 - f.y; c.y += way.y; }
        }
        PACK_STEP(g, r, c, acrossU, way)
    }
    return min(lit, 1.0);
}
// The light on a spot of the relief. l: the sun in the frame of the face, D: how deep the relief goes (pictures; a picture is a block). lot: 0..1, two of them.
// x: how much of the sun gets there, y: how much of the sky
vec2 packLight(Relief r, vec2 q, float deep, vec3 l, float D, vec2 lot) {
    float h0 = 1.0 - deep, sky = 0.0;
    float sun = l.z > 0.02 && deep - r.start > 0.004 ? packSun(r, q, deep - r.start, l.xy / max(l.z, 0.09) * (D * (deep - r.start)), D) : 1.0;
    // (the sky: how steeply the stones stand above the spot, in five directions at a hand's breadth and at a finger's)
    for (int i = 0; i < 5; i++) {
        float a = (float(i) + lot.y) * (TAU / 5.0);
        vec2 o = vec2(cos(a), sin(a)), k = fract(lot.yx + float(i) * vec2(0.5698, 0.7549));
        float up = 0.0;
        for (int j = 0; j < 2; j++) { float w = j == 0 ? 0.020 : 0.065; up = max(up, (packLot(r, q + o * w, j == 0 ? k : k.yx) - h0) / w); }
        sky += 1.0 / (1.0 + sqr(up * D));
    }
    return vec2(sun, sky * 0.2);
}

// A picture of this many texels to a block and more is a photograph
const float PACK_PHOTO = 48.0;
// s at q, smooth between its texels, and across the edge into what the next block wears (Catmull-Rom: it does not blur what the pack has drawn)
vec4 packSmooth(sampler2D s, Worn w, vec2 q) {
    vec2 p = q * vec2(w.size) - 0.5, i = floor(p), f = p - i;
    vec4 wx = vec4(((-0.5 * f.x + 1.0) * f.x - 0.5) * f.x, (1.5 * f.x - 2.5) * f.x * f.x + 1.0, ((-1.5 * f.x + 2.0) * f.x + 0.5) * f.x, (0.5 * f.x - 0.5) * f.x * f.x);
    vec4 wy = vec4(((-0.5 * f.y + 1.0) * f.y - 0.5) * f.y, (1.5 * f.y - 2.5) * f.y * f.y + 1.0, ((-1.5 * f.y + 2.0) * f.y + 0.5) * f.y, (0.5 * f.y - 0.5) * f.y * f.y);
    vec4 c = vec4(0.0), lowest = vec4(1.0), highest = vec4(0.0);
    for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) {
        ivec2 at, k = wornTexel(w, ivec2(i) + ivec2(x - 1, y - 1), w.size, at);
        vec4 t = texelFetch(s, at + k, 0);
        c += t * (wx[x] * wy[y]);
        if ((x == 1 || x == 2) && (y == 1 || y == 2)) { lowest = min(lowest, t); highest = max(highest, t); }
    }
    return clamp(c, lowest, highest);
}

// the same with four texels, for what is not a picture
vec4 packEven(sampler2D s, Worn w, vec2 q) {
    vec2 p = q * vec2(w.size) - 0.5, i = floor(p), f = p - i;
    vec4 c = vec4(0.0);
    for (int k = 0; k < 4; k++) {
        ivec2 o = ivec2(k & 1, k >> 1), at, t = wornTexel(w, ivec2(i) + o, w.size, at);
        c += texelFetch(s, at + t, 0) * ((o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y));
    }
    return c;
}

#endif // ALV_PACKRELIEF

#ifndef ALV_CARVE
#define ALV_CARVE

/*
    Carved blocks.

    A block of stone bricks is a flat picture of stone bricks. The painter drew the joints as dark lines and gave every stone a light edge, and the usual trick is to
    take what is dark for low and what is light for high, texel by texel: the wall is covered with little cushions then, and from the side one sees that it is flat.

    Here every picture goes to a mason once. He looks at the whole of it: which dark texels belong together and make a line (those are joints), and which are only a
    grain in the stone (those stay where they are). From texel to texel he draws the joints as strokes, not as stairs of pixels, cuts them, rounds the shoulders of
    the stones beside them, more for a field stone than for a dressed one, lets the bark of a log run in ridges, and leaves the grain. What he hands back is a relief
    four times as fine as the picture, 60 x 60 to a block, and it is kept: program/shadowcomp_carve.glsl does this for a few pictures a frame, whatever the texture pack.

    The blocks then are looked at with a ray that goes down into that relief (gbuffers_solid.glsl).

    carveTex:      the reliefs, 64 x 32 slots of 64 x 64: r height (1: the face of the block), g how open the place is (0.5: even, below: in a hollow, above: an edge)
    carveHor:      how high the stone stands round every spot, in eight directions: with that, sun and sky on the relief are two looks into a table
    carveDirTex:   the directory: which slot belongs to the spot of the atlas (cells of 4 x 4 texels). Its last row keeps the counters
    carveSlotTex:  a line for every slot: where in the atlas, how large, which hand, how deep, and a sum over the picture that tells when it has changed
*/
#if defined RELIEF && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
    #define CARVED
#endif

#ifdef CARVED
const uint CARVE_MAGIC = 0xCA0E0000u;    // (the upper half is the edition: a new one for every change of the hands, or the old carvings stay)
const int CARVE_DIR = 1024;
const int CARVE_SLOTS = 2048;
const float CARVE_PX = 60.0;             // (and a rim of two on every side that repeats the opposite one)
const vec2 CARVE_SHEET = vec2(4096.0, 2048.0);

ivec2 carveSlotAt(int slot) { return ivec2(slot & 63, slot >> 6); }
int carveShift(ivec2 atlas) { int m = max(atlas.x, atlas.y); return m > 16384 ? 5 : (m > 8192 ? 4 : (m > 4096 ? 3 : 2)); }
// (a line of notes: x the corner of the picture, y its size, the hand it was given to, how many of the pictures round about were known (0..8) and whose relief it is,
// z how deep and a place in the world where it is worn (carvePlace), w the sum over the picture)
int carveSize(uvec4 s) { return int(s.y & 4095u); }
int carveHand(uvec4 s) { return int((s.y >> 12) & 15u); }
uint carveKnown(uvec4 s) { return (s.y >> 16) & 15u; }
// 0: carved out of the picture, 1: the texture pack brings heights, there is nothing to do, 2: read off the normals of the pack
uint carveMode(uvec4 s) { return (s.y >> 20) & 3u; }
uint carvePlace(ivec3 block, int side) { return uint(block.x & 127) | uint(block.y & 63) << 7 | uint(block.z & 127) << 13 | uint(side) << 20; }

const int CARVE_NONE = 0, CARVE_CUT = 1, CARVE_RUBBLE = 2, CARVE_BRICK = 3, CARVE_WOOD = 4, CARVE_BARK = 5, CARVE_SMOOTH = 6, CARVE_ROUGH = 7, CARVE_LOOSE = 8, CARVE_ORE = 9;
// which hand a block gets
int carveKind(float id, int m) {
    int i = int(id + 0.5);
    if (i == 10246) return CARVE_RUBBLE;
    if (i == 10247) return CARVE_BRICK;
    if (i == 10121) return CARVE_BARK;
    if (m == MAT_MASONRY) return CARVE_CUT;
    if (m == MAT_WOOD) return CARVE_WOOD;
    if (m == MAT_POLISHED || m == MAT_METAL || m == MAT_GEM) return CARVE_SMOOTH;
    if (m == MAT_SAND || m == MAT_SNOW || m == MAT_CLOTH || m == MAT_PAVED) return CARVE_LOOSE;
    if (m == MAT_ORE) return CARVE_ORE;
    if (m == MAT_DEFAULT) return CARVE_ROUGH;
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
    // (with the AI: magma's cracks have a depth. Lamps, furnaces and ice were tried and left alone: their pieces came out crooked, a pipe grew on the blast furnace)
    if (m == MAT_MAGMA) return CARVE_SMOOTH;
#endif
    return CARVE_NONE;
}
// (one picture can be worn by blocks of two kinds, and right after another shader pack was chosen every block still carries the number it had there: the hand that knows
// its material better wins, and only ever wins once)
int carveRank(int k) { return k == CARVE_RUBBLE || k == CARVE_BRICK || k == CARVE_BARK || k == CARVE_ORE ? 2 : (k == CARVE_ROUGH ? 0 : 1); }
// from the face of the block to the bottom of the joints, in blocks
float carveDepth(int k) {
    const float D[10] = float[10](0.0, 0.056, 0.074, 0.050, 0.030, 0.064, 0.018, 0.040, 0.018, 0.044);
    return D[clamp(k, 0, 9)];
}

// How far the relief that is read off the normals of a texture pack may rise and fall about its middle, in blocks. (Normals are painted by eye: some packs lean them twice as far as the stone does)
float carveRise(int k) {
    const float D[10] = float[10](0.050, 0.030, 0.045, 0.020, 0.012, 0.050, 0.008, 0.060, 0.072, 0.030);
    return D[clamp(k, 0, 9)];
}

#if defined CARVE_ASKER || defined CARVE_READER
uniform usampler2D carveDirTex;
uniform usampler2D carveSlotTex;
#endif

#ifdef CARVE_ASKER
// ------------------------------------------------------------------------------------------------
// One corner of every face near by asks: is there a carving of this picture? If there is none yet, it orders one.
// sprite: the part of the atlas that the face wears
// ------------------------------------------------------------------------------------------------
layout(r32ui) coherent uniform uimage2D carveDirImg;
layout(rgba32ui) coherent uniform uimage2D carveSlotImg;

// how many of the eight round about wear another piece of the same photograph (or the same piece again)
uint carveCount(uint entry, ivec3 block, int side) {
    uint n = 0u;
#ifdef WEAR
    ivec3 across, down;
    wearSteps(entry, side, across, down);
    for (int k = 0; k < 9; k++) if (k != 4 && wearSame(wearAt(block + across * (k % 3 - 1) + down * (k / 3 - 1), side), entry)) n++;
#endif
    return n;
}
bool carveServes(uvec4 s, ivec2 corner, int n, int kind) {
    int m = carveSize(s);
    ivec2 c = ivec2(int(s.x & 65535u), int(s.x >> 16));
    // (it is the same picture, or one that this is a part of; and no worse a hand than this one)
    return m > n ? all(greaterThanEqual(corner, c)) && all(lessThanEqual(corner + n, c + m)) : m == n && corner == c && carveRank(kind) <= carveRank(carveHand(s));
}
// entry: what this face has written down about itself (lib/wear.glsl), 0: nothing
void carveAsk(ivec2 atlas, vec4 sprite, int kind, uint entry, ivec3 block, int side) {
    if (kind == CARVE_NONE) return;
    vec2 size = vec2(atlas), ext = (sprite.zw - sprite.xy) * size;
    // (only a face that wears a whole picture knows how large that is: a stair or a slab waits for the others)
    if (abs(ext.x - ext.y) > 0.6 || ext.x < 15.4 || ext.x > 1024.6) return;
    ivec2 cell = ivec2(0.5 * (sprite.xy + sprite.zw) * size) >> carveShift(atlas), corner = ivec2(floor(sprite.xy * size + 0.5));
    if (any(greaterThanEqual(cell, ivec2(CARVE_DIR)))) return;
    int n = int(ext.x + 0.5);
    if (n < 1 << carveShift(atlas)) return;                                                // (smaller than a cell of the directory: it would quarrel with its neighbours about the place)
    uint e = texelFetch(carveDirTex, cell, 0).r;
    if (e != 0u && e <= uint(CARVE_SLOTS)) {
        uvec4 s = texelFetch(carveSlotTex, carveSlotAt(int(e) - 1), 0);
        if (carveServes(s, corner, n, kind)) {
            // (a piece of a photograph is cut to fit the pieces round about. Ordered at the edge of a beach it did not know them all: whoever stands farther in tells where to look)
            uint known = entry != 0u && carveKnown(s) < 8u && carveSize(s) == n ? carveCount(entry, block, side) : 0u, place = carvePlace(block, side);
            if (known > carveKnown(s)) imageStore(carveSlotImg, carveSlotAt(int(e) - 1), uvec4(s.x, (s.y & ~(15u << 16)) | known << 16, (s.z & 255u) | place << 8, s.w));
            return;
        }
    }
    // (from here on it is rare. The reads above may be older than what others have written in this very draw: look again, straight into the book)
    e = imageLoad(carveDirImg, cell).r;
    if (e == 0xFFFFFFFFu) return;                                                          // (somebody else is writing)
    if (e != 0u && e <= uint(CARVE_SLOTS)) {
        uvec4 s = imageLoad(carveSlotImg, carveSlotAt(int(e) - 1));
        if (carveSize(s) < 16 || carveServes(s, corner, n, kind)) return;
    }
    uint known = entry != 0u ? carveCount(entry, block, side) : 0u, place = entry != 0u ? carvePlace(block, side) : 0u;
    if (imageAtomicCompSwap(carveDirImg, cell, e, 0xFFFFFFFFu) != e) return;               // (many ask at once: the first one gets the pen)
    uint k = imageAtomicAdd(carveDirImg, ivec2(0, CARVE_DIR), 1u);
    if (k < uint(CARVE_SLOTS)) {
        imageStore(carveSlotImg, carveSlotAt(int(k)), uvec4(uint(corner.x) | (uint(corner.y) << 16), uint(n) | (uint(kind) << 12) | known << 16, place << 8, 0u));
        memoryBarrier();
        imageStore(carveDirImg, cell, uvec4(k + 1u));
    } else imageStore(carveDirImg, cell, uvec4(0u));
}
#endif

#ifdef CARVE_READER
uniform sampler2D carveTex;
// What the book says about a picture: whose relief it is (carveMode), -1: nobody has looked at it yet. slot: where it is kept, top: how high the highest spot is (modes 1 and 2)
int carveBook(ivec2 atlas, ivec2 corner, int n, out int slot, out float top) {
    slot = -1;
    top = 1.0;
    ivec2 cell = (corner + n / 2) >> carveShift(atlas);
    if (any(greaterThanEqual(cell, ivec2(CARVE_DIR)))) return -1;
    uint e = texelFetch(carveDirTex, cell, 0).r;
    if (e == 0u || e > uint(CARVE_SLOTS)) return -1;
    uvec4 s = texelFetch(carveSlotTex, carveSlotAt(int(e) - 1), 0);
    if ((s.z & 255u) == 0u || carveSize(s) != n || s.x != (uint(corner.x) | uint(corner.y) << 16)) return -1;
    slot = int(e) - 1;
    top = float(s.z & 255u) / 255.0;
    return int(carveMode(s));
}
// The slot of a picture whose relief was read off the normals of the pack; -1: there is none (yet)
int carveOfNormals(ivec2 atlas, ivec2 corner, int n) {
    int slot;
    float top;
    return carveBook(atlas, corner, n, slot, top) == 2 ? slot : -1;
}
// The slot of Depther's whose picture holds this part of the atlas (a whole face, or a piece of one: a slab, a stair, a fence), and where that picture lies; -1: none
int carveHolds(ivec2 atlas, vec4 sprite, out vec4 whole) {
    whole = sprite;
    vec2 size = vec2(atlas), lo = sprite.xy * size, hi = sprite.zw * size;
    ivec2 cell = ivec2(0.5 * (lo + hi)) >> carveShift(atlas);
    if (any(greaterThanEqual(cell, ivec2(CARVE_DIR)))) return -1;
    uint e = texelFetch(carveDirTex, cell, 0).r;
    if (e == 0u || e > uint(CARVE_SLOTS)) return -1;
    uvec4 s = texelFetch(carveSlotTex, carveSlotAt(int(e) - 1), 0);
    vec2 corner = vec2(s.x & 65535u, s.x >> 16);
    float n = float(carveSize(s));
    if ((s.z & 255u) == 0u || carveMode(s) != 2u || ((s.y >> 22) & 1u) == 0u || any(lessThan(lo, corner - 0.6)) || any(greaterThan(hi, corner + n + 0.6))) return -1;
    whole = vec4(corner, corner + n) / size.xyxy;
    return int(e) - 1;
}

// The carving of the picture that a face wears. at: xy the corner of its slot in the sheet, z how deep (blocks), w > 0: there is one (1 + the hand).
// rect: where the whole picture lies in the atlas
void carveFind(ivec2 atlas, vec4 sprite, out vec4 at, out vec4 rect) {
    at = vec4(0.0);
    rect = vec4(0.0, 0.0, 1.0, 1.0);
    vec2 size = vec2(atlas), lo = sprite.xy * size, hi = sprite.zw * size;
    ivec2 cell = ivec2(0.5 * (lo + hi)) >> carveShift(atlas);
    if (any(greaterThanEqual(cell, ivec2(CARVE_DIR)))) return;
    uint e = texelFetch(carveDirTex, cell, 0).r;
    if (e == 0u || e > texelFetch(carveDirTex, ivec2(1 + ((frameCounter + 1) & 1), CARVE_DIR), 0).r) return;       // (not ordered, or not finished)
    uvec4 s = texelFetch(carveSlotTex, carveSlotAt(int(e) - 1), 0);
    vec2 corner = vec2(float(s.x & 65535u), float(s.x >> 16));
    float n = float(carveSize(s));
    if ((s.z & 255u) == 0u || carveMode(s) != 0u || any(lessThan(lo, corner - 0.4)) || any(greaterThan(hi, corner + n + 0.4))) return;
    int kind = carveHand(s);
    at = vec4((vec2(carveSlotAt(int(e) - 1)) * 64.0 + 2.0) / CARVE_SHEET, carveDepth(kind) * float(s.z & 255u) / 255.0, 1.0 + float(kind));
    rect = vec4(corner, corner + n) / size.xyxy;
}
uniform sampler2D carveHor;             // (the first four directions; below them the others)
// q: place in the picture, repeats
float carveAt(vec2 slot, vec2 q) { return textureLod(carveTex, slot + fract(q) * (CARVE_PX / CARVE_SHEET), 0.0).r; }

// The eye's ray: from q on the face along slide (how far it runs over the picture on its way to the bottom, in blocks). Returns how deep it got, 0 the face .. 1 the bottom.
// It walks from cell to cell of the relief. Between four heights the stone is a bilinear patch, and 'stone minus ray' a quadratic: its first root is where the eye meets
// the stone. No step can jump over an edge, nothing has to be dithered, and most rays are done after two to seven cells
float carveRay(vec2 slot, vec2 q, vec2 slide) {
    vec2 P = fract(q) * CARVE_PX - 0.5;                                            // (the corners of the cells are the middles of the texels)
    ivec2 c = ivec2(floor(P));
    vec2 f = P - vec2(c), dir = slide * CARVE_PX, inv = 1.0 / max(abs(dir), vec2(1e-6));
    c = (c + 60) % 60;
    ivec2 way = ivec2(dir.x >= 0.0 ? 1 : -1, dir.y >= 0.0 ? 1 : -1);
    float d = 0.0;
    int cells = int(min(abs(dir.x) + abs(dir.y) + 3.0, 64.0));                     // (it can not cross more borders than it runs texels)
    for (int i = 0; i < cells; i++) {
        vec4 g = textureGather(carveTex, slot + (vec2(c) + 1.0) / CARVE_SHEET, 0);
        float A = g.w, B = g.z - g.w, C = g.x - g.w, E = g.y - g.z - g.x + g.w;    // height(u, v) = A + B u + C v + E u v
        float p0 = A + B * f.x + C * f.y + E * f.x * f.y - (1.0 - d);              // (< 0: the ray is above the stone)
        if (p0 >= 0.0) return d;
        float p1 = B * dir.x + C * dir.y + E * (f.x * dir.y + f.y * dir.x) + 1.0, p2 = E * dir.x * dir.y;
        vec2 te = mix(f, 1.0 - f, step(vec2(0.0), dir)) * inv;
        float leave = max(min(te.x, te.y), 0.0), left = 1.0 - d, t = min(leave, left), disc = p1 * p1 - 4.0 * p2 * p0;
        if (disc >= 0.0) {
            float s = sqrt(disc), k = -0.5 * (p1 + (p1 >= 0.0 ? s : -s)), r = 1e9;
            if (abs(p2) > 1e-8 && k / p2 >= 0.0) r = k / p2;
            if (abs(k) > 1e-12 && p0 / k >= 0.0) r = min(r, p0 / k);
            if (r <= t * 1.0001 + 1e-6) return min(d + r, 1.0);
        }
        if (left <= leave) return 1.0;
        d += t;
        if (te.x < te.y) { c.x = (c.x + way.x + 60) % 60; f = vec2(way.x > 0 ? 0.0 : 1.0, f.y + dir.y * t); }
        else             { c.y = (c.y + way.y + 60) % 60; f = vec2(f.x + dir.x * t, way.y > 0 ? 0.0 : 1.0); }
    }
    return d;
}
// The light on the relief. l: the sun in the frame of the face, D: how deep the relief is (blocks). x: how much of the sun gets there, y: how much of the sky
vec2 carveLight(vec2 slot, vec2 q, vec3 l, float D) {
    vec2 at = slot + fract(q) * (CARVE_PX / CARVE_SHEET);
    vec4 a = textureLod(carveHor, vec2(at.x, 0.5 * at.y), 0.0), b = textureLod(carveHor, vec2(at.x, 0.5 * at.y + 0.5), 0.0);
    a *= a;
    b *= b;
    float s[8] = float[8](a.x, a.y, a.z, a.w, b.x, b.y, b.z, b.w), k = CARVE_PX * D;   // (rise per texel -> how steep the edge of the stone stands above the spot)
    vec4 u = 1.0 / (1.0 + k * k * a * a), v = 1.0 / (1.0 + k * k * b * b);
    float sky = (dot(u, vec4(1.0)) + dot(v, vec4(1.0))) * 0.125, sun = 1.0;
    if (l.z > 0.02) {
        float f = atan(l.y, l.x) * (4.0 / PI);
        f += f < 0.0 ? 8.0 : 0.0;
        int i = int(f) & 7;
        float edge = k * mix(s[i], s[(i + 1) & 7], fract(f)), high = l.z / max(length(l.xy), 1e-3);
        sun = smoothstep(0.75 * edge - 0.02, 1.30 * edge + 0.04, high);
    }
    return vec2(sun, sky);
}
// The slope there (per block, over a width of 'wide' texels of the relief: from afar the finer things are left out)
vec2 carveSlope(vec2 slot, vec2 q, float wide) {
    float e = max(wide, 0.85) / CARVE_PX;
    vec2 a = vec2(carveAt(slot, q + vec2(e, 0.0)) - carveAt(slot, q - vec2(e, 0.0)), carveAt(slot, q + vec2(0.0, e)) - carveAt(slot, q - vec2(0.0, e)));
    return a / (2.0 * e);
}
float carveOpen(vec2 slot, vec2 q) { return textureLod(carveTex, slot + fract(q) * (CARVE_PX / CARVE_SHEET), 0.0).g; }
#endif
#endif // CARVED

#endif // ALV_CARVE

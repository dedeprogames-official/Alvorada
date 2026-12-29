#ifndef ALV_SHAPE
#define ALV_SHAPE

/*
    The shape of what was not built.

    Everything in this world is a cube, and for a house that is as it should be. A hill, a trunk, the crown of a tree have no
    edges: whatever light falls on them, it is the staircase that the eye sees first. So the corners of natural blocks are moved.

    A corner is where eight cells meet. How many of them are filled, and on which side, says how the ground runs there as a
    whole: half of them - it is level, and the corner stays; a quarter - it is the edge of a step, and the corner moves down and
    in; three quarters - it is the foot of one, and the corner moves up and out. (One step of Newton's method towards the surface
    on which the smoothed filling is one half.) A staircase of ones becomes a plane, exactly; a terrace becomes a bank.

    The same corner is moved the same way for every block that meets there, so nothing tears. And where one of the eight was
    built, or holds water, or is only a slab, the corner stays where it is: streets, walls and shores keep their lines.

    Nobody tells a shader what is around a corner. So every block reports itself while the shadow map is drawn (shapeReport in
    program/shadow.glsl): shapeImg is a map of the cells around the camera, by their place in the world, and what is written there
    carries the number of the frame. What is older than two frames is not there any more, so nothing has to be wiped. The shadow
    pass itself reads what the frame before has left: the shadows have the same shape as what casts them.

    Needs common.glsl, material.glsl, voxel.glsl.
*/

#if defined IRIS_FEATURE_CUSTOM_IMAGES && defined WORLD_OVERWORLD && (defined ROUND_CROWNS || defined SOFT_LAND || defined LEAVES_3D)
    #define SHAPES
#endif

const ivec3 SHAPE_SIZE = ivec3(384, 192, 384);                       // (must match shaders.properties)
const uint SHAPE_AIR = 0u, SHAPE_LEAF = 1u, SHAPE_LAND = 2u, SHAPE_BARK = 3u, SHAPE_HARD = 4u;

const int SHAPE_DAYS = 5040;                                         // (the number of the frame starts again after so many; Iris starts at 720720, which is a multiple of it)

// a cell of the world -> its place in the map
ivec3 shapeCell(ivec3 world) { return ((world % SHAPE_SIZE) + SHAPE_SIZE) % SHAPE_SIZE; }

#if defined SHAPES && defined SHAPE_WRITER
layout(r16ui) uniform writeonly uimage3D shapeImg;
// p: the middle of a block, relative to the eye
void shapeReport(vec3 p, uint what) {
    ivec3 c = ivec3(floor(p + cameraPositionFract));
    if (any(greaterThan(abs(c), SHAPE_SIZE / 2 - 2))) return;
    imageStore(shapeImg, shapeCell(c + cameraPositionInt), uvec4(what | (uint(frameCounter % SHAPE_DAYS) << 3)));
}
#endif

#if defined SHAPES && (defined STAGE_VERTEX || defined STAGE_TESS_CONTROL)
uniform usampler3D shapeTex;

uint shapeAt(ivec3 world) {
    uint q = texelFetch(shapeTex, shapeCell(world), 0).r;
    return (uint(frameCounter % SHAPE_DAYS + SHAPE_DAYS) - (q >> 3)) % uint(SHAPE_DAYS) <= 2u ? q & 7u : SHAPE_AIR;
}
#endif

#if defined SHAPES && defined STAGE_VERTEX
// 1 where the map can be trusted .. 0 near its border, and wherever the camera has just jumped to. c: relative to cameraPositionInt
float shapeShare(ivec3 c) {
    ivec3 d = SHAPE_SIZE / 2 - max(abs(c), abs(c + cameraPositionInt - previousCameraPositionInt));
    return smoothstep(4.0, 34.0, float(min(d.x, min(d.y, d.z))));
}

// p: a corner of a block, relative to the eye, what: SHAPE_LEAF, SHAPE_LAND or SHAPE_BARK, outward: comes in as the way this face looks, goes out as the way
// the whole looks here.  Returns how far the corner moves; soft: how much of the cube is gone (0: it stands as it was)
vec3 softCorner(vec3 p, uint what, inout vec3 outward, out float soft) {
    soft = 0.0;
    ivec3 c = ivec3(floor(p + cameraPositionFract + 0.5)), w = c + cameraPositionInt;
    vec3 whim = hash33(vec3(w & 1023)) - 0.5;
    float share = shapeShare(c);
    vec3 m = vec3(0.0), off = vec3(0.0);
    float n = 0.0;
    bool built = false;
#ifndef ROUND_CROWNS
    // (nothing moves, only the light wants to know which way is out: for a crown further off the wide look round, below, is enough)
    bool all_ = what != SHAPE_LEAF || dot(p, p) < 48.0 * 48.0;
#else
    const bool all_ = true;
#endif
    if (share > 0.0 && all_) {
        uint near_[8];
        bool ground = false;
        for (int k = 0; k < 8; k++) {
            near_[k] = shapeAt(w - ivec3(k & 1, k >> 2, (k >> 1) & 1));                     // (0 .. 3: the four above, 4 .. 7: the four below them)
            if (k > 3 && near_[k] >= SHAPE_LAND) ground = true;
        }
        for (int k = 0; k < 8; k++) {
            uint q = near_[k];
            // (a block with others on all its sides has no face to draw, so it does not report: below a block, and beside ground, there is ground)
            if (k > 3 && q == SHAPE_AIR && ground && near_[k - 4] >= SHAPE_LAND) q = near_[k - 4];
            if (q >= SHAPE_LAND || (what == SHAPE_LEAF && q == SHAPE_LEAF)) { m += 0.5 - vec3(ivec3(k & 1, k >> 2, (k >> 1) & 1)); n += 1.0; }
            built = built || q == SHAPE_HARD;
        }
    }
    if (what == SHAPE_LEAF) {
        // ---- a crown: the edges go, and what is left is as uneven as leaves are
        off = whim * vec3(0.46, 0.38, 0.46);
        if (share <= 0.0) return off;
        off += m / max(n, 1.0) * (mix(0.30, 0.55, smoothstep(1.0, 4.0, n)) * share);          // (a single bough has little to lose)
        // (which way is out? With a wider look round, two and a half blocks each way)
        vec3 wide = m * 0.5;
        for (int k = 0; k < 6; k++) {
            ivec3 d = ivec3(0), e = -ivec3(w.y & 1, w.z & 1, w.x & 1);
            d[k >> 1] = (k & 1) == 0 ? 2 : -3;
            e[k >> 1] = 0;
            if (shapeAt(w + d + e) == SHAPE_LEAF) wide += sign(vec3(d));
        }
        float l = length(wide);
        if (l > 0.2) outward = normalize(mix(outward, -wide / l, 0.86 * share));
        soft = share;
        return off;
    }
    if (share <= 0.0 || built || n < 0.5 || n > 7.5) return vec3(0.0);
    vec3 g = m * 0.5;
    float g2 = dot(g, g);
    if (g2 > 1e-4) off = g * ((0.5 - n / 8.0) / g2);
    if (what == SHAPE_BARK) {
        // ---- a trunk. A thin one keeps its girth (its whole width is one block), a thick one loses its corners
        ivec3 in_ = ivec3(sign(m)), here = w + min(in_, ivec3(0));                               // (the cell of the trunk at this corner)
        bool thick = in_.x != 0 && in_.z != 0 && shapeAt(here + ivec3(in_.x, 0, 0)) >= SHAPE_LAND;
        off = clamp(off, vec3(-0.34), vec3(0.34)) * (thick || n > 3.5 ? 1.05 : 0.36) + whim * 0.09;
    } else {
        // ---- the land: a bank where there was a step, and no meadow is quite level
        off = clamp(off, vec3(-0.36), vec3(0.36)) + whim * vec3(0.10, 0.09, 0.10);
    }
    float l = length(g);
    if (l > 1e-3) {
        vec3 up = -g / l;
        if (what == SHAPE_LAND) {
            // (between two steps the light should not go back to that of level ground: look two blocks further, up or down?)
            vec2 slope = vec2(0.0);
            for (int k = 0; k < 4; k++) {
                ivec3 d = ivec3(k < 2 ? 2 - 5 * k : -(w.x & 1), 0, k < 2 ? -(w.z & 1) : 2 - 5 * (k - 2));
                float h = float(shapeAt(w + d - ivec3(0, 1, 0)) >= SHAPE_LAND) + float(shapeAt(w + d) >= SHAPE_LAND) - 1.0;
                slope += vec2(k < 2 ? sign(float(d.x)) : 0.0, k < 2 ? 0.0 : sign(float(d.z))) * h;
            }
            up = normalize(up + vec3(-slope.x, 0.0, -slope.y) * 0.24 * step(0.35, up.y));
        }
        outward = normalize(mix(outward, up, 0.92 * share));
    }
    soft = share;
    return off * share;
}
#endif

#endif // ALV_SHAPE

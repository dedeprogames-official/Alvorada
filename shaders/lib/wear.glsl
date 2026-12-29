#ifndef ALV_WEAR
#define ALV_WEAR

/*
    Which picture does the block next door wear?

    A photograph of sand lies over thirty-six blocks, cut into as many pictures (connected textures): the ridge that leaves one block goes on in the next. A shader sees one face at
    a time and knows one picture; a ray that went over the edge of the block came back in at the other side of the same picture, and there was a grid on every beach.

    So every face near the eye writes down what it wears: a map of 128 x 64 x 128 blocks, laid out over the world like tiles (it repeats, nothing has to be moved or wiped), six
    times, once for every side of a block. An entry:
        [0..10] [11..21] where the picture lies in the atlas, in sixteens of texels (a large pack fills an atlas of 32768 x 16384)
        [22..24]         how large it is: 16, 32 .. 2048
        [25..27]         how it lies on the face (wearPose)
        [28..31]         what the block is made of (a mark, no more: two that differ in it are not the same thing). Never 0: an entry that is all 0 is none

    Needs common.
*/
#if defined LABPBR && defined PARALLAX && defined IRIS_FEATURE_CUSTOM_IMAGES
    #define WEAR
#endif

#ifdef WEAR
const float WEAR_REACH = 60.0;                     // (blocks: less than half of what the map spans)

int wearSide(vec3 n) {
    vec3 a = abs(n);
    return a.x > max(a.y, a.z) ? (n.x > 0.0 ? 0 : 1) : (a.y > a.z ? (n.y > 0.0 ? 2 : 3) : (n.z > 0.0 ? 4 : 5));
}
ivec3 wearCell(ivec3 block, int side) { return ivec3(block.x & 127, block.y & 63, (block.z & 127) + 128 * side); }
// The two directions along a side that the pose is told in
void wearAxes(int side, out vec3 a, out vec3 b) {
    a = side < 2 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
    b = side == 2 || side == 3 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
}
// T, B: which way u and v run over the face
uint wearPose(int side, vec3 T, vec3 B) {
    vec3 a, b;
    wearAxes(side, a, b);
    bool turned = abs(dot(T, b)) > abs(dot(T, a));
    return (turned ? 1u : 0u) | (dot(T, turned ? b : a) < 0.0 ? 2u : 0u) | (dot(B, turned ? a : b) < 0.0 ? 4u : 0u);
}
uint wearPlace(ivec2 corner) { return uint(corner.x >> 4) | uint(corner.y >> 4) << 11; }
// material: its lowest bit tells the painted from the unpainted, whatever else falls together
uint wearEntry(ivec2 corner, int size, uint pose, int material) {
    return wearPlace(corner) | uint(findMSB(size) - 4) << 22 | pose << 25 | (1u + uint((material >> 1) & 0x3FFF) % 7u + ((material & 1) != 0 ? 7u : 0u)) << 28;
}
uint wearPoseOf(uint e) { return (e >> 25) & 7u; }
// The step to the next block along u and along v
void wearSteps(uint e, int side, out ivec3 across, out ivec3 down) {
    vec3 a, b;
    wearAxes(side, a, b);
    uint pose = wearPoseOf(e);
    bool turned = (pose & 1u) != 0u;
    across = ivec3(turned ? b : a) * ((pose & 2u) != 0u ? -1 : 1);
    down = ivec3(turned ? a : b) * ((pose & 4u) != 0u ? -1 : 1);
}
ivec2 wearCorner(uint e) { return ivec2(int(e & 2047u), int((e >> 11) & 2047u)) << 4; }
int wearSize(uint e) { return 16 << int((e >> 22) & 7u); }
// (size, pose and material: only a picture that agrees in all three can be the other half of the same photograph)
bool wearSame(uint e, uint f) { return (e >> 22) == (f >> 22); }

#if defined WEAR_READER || defined WEAR_WRITER
uniform usampler3D wearTex;
uint wearAt(ivec3 block, int side) { return texelFetch(wearTex, wearCell(block, side), 0).r; }
#endif

#ifdef WEAR_WRITER
layout(r32ui) uniform writeonly uimage3D wearImg;
// One corner of every face. p: from the eye, mid: from the corner to the middle of the block, n and t: the face and the way u runs, uv and sprite: in the atlas
// Returns the entry (0: this face has no place in the map), and which side of which block it is
uint wearWrite(vec3 p, vec3 mid, vec3 n, vec3 t, vec2 uv, vec4 sprite, vec2 atlas, int material, out ivec3 block, out int side) {
    block = ivec3(0);
    side = 0;
    if (dot(p, p) > sqr(WEAR_REACH + 4.0) || maxOf(abs(n)) < 0.999 || maxOf(abs(t)) < 0.99 || abs(maxOf(abs(mid)) - 0.5) > 0.02 || minOf(abs(mid)) < 0.48) return 0u;
    vec2 ext = (sprite.zw - sprite.xy) * atlas;
    int size = int(ext.x + 0.5);
    if (abs(ext.x - ext.y) > 0.6 || size < 16 || size > 2048 || (size & (size - 1)) != 0) return 0u;
    // (the sign of the game's second direction is not to be trusted: it follows from which corner of the picture sits on this corner of the block)
    vec3 b = cross(n, t);
    b *= dot(b, -mid) * (uv.y - 0.5 * (sprite.y + sprite.w)) < 0.0 ? -1.0 : 1.0;
    block = cameraPositionInt + ivec3(floor(p + cameraPositionFract + mid));
    side = wearSide(n);
    uint e = wearEntry(ivec2(sprite.xy * atlas + 0.5), size, wearPose(side, t, b), material);
    if (wearAt(block, side) != e) imageStore(wearImg, wearCell(block, side), uvec4(e));
    return e;
}
#endif
#endif // WEAR

#endif // ALV_WEAR

#ifndef ALV_GRASS
#define ALV_GRASS

/*
    Living grass.

    Every block of grass close to the eye carries a lawn of real blades (program/gbuffers_grass.glsl), and the lawn, the
    tall grass and the flowers in it all feel whoever walks through them: the player, mobs, dropped items, boats on land.

    Nobody tells a shader where the creatures are, so they report themselves while they are drawn for the shadow map: every
    fragment of one writes its height into a map seen from above (bodyImg, emptied every frame, the lowest point wins). A
    compute pass (program/shadowcomp_grass.glsl) turns that into a field of springs, ten to the block:

        grassImg, page 0   rg: how far the tip of a blade is pushed (in heights of the blade)   ba: how fast it moves
                  page 1   r: how firmly it is held down   g: height of the body that did it   ba: which way it fell

    Only what is really touched gives way: the blades under a foot are trodden down the way they were pushed and stay
    there, a trail that fades within ten seconds; those beside a leg are brushed along, spring back and swing out. What a
    single blade makes of that is its own affair (forces() in gbuffers_grass.glsl). The maps are addressed by world cell
    modulo their size, like the water's.

    Needs common.glsl.
*/

#if defined WORLD_OVERWORLD && defined GRASS_REACTS && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
    #define GRASS_LIVING
#endif

const int   GRASS_N     = 512;
const int   GRASS_MASK  = GRASS_N - 1;
const float GRASS_CELLS = 10.0;                                      // per block
const float GRASS_REACH = float(GRASS_N / 2) / GRASS_CELLS - 2.0;    // blocks from the eye

ivec2 grassCell(vec2 playerXZ) {
    return cameraPositionInt.xz * int(GRASS_CELLS) + ivec2(floor((cameraPositionFract.xz + playerXZ) * GRASS_CELLS));
}

#ifdef GRASS_LIVING

#ifdef GRASS_WRITER
layout(r32ui) uniform uimage2D bodyImg;
// a fragment of a creature. p: relative to the eye
void grassReportBody(vec3 p) {
    if (max(abs(p.x), abs(p.z)) > GRASS_REACH || abs(p.y) > 90.0) return;
    imageAtomicMax(bodyImg, grassCell(p.xz) & GRASS_MASK, uint(65535.0 - (p.y + cameraPositionFract.y + 100.0) * 256.0));
}
#endif

#ifdef GRASS_READER
uniform sampler2D grassTex;
// Is anybody (or the trace of somebody) near this spot? Nine looks, a third of a block apart
bool grassNear(vec3 p) {
    if (max(abs(p.x), abs(p.z)) > GRASS_REACH - 1.0) return false;
    for (int k = 0; k < 9; k++) {
        ivec2 c = grassCell(p.xz + (vec2(float(k % 3), float(k / 3)) - 1.0) * 0.36) & GRASS_MASK;
        if (texelFetch(grassTex, c + ivec2(0, GRASS_N), 0).r > 0.003 || dot(abs(texelFetch(grassTex, c, 0)), vec4(1.0, 1.0, 0.1, 0.1)) > 0.004) return true;
    }
    return false;
}
// What a plant feels.  root: where it stands, relative to the eye, tall: its height in blocks
// -> xy: how far its tip is pushed, in heights of the plant, z: how flat it is pressed (0..1); speed: of xy, per second
vec3 grassTouch(vec3 root, float tall, out vec2 speed) {
    speed = vec2(0.0);
    float edge = max(abs(root.x), abs(root.z));
    if (edge > GRASS_REACH - 1.0) return vec3(0.0);
    vec2 q = (cameraPositionFract.xz + root.xz) * GRASS_CELLS - 0.5, f = fract(q);
    ivec2 i = cameraPositionInt.xz * int(GRASS_CELLS) + ivec2(floor(q));
    vec3 r = vec3(0.0);
    float y = 0.0, w = 1e-4;
    for (int k = 0; k < 4; k++) {
        ivec2 o = ivec2(k & 1, k >> 1), c = (i + o) & GRASS_MASK;
        vec2 m = mix(1.0 - f, f, vec2(o));
        float e = m.x * m.y;
        vec2 b = texelFetch(grassTex, c + ivec2(0, GRASS_N), 0).rg;
        vec4 a = texelFetch(grassTex, c, 0);
        r += e * vec3(a.rg, b.r);
        speed += e * a.ba;
        y += e * b.r * b.g; w += e * b.r;
    }
    // does that body reach down to this plant, or was it somebody on the floor above?
    float over = y / w - (root.y + cameraPositionFract.y);
    float k = smoothstep(tall + 0.14, tall * 0.5, over) * smoothstep(-0.9, -0.45, over);
    k *= 1.0 - smoothstep(GRASS_REACH - 6.0, GRASS_REACH - 1.0, edge);
    speed *= k;
    return r * k;
}
// The same for the plants the game draws itself, short or tall: they bend from the root, the top the most.
// p: a corner of one, relative to the eye, toMid: from there to the middle of its block
vec3 grassBend(vec3 p, vec3 toMid, int mat) {
    if (mat != MAT_PLANT && mat != MAT_PLANT_LOWER && mat != MAT_PLANT_UPPER) return p;
    vec3 mid = p + toMid;
    float soil = mid.y - (mat == MAT_PLANT_UPPER ? 1.5 : 0.5), tall = mat == MAT_PLANT ? 0.85 : 1.80;
    vec2 speed;
    vec3 touch = grassTouch(vec3(mid.x, soil, mid.z), tall, speed);
    float high = max(p.y - soil, 0.0), s = min(high / tall, 1.1);
    p.xz += touch.xy * (tall * (mat == MAT_PLANT ? 0.52 : 0.36) * s * s);                    // (as far as the plant itself, see grow() in gbuffers_grass.glsl)
    p.y -= high * min(0.50 * touch.z + 0.30 * dot(touch.xy, touch.xy), 0.80);
    return p;
}
#endif

#endif // GRASS_LIVING

#if defined STAGE_FRAGMENT && defined GB_GRASS
uniform sampler3D turfTex;                                           // tools/gen_turf.py
const float TURF_DEEP = 0.11;                                        // blocks

// What lies between the tufts: grass so short and dense that no soil shows, looked into from above.
// p: where the eye's ray meets the block (modulo 2 blocks), v: the way it goes, sun: towards the light, pixel: blocks per
// pixel  -> x: height 0..1, y: what makes the blade differ, zw: which way it leans.  lit: how much sun gets there
vec4 grassTurf(vec2 p, vec3 v, vec3 sun, float pixel, out float lit) {
    float z = (clamp(log2(max(pixel * 150.0, 1.0)), 0.0, 3.0) + 0.5) * 0.25;
    vec2 slide = v.xz / max(-v.y, 0.20) * TURF_DEEP;
    float lo = 0.0, hi = 1.0;
    int n = pixel < 0.0075 ? 9 : 4;
    for (int i = 0; i < n; i++) {
        float d = (float(i) + 0.5) / float(n);
        if (textureLod(turfTex, vec3((p + slide * d) * 0.5, z), 0.0).r > 1.0 - d) { hi = d; break; }
        lo = d;
    }
    for (int i = 0; i < 2; i++) {
        float d = 0.5 * (lo + hi);
        if (textureLod(turfTex, vec3((p + slide * d) * 0.5, z), 0.0).r > 1.0 - d) hi = d; else lo = d;
    }
    p += slide * hi;
    vec4 q = textureLod(turfTex, vec3(p * 0.5, z), 0.0);
    // (and the same a little way towards the sun: who stands there and is taller keeps the light for himself)
    float over = textureLod(turfTex, vec3((p + sun.xz / max(sun.y, 0.30) * TURF_DEEP * 0.30) * 0.5, z), 0.0).r - q.r - 0.22;
    lit = 1.0 - 0.75 * smoothstep(0.0, 0.40, over);
    return q;
}
#endif

#endif // ALV_GRASS

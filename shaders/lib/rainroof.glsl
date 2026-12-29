#ifndef ALV_RAINROOF
#define ALV_RAINROOF

/*
    What keeps the rain off. The game says how much of the sky a surface sees, and that tells wet from dry: under a roof it is darker. But a pane of glass lets all of
    that light through and not one drop, and so there were puddles in every greenhouse and snow on the floor under every skylight. For each column of the map of
    blocks program/shadowcomp_lava.glsl keeps how high the topmost thing in it reaches (by its place in the world, so that nothing has to move along with the eye).
*/
#if defined WORLD_OVERWORLD && defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && !defined VOXY_PATCH
#define RAIN_ROOF_MAP
uniform sampler2D lavaTex;
// p: relative to the eye. 1: something hangs over it and keeps it dry
float rainRoof(vec3 p) {
    if (max(abs(p.x), abs(p.z)) > 92.0) return 0.0;
    ivec2 w = cameraPositionInt.xz + ivec2(floor(p.xz + cameraPositionFract.xz));
    vec2 r = texelFetch(lavaTex, (w + 30720000) % 192, 0).ba;
    // (the map ends at 92 blocks, and so did the roofs: under a great glass house the floor was wet from there on, up to a sharp line)
    return r.y > 0.5 && r.x > p.y + cameraPosition.y + 1.5 ? 1.0 - smoothstep(78.0, 92.0, max(abs(p.x), abs(p.z))) : 0.0;
}
// the same with a soft rim, for the waves: under the eaves they lie down by and by, over two blocks
float rainRoofSoft(vec3 p) {
    vec2 q = p.xz + cameraPositionFract.xz - 0.5, f = fract(q);
    float sum = 0.0;
    for (int k = 0; k < 16; k++) {
        vec2 o = vec2(float(k & 3), float(k >> 2)) - 1.0 - f, w = max(2.0 - abs(o), 0.0);
        sum += w.x * w.y * rainRoof(p + vec3(o.x, 0.0, o.y));
    }
    return sum / 16.0;
}
#else
float rainRoof(vec3 p) { return 0.0; }
float rainRoofSoft(vec3 p) { return 0.0; }
#endif

#endif // ALV_RAINROOF

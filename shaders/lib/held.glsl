#ifndef ALV_HELD
#define ALV_HELD

/*
    What one holds in the hand is the thing one sees most of all, and it was a flat picture: a sword of paper. The game says which item it is (item.properties 20101 .. 20105), so the
    parts of it that are metal shine like metal and the parts that are crystal like crystal; the stick they are tied to stays wood. Told apart by their colour.

    A blade of gem is cut: every one of its little squares lies at an angle of its own and mirrors another piece of the sky. A blade of metal is forged: nearly even. And the outline of
    both is ground to an edge that catches the light. (Fragment stage of gbuffers_hand. A resource pack that brings its own maps is left alone)
*/
uniform int currentRenderedItemId;

// How much of it glows: what gives light in the hand (the same numbers as in heldLightColor) shines where its picture is a flame or a lamp
float heldEmission(vec3 srgb) {
    int id = currentRenderedItemId;
    if (id < 10021 || id > 10057) return 0.0;
    int like = id == 10021 ? MAT_TORCH : (id == 10024 ? MAT_SOUL : (id == 10025 ? MAT_REDSTONE : (id == 10034 ? MAT_COPPER_FIRE : (id == 10054 ? MAT_MAGMA : (id >= 10056 ? MAT_GLOW_PARTIAL : (id >= 10050 ? MAT_GLOW_FULL : -1))))));
    return like < 0 ? 0.0 : matEmission(like, srgb, -1.0);
}

// n: turned here, srgb: the colour of the picture, sp: smoothness and reflectance. Returns the material, or -1: nothing special
int heldMaterial(sampler2D pic, vec2 uv, vec4 sprite, vec3 wp, vec3 T, vec3 B, inout vec3 n, inout vec3 srgb, out vec2 sp) {
    int id = currentRenderedItemId;
    sp = vec2(0.0);
    if (id < 20101 || id > 20105) return -1;
    float mx = maxOf(srgb), mn = minOf(srgb), sat = (mx - mn) / max(mx, 1e-3), l = luminance(srgb), is;
    if (id == 20101)      is = 1.0 - smoothstep(0.16, 0.30, sat);                                               // iron: grey
    else if (id == 20102) is = smoothstep(0.36, 0.44, l) * smoothstep(0.02, 0.10, srgb.r - srgb.b);            // gold: brighter than any stick
    else if (id == 20103) is = smoothstep(0.02, 0.10, max(min(srgb.g, srgb.b) - srgb.r, srgb.b - srgb.g));     // diamond, emerald, amethyst
    else if (id == 20104) is = 1.0 - smoothstep(0.24, 0.36, sat);                                               // netherite
    else                  is = smoothstep(0.30, 0.42, mx) * smoothstep(0.10, 0.22, srgb.r - srgb.g);            // copper
    bool gem = id == 20103;
    // the little square of the picture (sixteen to a side, whatever the size of the file)
    vec2 ext = max(sprite.zw - sprite.xy, vec2(1e-6)), q = (uv - sprite.xy) / ext * 16.0, c = floor(q), f = q - c - 0.5;
    float wide = length(dFdx(wp)) / max(length(dFdx(q)), 1e-6);                  // (how wide one of them is. Asked before anybody leaves: slopes are only known where all neighbours go the same way)
    if (is < 0.5) return -1;
    vec2 h = hash22(c + float(id & 7) * 17.0) - 0.5;
    vec2 tilt = gem ? h * 0.62 + f * 0.22 : h * 0.12 + f * 0.12;
    // the ground edge: towards the side where the picture ends
    vec2 s = vec2(f.x < 0.0 ? -1.0 : 1.0, f.y < 0.0 ? -1.0 : 1.0), nx = c + vec2(s.x, 0.0), ny = c + vec2(0.0, s.y);
    float ax = nx.x < 0.0 || nx.x > 15.0 ? 0.0 : textureLod(pic, sprite.xy + (nx + 0.5) / 16.0 * ext, 0.0).a;
    float ay = ny.y < 0.0 || ny.y > 15.0 ? 0.0 : textureLod(pic, sprite.xy + (ny + 0.5) / 16.0 * ext, 0.0).a;
    // (and the thing as a whole is a little rounded, so that what it mirrors runs from the sky to the ground across it: that is how one knows metal)
    tilt += (q - 8.0) * (gem ? 0.022 : 0.036);
    tilt += s * smoothstep(vec2(0.05), vec2(0.48), abs(f)) * vec2(1.0 - step(0.5, ax), 1.0 - step(0.5, ay)) * 0.95;
    // (the narrow sides are single squares of the picture: sixteenths of those would be grit)
    if (wide > 0.012) n = normalize(n + T * tilt.x + B * tilt.y);
    if (gem) {
        // (light goes into it and comes back out coloured: deeper where it is thick, clear at the edges)
        srgb = mix(srgb * srgb * 1.10, srgb, 0.45);
        sp = vec2(0.90, 0.17);
        return MAT_GEM;
    }
    sp = vec2(id == 20104 ? 0.56 : (id == 20101 ? 0.62 : 0.68), 1.0);
    srgb *= 0.88;                                                                                                // (polished, not chromed: the sun in it must not burn a hole into the picture)
    return MAT_METAL;
}

#endif // ALV_HELD

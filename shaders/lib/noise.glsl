#ifndef ALV_NOISE
#define ALV_NOISE

#ifndef VOXY_PATCH
uniform sampler2D noisetex;       // 256x256 white noise, bilinear, repeating
uniform sampler2D bluenoisetex;   // 128x128, four independent blue-noise channels, nearest, repeating
#endif

// smooth (C1) 2D value noise out of the white noise texture, one fetch
// (The mixing is done here and not by the card. A card knows only 256 steps between two texels: where the noise is drawn out over kilometres, as in the map that
// says where there are clouds, that is a step every twenty metres, along and across, and whoever stood under a cloud saw a net in it)
float noise2(vec2 x) {
    vec2 i = floor(x);
    vec2 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
#ifdef VOXY_PATCH
    // (the mod binds textures with whatever filter was left over: do it by hand)
    ivec2 p = ivec2(i);
    return mix(mix(texelFetch(noisetex, p & 255, 0).r, texelFetch(noisetex, (p + ivec2(1, 0)) & 255, 0).r, f.x),
               mix(texelFetch(noisetex, (p + ivec2(0, 1)) & 255, 0).r, texelFetch(noisetex, (p + ivec2(1, 1)) & 255, 0).r, f.x), f.y);
#else
    vec4 g = textureGather(noisetex, (i + 1.0) / 256.0, 0);
    return mix(mix(g.w, g.z, f.x), mix(g.x, g.y, f.x), f.y);
#endif
}
vec2 noise2v(vec2 x) {
    vec2 i = floor(x);
    vec2 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
#ifdef VOXY_PATCH
    ivec2 p = ivec2(i);
    return mix(mix(texelFetch(noisetex, p & 255, 0).gb, texelFetch(noisetex, (p + ivec2(1, 0)) & 255, 0).gb, f.x),
               mix(texelFetch(noisetex, (p + ivec2(0, 1)) & 255, 0).gb, texelFetch(noisetex, (p + ivec2(1, 1)) & 255, 0).gb, f.x), f.y);
#else
    vec4 g = textureGather(noisetex, (i + 1.0) / 256.0, 1), b = textureGather(noisetex, (i + 1.0) / 256.0, 2);
    return mix(mix(vec2(g.w, b.w), vec2(g.z, b.z), f.x), mix(vec2(g.x, b.x), vec2(g.y, b.y), f.x), f.y);
#endif
}
float fbm2(vec2 x) {
    return noise2(x) * 0.5 + noise2(x * 2.03 + 17.1) * 0.25 + noise2(x * 4.11 + 41.7) * 0.125 + noise2(x * 8.27 + 3.3) * 0.0625;
}

// smooth cellular noise: 1 at the middle of a cell, 0 on the borders (resolution independent)
float cells2(vec2 x) {
    vec2 i = floor(x);
    vec2 f = fract(x);
    float d = 8.0;
    for (int b = -1; b <= 1; b++) {
        for (int a = -1; a <= 1; a++) {
            vec2 g = vec2(float(a), float(b));
            vec2 r = g + hash22(i + g) - f;
            d = min(d, dot(r, r));
        }
    }
    return saturate(1.0 - sqrt(d));
}

#ifdef STAGE_FRAGMENT
// Blue noise that is re-shuffled every frame with a low-discrepancy offset: spatially blue, and each
// pixel walks a well distributed sequence over time, which is exactly what temporal filters want.
vec4 blueNoise(vec2 fragCoord) {
    vec4 n = texelFetch(bluenoisetex, ivec2(fragCoord) & 127, 0);
#ifdef TAA
    n = fract(n + float(frameCounter % 64) * vec4(0.61803399, 0.75487767, 0.56984029, 0.41421356));
#endif
    return n;
}
// static variant (no temporal shuffle)
vec4 blueNoiseStatic(vec2 fragCoord) {
    return texelFetch(bluenoisetex, ivec2(fragCoord) & 127, 0);
}
#endif

#endif // ALV_NOISE

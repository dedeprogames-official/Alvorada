#ifndef ALV_BLOOM
#define ALV_BLOOM

#define BLOOM_TILES 7

// Tile for mip level 'lod' (1..7) inside the bloom atlas: xy = origin, zw = size, in uv units.
// The half-size tile sits on the left; the smaller ones are stacked in a column to its right.
vec4 bloomTileRect(float lod) {
    float s = exp2(-lod);
    if (lod < 1.5) return vec4(0.0, 0.0, s, s);
    return vec4(0.51, 0.5 - exp2(1.0 - lod) + (lod - 2.0) * 0.012, s, s);
}

// Above them, in the empty half of the atlas: how bright the picture is round about, for the local exposure in final.
// x: mean, y: mean of the square of the light in stops from middle grey
const vec4 ZONE_RECT = vec4(0.0, 0.60, 0.0625, 0.0625);

#ifdef STAGE_FRAGMENT
// bicubic (B-spline) read of one tile
vec3 atlasTileSample(sampler2D tex, vec4 rect, vec2 uv, vec2 viewSz) {
    vec2 t = rect.xy + uv * rect.zw;
    vec2 size = viewSz;
    vec2 pos = t * size - 0.5;
    vec2 f = fract(pos);
    vec2 ip = floor(pos);
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
    vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
    vec2 w2 = (1.0 + 3.0 * f + 3.0 * f * f - 3.0 * f * f * f) / 6.0;
    vec2 w3 = f * f * f / 6.0;
    vec2 g0 = w0 + w1;
    vec2 g1 = w2 + w3;
    vec2 h0 = (ip - 1.0 + w1 / g0 + 0.5) / size;
    vec2 h1 = (ip + 1.0 + w3 / g1 + 0.5) / size;
    // keep the taps inside the tile
    vec2 lo = rect.xy + 0.5 / size;
    vec2 hi = rect.xy + rect.zw - 0.5 / size;
    h0 = clamp(h0, lo, hi);
    h1 = clamp(h1, lo, hi);
    return textureLod(tex, vec2(h0.x, h0.y), 0.0).rgb * g0.x * g0.y
         + textureLod(tex, vec2(h1.x, h0.y), 0.0).rgb * g1.x * g0.y
         + textureLod(tex, vec2(h0.x, h1.y), 0.0).rgb * g0.x * g1.y
         + textureLod(tex, vec2(h1.x, h1.y), 0.0).rgb * g1.x * g1.y;
}
vec3 bloomTileSample(sampler2D tex, vec2 uv, float lod, vec2 viewSz) { return atlasTileSample(tex, bloomTileRect(lod), uv, viewSz); }
#endif

#endif // ALV_BLOOM

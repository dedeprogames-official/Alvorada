#ifndef ALV_FAR_WATER
#define ALV_FAR_WATER

/*
    Water and other see-through blocks beyond the game's own chunks (Voxy, Distant Horizons). They leave the same
    record in colortex8/9 as gbuffers_water does, and composite resolves both alike. Glass, ice, slime ... can not be
    blended here (nothing is lit yet when Voxy draws), so they leave a record as well, marked by its alpha:

      colortex8  rg: normal (oct)  b: distance  a: 1 water, 0.75 anything else
      colortex9  water: as in gbuffers_translucent
                 else:  r: 2x8 (sky light, block light)  g: 2x8 (red, green)  b: 2x8 (blue, opacity)  a: material / 255
    (blending has to be off)
*/
#define FAR_GLASS_MARK 0.75

// stands: this water neither runs nor falls (its sides are those of a tank)
void farWaterRecord(vec3 pos, vec3 n, vec2 light, vec3 tint, bool stands, float t, out vec4 data, out vec4 aux) {
    float dist = length(pos);
    vec3 V = -pos / max(dist, 1e-4);
    vec3 Nw;
    float rough, falls = 0.0;
    if (abs(n.y) > 0.5) {
        float pixelAngle = 2.0 * gbufferProjectionInverse[1][1] / viewHeight;
        WaterSurface w = waterSurface(waterCoord(pos), t, dist, pixelAngle, abs(V.y));
        Nw = waterNormal(w);
        if (n.y < 0.0) Nw = -Nw;
        rough = saturate(sqrt(w.variance) * 2.5);
    } else if (stands) {
        Nw = n;
        rough = 0.0;
        falls = TOUCH_PANE;
    } else {
        // a falling sheet
        vec2 q = fallingCoord(pos, n);
        const float e = 0.04;
        vec2 dh = fallingShape(q, t, e).yz;
        vec3 across = abs(n.x) > abs(n.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
        Nw = normalize(n - (across * dh.x + vec3(0.0, 1.0, 0.0) * dh.y) / e * 0.16);
        rough = 0.30;
        falls = TOUCH_FALLS;
    }
    float bright = max((tint.r + 2.0 * tint.g + tint.b) * 0.25, 1e-3);
    float co = (tint.r - tint.b) / bright, cg = (tint.g - 0.5 * (tint.r + tint.b)) / bright;       // (as in gbuffers_translucent)
    data = vec4(encodeNormal(Nw), encodeWaterDist(dist), 1.0);
    aux = vec4(pack2x8(vec2(light.y, rough)), pack2x8(clamp(vec2(co, cg) * 0.125 + 0.5, 0.0, 1.0)), pack2x8(vec2(light.x, falls)), 1.0);
}
void farGlassRecord(vec3 pos, vec3 n, vec2 light, vec3 srgb, float opacity, int mat, out vec4 data, out vec4 aux) {
    data = vec4(encodeNormal(n), encodeWaterDist(length(pos)), FAR_GLASS_MARK);
    aux = vec4(pack2x8(light.yx), pack2x8(srgb.rg), pack2x8(vec2(srgb.b, opacity)), (float(mat) + 0.25) / 255.0);
}

#endif // ALV_FAR_WATER

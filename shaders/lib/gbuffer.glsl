#ifndef ALV_GBUFFER
#define ALV_GBUFFER

/*
    G-buffer layout (opaque geometry):
      colortex1  RGBA16   rg: shading normal (world, octahedral)   b: geometric normal (2x8 oct)
                          a : light map (2x8: block light, sky light)
      colortex2  RGBA8    rgb: albedo (sRGB as authored)           a: ambient occlusion (vanilla x texture)
      colortex3  RGBA8    r: perceptual smoothness  g: F0 / metal (LabPBR convention)
                          b: emission               a: (material class + 64 x relief shade, 0..3) / 255
*/
#include "/lib/material.glsl"

struct GBufferData {
    vec3 albedo;        // linear
    vec3 normal;        // world space shading normal
    vec3 flatNormal;    // world space geometric normal
    float blockLight;
    float skyLight;
    float ao;
    float smoothness;
    float f0;
    float emission;
    int material;
    int shade;          // how much of the sun the texture's own relief takes away here, in thirds (0..3)
};

#ifdef STAGE_FRAGMENT
void encodeGBuffer(GBufferData g, vec3 albedoSrgb, out vec4 o1, out vec4 o2, out vec4 o3) {
    o1 = vec4(encodeNormal(g.normal), pack2x8(encodeNormal(g.flatNormal)), pack2x8(vec2(g.blockLight, g.skyLight)));
    o2 = vec4(albedoSrgb, g.ao);
    o3 = vec4(g.smoothness, g.f0, g.emission, (float(g.material + 64 * g.shade) + 0.25) / 255.0);
}

GBufferData decodeGBuffer(vec4 t1, vec4 t2, vec4 t3) {
    GBufferData g;
    g.normal = decodeNormal(t1.rg);
    g.flatNormal = decodeNormal(unpack2x8(t1.b));
    vec2 lm = unpack2x8(t1.a);
    g.blockLight = lm.x;
    g.skyLight = lm.y;
    g.albedo = srgbToLinear(t2.rgb);
    g.ao = t2.a;
    g.smoothness = t3.r;
    g.f0 = t3.g;
    g.emission = t3.b;
    int m = int(t3.a * 255.0);
    g.material = m & 63;
    g.shade = m >> 6;
    return g;
}
#endif

#endif // ALV_GBUFFER

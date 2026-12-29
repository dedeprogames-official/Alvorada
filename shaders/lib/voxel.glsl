#ifndef ALV_VOXEL
#define ALV_VOXEL

/*
    Coloured block light.

    Minecraft knows how bright block light is at every spot, but not its colour. So the blocks around
    the camera are written into a 3D map while the shadow map is drawn: what is solid, what lets light
    through and tints it, what shines and in which colour (read off the block's own texture, so lamps
    added by mods work like any other). From there light spreads from cell to cell, a step or two per
    frame, like heat through air: around corners, not through walls, mixing where two lamps meet.

    The flood gives surfaces the hue of their block light and gives the air around a lamp its glow. How
    bright a surface is still follows the game's own light level, which is always up to date.

    Needs common.glsl.
*/

#if defined COLORED_LIGHT && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS
    #define VOXEL_LIGHT
#endif

const ivec3 VOX_SIZE = ivec3(192, 96, 192);       // blocks (must match shaders.properties)

// camera-relative position -> position in the map, in cells
vec3 voxelCoord(vec3 p) { return p + cameraPositionFract + vec3(VOX_SIZE / 2); }
bool insideVoxels(vec3 c) { return all(greaterThanEqual(c, vec3(1.0))) && all(lessThan(c, vec3(VOX_SIZE - 1))); }
// 1 well inside the map .. 0 at its border
float voxelFade(vec3 c) {
    vec3 d = min(c, vec3(VOX_SIZE) - c);
    return saturate((minOf(d) - 2.0) / 10.0);
}

// A cell is one 32 bit number, ordered so that "the larger one wins" is the right rule when several
// faces of a block write it:  [31:28] kind  [27:24] light level  [23:18] brightness  [17:0] colour 6:6:6
const uint VOX_STANDS = 1u;      // air, but something stands in it: a flower (level 0), a fence, a lantern (level 0.8), something flat as wide as the block: a rail, a plate, a trapdoor (level 1)
const uint VOX_TINT  = 2u;       // lets light through, tinted
const uint VOX_SOLID = 4u;
const uint VOX_LIGHT = 8u;

uint voxelPack(uint kind, float level, float bright, vec3 c) {
    uvec3 q = uvec3(saturate(c) * 63.0 + 0.5);
    return (kind << 28) | (uint(saturate(level) * 15.0 + 0.5) << 24) | (uint(saturate(bright) * 63.0 + 0.5) << 18)
         | (q.r << 12) | (q.g << 6) | q.b;
}
uint  voxelKind(uint v)  { return v >> 28; }
float voxelLevel(uint v) { return float((v >> 24) & 15u) / 15.0; }
vec3  voxelColor(uint v) { return vec3(float((v >> 12) & 63u), float((v >> 6) & 63u), float(v & 63u)) / 63.0; }
float voxelBright(uint v) { return float((v >> 18) & 63u) / 63.0; }
// Leaves are tinted cells whose (otherwise unused) level is full; their colour is that of the leaf itself
bool  voxelIsLeaf(uint v) { return (v >> 24) == ((VOX_TINT << 4) | 15u); }
vec3  voxelLeafColor(uint v) { return sqr(voxelColor(v)) * sqr(voxelBright(v)); }
// what light loses on its way through a tinted cell
vec3  voxelTint(uint v) { return voxelIsLeaf(v) ? 0.56 + 0.20 * voxelColor(v) : voxelColor(v); }

#if defined VOXEL_LIGHT && !defined VOXEL_WRITER && !defined VOXEL_FLOOD
uniform sampler3D floodTexA;

// The light in the air at a camera-relative position
vec3 voxelLight(vec3 p) {
    vec3 c = voxelCoord(p);
    float f = voxelFade(c);
    return f > 0.0 ? textureLod(floodTexA, c / vec3(VOX_SIZE), 0.0).rgb * f : vec3(0.0);
}
// The hue of the block light that reaches a surface (brightest channel = 1); known: 0 = no idea
vec3 voxelLightHue(vec3 p, vec3 n, out float known) {
    vec3 L = voxelLight(p + n * 0.55);
    float m = maxOf(L);
    known = smoothstep(2e-5, 4e-4, m);
    return L / max(m, 1e-8);
}
#endif

// Light sources in the player's hand have no place in the map: colour by item.properties
vec3 heldLightColor(int id) {
    if (id == 10024) return vec3(0.20, 0.85, 1.00);      // soul fire
    if (id == 10025) return vec3(1.00, 0.12, 0.04);      // redstone
    if (id == 10034) return vec3(0.30, 1.00, 0.34);      // the flame of copper
    if (id == 10050 || id == 10057) return vec3(0.70, 0.95, 1.00);      // sea lantern, glow lichen
    if (id == 10051) return vec3(0.55, 1.00, 0.45);      // verdant froglight
    if (id == 10052) return vec3(1.00, 0.62, 0.92);      // pearlescent froglight
    if (id == 10054) return vec3(1.00, 0.36, 0.08);      // lava
    if (id == 10055) return vec3(1.00, 0.94, 0.98);      // end rod, beacon
    if (id == 10056) return vec3(0.75, 0.50, 1.00);      // amethyst
    return vec3(1.00, 0.66, 0.34);
}

#endif // ALV_VOXEL

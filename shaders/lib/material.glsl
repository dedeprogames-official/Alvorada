#ifndef ALV_MATERIAL
#define ALV_MATERIAL

/*
    Material classes. block.properties maps blocks to 10000 + class.
    The class travels through the G-buffer in 8 bits.
*/
#define MAT_DEFAULT       0
#define MAT_WATER         1
#define MAT_LAVA          2
#define MAT_LEAVES        3
#define MAT_PLANT         4
#define MAT_PLANT_LOWER   5
#define MAT_PLANT_UPPER   6
#define MAT_VINE          7
#define MAT_WATER_PLANT   8
#define MAT_LILY          9
#define MAT_STEM          10
#define MAT_TURF          11    // grass blocks. Only far terrain needs to know: for everything else they are MAT_DEFAULT
#define MAT_FIRE          20
#define MAT_TORCH         21
#define MAT_LANTERN       22
#define MAT_GLOW_FULL     23
#define MAT_SOUL          24
#define MAT_REDSTONE      25
#define MAT_MAGMA         26
#define MAT_GLOW_PARTIAL  27
#define MAT_PORTAL        28
#define MAT_END_PORTAL    29
#define MAT_GLASS         30
#define MAT_ICE           31
#define MAT_SLIME         32
#define MAT_PAVED         33
#define MAT_COPPER_FIRE   34    // torches and lanterns of copper: their flame is green
#define MAT_METAL         40
#define MAT_GEM           41
#define MAT_POLISHED      42
#define MAT_SNOW          43
#define MAT_SAND          44
#define MAT_WOOD          45
#define MAT_MASONRY       46
#define MAT_CLOTH         47
#define MAT_GLAZED        48
#define MAT_ORE           49
#define MAT_ENTITY        50
#define MAT_HAND          51
#define MAT_PARTICLE      52
#define MAT_WATER_PANE    61    // water that stands still, from the side (only gbuffers_translucent tells it from the rest)
#define MAT_UNLIT         60    // drawn as-is (lightning, beacon beam, glowing eyes)

// How things that stand on the ground grow, as the lawn sees it (gbuffers_grass.glsl)
#define GROWS_NOT        0
#define GROWS_NOWHERE   255     // (a face inside the crown of a tree, or outside the picture: not drawn at all)
#define GROWS_TURF       1      // a grass block
#define GROWS_SHORT      2      // short grass: replaced by a tuft
#define GROWS_TALL       3      // tall grass, the lower half: replaced by a high tuft
#define GROWS_TALL_TOP   4      //             the upper half: gone
#define GROWS_SOFT       5      // flowers, ferns, crops: they bend
#define GROWS_DOUBLE     6      // plants of two blocks, lower ...
#define GROWS_DOUBLE_TOP 7      // ... and upper half
#define GROWS_WOODY      8      // saplings, bushes: they bend a little
#define GROWS_GRAIN      9      // ripe wheat: replaced by stalks with ears
#define GROWS_GREEN      10     // wheat that is still green
#define GROWS_CROWN      11     // leaves of a tree: twigs grow out of the skin of the crown (from here on: blocks, not plants)
#define GROWS_NEEDLES    12     // the same, a fir
#define GROWS_BLOSSOM    13     // the same, a cherry
#define GROWS_FERN       14     // fronds in an arch
#define GROWS_FERN_HIGH  15     // the large one, lower half: grows them all
#define GROWS_FERN_TOP   16     //                upper half: gone
#define GROWS_FLOWER     20     // + species: poppy, cornflower, dandelion, daisy, bluet, allium, tulip, orchid, lily of the valley
bool growsCrown(int k) { return k >= GROWS_CROWN && k <= GROWS_BLOSSOM; }
bool growsTop(int k) { return k == GROWS_DOUBLE_TOP || k == GROWS_TALL_TOP || k == GROWS_FERN_TOP; }      // stands on another block of the same plant
int growsAs(float id) {
    int i = int(id + 0.5) - 10000;
    if (i == MAT_TURF) return GROWS_TURF;
    if (i == 12) return GROWS_SHORT;
    if (i == 13) return GROWS_TALL;
    if (i == 14) return GROWS_TALL_TOP;
    if (i == 15) return GROWS_WOODY;
    if (i >= 100 && i <= 108) return GROWS_FLOWER + i - 100;
    if (i >= 113 && i <= 115) return GROWS_FERN + i - 113;
    if (i == 18) return GROWS_GRAIN;
    if (i == 19) return GROWS_GREEN;
    if (i == MAT_PLANT) return GROWS_SOFT;
    if (i == MAT_PLANT_LOWER) return GROWS_DOUBLE;
    if (i == MAT_PLANT_UPPER) return GROWS_DOUBLE_TOP;
#ifdef LEAVES_3D
    if (i == MAT_LEAVES) return GROWS_CROWN;
    if (i == 16) return GROWS_NEEDLES;
    if (i == 17) return GROWS_BLOSSOM;
#endif
    return GROWS_NOT;
}

// What nobody built: 1 the land, 2 the wood of a tree with its bark on, 0 everything else (see shape.glsl)
int natureOf(float id) {
    int i = int(id + 0.5) - 10000;
#ifdef SOFT_LAND
    if (i == 120 || i == MAT_TURF || i == MAT_SAND) return 1;
#endif
#ifdef ROUND_CROWNS
    if (i == 121) return 2;
#endif
    return 0;
}

int materialFromBlockId(float id) {
    int i = int(id + 0.5);
    if (i == 10012 || i == 10015 || i == 10018 || i == 10019) return MAT_PLANT;
    if (i == 10016 || i == 10017) return MAT_LEAVES;
    if (i == 10120 || i == 10121) return MAT_DEFAULT;
    if (i == 10130) return MAT_WATER;               // (still)
    if (i == 10131) return MAT_FIRE;                // (blue)
    if (i == 10246 || i == 10247) return MAT_MASONRY;
    if (i == 10248) return MAT_TORCH;               // (a campfire: of its logs only the embers shine; the flame is told by its slanting faces)
    if (i == 10249) return MAT_SOUL;
    if (i >= 10100 && i <= 10115) return i == 10114 ? MAT_PLANT_LOWER : (i == 10115 ? MAT_PLANT_UPPER : MAT_PLANT);
    if (i == 10013) return MAT_PLANT_LOWER;
    if (i == 10014) return MAT_PLANT_UPPER;
    return (i >= 10000 && i < 10256 && i != 10000 + MAT_TURF) ? i - 10000 : MAT_DEFAULT;
}

// Water that neither runs nor falls. Its upright faces can only be seen where glass, ice or leaves hold it back: the side of a tank, and no waterfall
bool waterStands(float id) { return int(id + 0.5) == 10130; }

bool matIsFoliage(int m) { return m >= MAT_LEAVES && m <= MAT_STEM; }

// how much light crosses the surface (0 = opaque)
float matSubsurface(int m) {
    if (m == MAT_LEAVES) return 0.85;
    if (m == MAT_WATER_PLANT) return 0.22;             // (water has already taken the edge off the light)
    if (m >= MAT_PLANT && m <= MAT_LILY) return 1.0;
    if (m == MAT_STEM) return 0.45;
    if (m == MAT_SNOW) return 0.14;
    if (m == MAT_ICE || m == MAT_SLIME) return 0.5;
    return 0.0;
}

// Emission 0..1 from the class, the albedo and (when Iris provides it) the block's light level.
// 'lightLevel' is 0..1 (block emission / 15), or -1 when unknown.
float matEmission(int m, vec3 albedo, float lightLevel) {
    float lum = luminance(albedo);
    float mx = maxOf(albedo);
    float sat = mx > 1e-4 ? (mx - minOf(albedo)) / mx : 0.0;
    if (m == MAT_LAVA)   return 0.50 + 0.50 * smoothstep(0.40, 0.80, lum);      // crust and cracks
    if (m == MAT_FIRE)   return 1.0;
    if (m == MAT_SOUL)   return smoothstep(0.30, 0.75, mx) * smoothstep(-0.14, 0.02, albedo.b - albedo.r);         // (the blue of it, up to its white heart. The wood under a camp fire of souls is pale as well: it burned white)
    if (m == MAT_COPPER_FIRE) return smoothstep(0.66, 0.92, mx) * smoothstep(0.02, 0.20, max(albedo.g - albedo.r, minOf(albedo) - 0.70));
    if (m == MAT_TORCH)  return smoothstep(0.55, 0.92, mx) * smoothstep(0.25, 0.6, albedo.r - albedo.b * 0.6);
    if (m == MAT_LANTERN) return smoothstep(0.55, 0.95, mx) * smoothstep(0.15, 0.5, albedo.r - albedo.b);
    if (m == MAT_GLOW_FULL) return 0.35 + 0.65 * smoothstep(0.3, 0.9, lum);
    if (m == MAT_REDSTONE) return smoothstep(0.45, 0.9, albedo.r) * smoothstep(0.25, 0.6, albedo.r - albedo.g);
    if (m == MAT_MAGMA)  return smoothstep(0.35, 0.85, albedo.r) * smoothstep(0.1, 0.45, albedo.r - albedo.b) * 0.8;
    if (m == MAT_GLOW_PARTIAL) return smoothstep(0.45, 0.95, mx) * smoothstep(0.25, 0.7, sat) * 0.8;
    if (m == MAT_PORTAL || m == MAT_END_PORTAL) return 0.9;
    if (m == MAT_UNLIT)  return 1.0;
#ifdef GLOWING_ORES
    if (m == MAT_ORE)    return smoothstep(0.24, 0.55, sat) * smoothstep(0.25, 0.75, mx) * 0.40;
#endif
    // unknown block that emits light (mods): bright, saturated texels glow
    // (and the berries of the cave vines)
    if (lightLevel > 0.3 && (m == MAT_DEFAULT || m == MAT_VINE))
        return lightLevel * smoothstep(0.5, 0.95, mx) * 0.8;
    return 0.0;
}

// perceptual smoothness and F0 for blocks that have no specular map
vec2 matSpecular(int m, vec3 albedo) {
    if (m == MAT_METAL)    return vec2(0.78, 1.00);     // f0 >= 0.9 means "metal: use albedo as F0"
    if (m == MAT_GEM)      return vec2(0.86, 0.08);
    if (m == MAT_POLISHED) return vec2(0.70, 0.04);
    // (asphalt: thousands of small stones worn flat on top. From above it is matt and dark, along the street it carries the lamps, the cars' lights and the sky)
    if (m == MAT_PAVED)    return vec2(0.57, 0.045);
    if (m == MAT_GLASS)    return vec2(0.95, 0.04);
    if (m == MAT_ICE)      return vec2(0.88, 0.02);
    if (m == MAT_SLIME)    return vec2(0.80, 0.04);
    if (m == MAT_SNOW)     return vec2(0.30, 0.02);
    if (m == MAT_LEAVES)   return vec2(0.40, 0.03);
    if (m == MAT_LAVA)     return vec2(0.0, 0.0);
    if (m == MAT_GLAZED)   return vec2(0.80, 0.05);
    if (m == MAT_WOOD)     return vec2(0.30, 0.035);
    if (m == MAT_MASONRY)  return vec2(0.22, 0.035);
    if (m == MAT_CLOTH)    return vec2(0.0, 0.02);
    return vec2(0.12, 0.03);
}

// how deep the relief read from a vanilla texture may go (0 = leave the surface flat)
float matRelief(int m) {
    if (m == MAT_MASONRY)  return 1.20;
    if (m == MAT_WOOD)     return 0.75;
    if (m == MAT_CLOTH)    return 0.70;
    if (m == MAT_LEAVES)   return 0.70;
    if (m == MAT_SAND)     return 0.60;
    if (m == MAT_POLISHED || m == MAT_GEM) return 0.35;
    if (m == MAT_PAVED)    return 0.55;
    if (m == MAT_METAL || m == MAT_GLAZED) return 0.22;
    if (m == MAT_SNOW)     return 0.30;
    if (m == MAT_TORCH || m == MAT_LANTERN || m == MAT_COPPER_FIRE || m == MAT_REDSTONE || m == MAT_MAGMA || m == MAT_GLOW_PARTIAL) return 0.60;
    if (m != MAT_DEFAULT && m != MAT_ORE) return 0.0;
    return 1.0;
}

#endif // ALV_MATERIAL

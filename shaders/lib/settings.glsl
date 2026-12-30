#ifndef ALV_SETTINGS
#define ALV_SETTINGS

// The feeling of the whole picture in one click (what it does: mood.glsl). ABOUT and MORE are only signs in the menu
#define MOOD 0 // [0 1 2 3 4 5 6]
#define ABOUT 0 // [0]
#define MORE 0 // [0]

/*
    Alvorada Shaders - user options.
    Every "#define X v // [a b c]" below is picked up by Iris and shown in the shader options screen
    (layout in shaders.properties, names in lang/*.lang).
*/

// ------------------------------------------------------------------------------------------------
// Sky / atmosphere
// ------------------------------------------------------------------------------------------------
#define SUN_PATH_ROTATION -32.0 // [-50.0 -45.0 -40.0 -35.0 -32.0 -30.0 -25.0 -20.0 -15.0 -10.0 -5.0 0.0 5.0 10.0 15.0 20.0 25.0 30.0 35.0 40.0 45.0 50.0]
#define SUN_ANGULAR_RADIUS 1.15 // [0.27 0.5 0.75 1.0 1.15 1.5 2.0 2.5 3.0]
#define MOON_ANGULAR_RADIUS 2.6 // [0.27 0.5 1.0 1.3 1.6 2.0 2.5 2.6 3.0 4.0]
#define ATMOSPHERE_HAZE 0.45 // [0.0 0.25 0.35 0.45 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define SKY_BRIGHTNESS 1.5 // [0.75 1.0 1.25 1.5 1.75 2.0 2.5]
#define STARS_AMOUNT 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define MILKY_WAY
#define SHOOTING_STARS
#define AURORA
#define AURORA_BRIGHTNESS 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0]
#define NIGHT_BLUE 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define RAINBOW
#define RAINBOW_BRIGHTNESS 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0]

// ------------------------------------------------------------------------------------------------
// Clouds
// ------------------------------------------------------------------------------------------------
#define CLOUDS
#define CLOUD_QUALITY 2 // [0 1 2 3]
#define CLOUD_UPSCALE 3 // [1 2 3 4]
#define CLOUD_ALTITUDE 250.0 // [160.0 180.0 200.0 220.0 250.0 280.0 320.0 360.0 420.0 500.0 600.0 800.0]
#define CLOUD_THICKNESS 320.0 // [160.0 200.0 240.0 280.0 320.0 360.0 420.0 500.0 600.0 800.0]
#define SUN_WINDOW 16 // [0 8 16 24 32]
#define CLOUD_SCALE 2.5 // [1.0 1.5 2.0 2.5 3.0 4.0 5.0]
#define CLOUD_COVERAGE 0.0 // [-0.3 -0.25 -0.2 -0.15 -0.1 -0.05 0.0 0.05 0.1 0.15 0.2 0.25 0.3]
#define CLOUD_DYNAMIC_WEATHER
#define CLOUD_SPEED 1.0 // [0.0 0.25 0.5 0.75 1.0 1.5 2.0 3.0 5.0 10.0]
#define CLOUD_HIGH_LAYER
#define FAR_HILLS                // ranges of hills in the haze beyond the last chunk (not with a far-terrain mod)
#define CLOUD_ALTO_LAYER         // a second storey of wide, soft clouds above the first
//#define CLOUD_LOW_LAYER        // a second field of small flat clouds under the big ones
#define CLOUD_SOFTNESS 0.7 // [0.0 0.2 0.4 0.5 0.6 0.7 0.8 0.9 1.0]
#define CLOUD_SHADOWS
#define CLOUD_SHADOW_STRENGTH 1.0 // [0.25 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.25]

// ------------------------------------------------------------------------------------------------
// Lighting / shadows
// ------------------------------------------------------------------------------------------------
#define SHADOW_QUALITY 2 // [0 1 2 3]
#define SHADOW_SOFTNESS 1.3 // [0.0 0.25 0.5 0.75 1.0 1.3 1.5 2.0 3.0]
#define COLORED_SHADOWS
#define SUBSURFACE_SCATTERING
#define AO_QUALITY 2 // [0 1 2 3]
#define AO_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5]
#define BLOCKLIGHT_WARMTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5]
#define BLOCKLIGHT_BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0]
#define MIN_LIGHT 1.0 // [0.0 0.25 0.5 0.75 1.0 1.5 2.0 3.0 4.0]
#define HANDHELD_LIGHT
#define EMISSIVE_STRENGTH 1.0 // [0.0 0.5 0.75 1.0 1.25 1.5 2.0]

// ------------------------------------------------------------------------------------------------
// Water
// ------------------------------------------------------------------------------------------------
#define WATER_WAVE_SCALE 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define WATER_REFRACTION
#define WATER_RIPPLES
#define SHORE_WAVES
#define SHORE_WAVE_HEIGHT 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define WATER_RIPPLE_STRENGTH 1.5 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define WATER_CAUSTICS
#define WATER_CLARITY 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0]
#define WATER_BIOME_TINT 0.5 // [0.0 0.25 0.5 0.75 1.0]
#define REFLECTION_QUALITY 2 // [0 1 2 3]
#define GLOWING_SEA
#define RAIN_PUDDLES
#define SNOW_COVER
#define SANDSTORMS
#define BLIZZARDS
#define LIGHTNING_FLASHES
#define LIGHTNING_BRIGHTNESS 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0]

// ------------------------------------------------------------------------------------------------
// Fog / volumetrics
// ------------------------------------------------------------------------------------------------
#define VOLUMETRIC_FOG
#define SUNBEAMS
#define BIOME_AIR
#define FIREFLIES
#define REAL_FIRE
#define REAL_SMOKE
#define FALLING_LEAVES
#define MOTES
#define DUST_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.5 2.0 3.0]
#define WATER_LIGHT
#define NETHER_PARTICLES
#define NETHER_SMOKE 1.0        // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define HEAT_HAZE
#define HALOS
#define BIRDS
#define CAVE_FOG
#define SUNBEAM_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define SUN_SHAFTS
#define SHAFT_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define VL_QUALITY 2 // [0 1 2 3]
#define VOLUMETRIC_AIR
#define AIR_BODY 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define FOG_DENSITY 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define MORNING_MIST 1.0 // [0.0 0.5 1.0 1.5 2.0]

// ------------------------------------------------------------------------------------------------
// Post processing
// ------------------------------------------------------------------------------------------------
#define TAA
#define TAA_SHARPEN 0.8 // [0.0 0.15 0.3 0.45 0.6 0.8 1.0]
#define BLOOM
#define DOF_MODE 0 // [0 1 2]
#define DOF_FOCUS 0 // [0 1 2 3 4 5 6 8 10 12 15 20 25 30 40 50 75 100]
#define DOF_APERTURE 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0 4.0]
//#define MOTION_BLUR
//#define LONG_EXPOSURE
//#define GRIDLINES
#define CHROMATIC_ABERRATION 0.0 // [0.0 0.25 0.5 1.0 1.5 2.0 3.0]
#define WATER_ON_LENS
#define BODY_EFFECTS
#define MOTION_BLUR_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0]
#define LAND_ARRIVES
#define LOADING_SCREEN                 // the Alvorada opening right after the pack loads: the name, and how far things are
#define LOADING_LANGUAGE 0 // [0 1]
#define LOCAL_EXPOSURE
#define LOCAL_LIFT 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define GLARE_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define BLOOM_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define AUTO_EXPOSURE
#define EXPOSURE 0.0 // [-2.0 -1.5 -1.0 -0.75 -0.5 -0.25 0.0 0.25 0.5 0.75 1.0 1.5 2.0]
#define SATURATION 1.0 // [0.0 0.5 0.75 0.9 1.0 1.1 1.2 1.3 1.5]
#define DAYLIGHT_BLUE 0.6 // [0.0 0.2 0.4 0.6 0.8 1.0]
#define CONTRAST 1.2 // [0.8 0.9 1.0 1.05 1.1 1.15 1.2 1.3]
#define WHITE_BALANCE 0.0 // [-1.0 -0.5 -0.25 0.0 0.25 0.5 1.0]
#define VIGNETTE 0.15 // [0.0 0.1 0.15 0.25 0.35 0.5]
#define FILM_GRAIN 0.0 // [0.0 0.25 0.5 1.0]

// ------------------------------------------------------------------------------------------------
// Terrain
// ------------------------------------------------------------------------------------------------
#define WAVING_PLANTS
#define WAVING_LEAVES
#define LAVA_WAVES
#define LAVA_WAVE_HEIGHT 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define WAVING_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define GRASS_3D
#define GRASS_DENSITY 2 // [1 2 3]
#define GRASS_DISTANCE 36.0         //[16.0 20.0 24.0 28.0 32.0 36.0 40.0 48.0 56.0 64.0 80.0 96.0 128.0]
#define GRASS_HEIGHT 0.50 // [0.20 0.25 0.30 0.35 0.40 0.45 0.50 0.60 0.70 0.85]
#define GRASS_WIDTH 0.026 // [0.018 0.022 0.026 0.032 0.038 0.045 0.055]
#define GRASS_REACTS
//#define ROUND_CROWNS
//#define SOFT_LAND
#define LEAVES_3D
#define LEAVES_DENSITY 2 // [1 2 3]
#define LEAVES_DISTANCE 48.0 // [16.0 24.0 32.0 40.0 48.0 64.0 80.0 96.0 128.0 160.0]
#define LABPBR
#define PARALLAX
#define PARALLAX_DEPTH 0.25 // [0.05 0.08 0.1 0.12 0.15 0.2 0.25 0.3 0.4 0.5]
#define PACK_EDGES
#define RELIEF
// IA: Depther, our own neural network, worked out by the shader itself: it makes the relief of every block texture (experimental, off by default)
//#define DEPTHER
// Depther: version and model, chosen in the menu (written by depther/instala.py)
#define DEPTHER_PICK 130 // [130 131 120 121 110 111 100]
#if DEPTHER_PICK == 130
    #define DEPTHER_MODEL 15
#elif DEPTHER_PICK == 131
    #define DEPTHER_MODEL 16
#elif DEPTHER_PICK == 120
    #define DEPTHER_MODEL 13
#elif DEPTHER_PICK == 121
    #define DEPTHER_MODEL 14
#elif DEPTHER_PICK == 110
    #define DEPTHER_MODEL 11
#elif DEPTHER_PICK == 111
    #define DEPTHER_MODEL 12
#elif DEPTHER_PICK == 100
    #define DEPTHER_MODEL 10
#else
    #define DEPTHER_MODEL 15
#endif
// /Depther choice
#define DEPTHER_DEPTH 0.09 // [0.06 0.09 0.12 0.16 0.2 0.25]
#define DEPTHER_CALM                   // 1.2: what has hardly any relief (polished stone, boards) stays flat
#define DEPTHER_PACK_METAL      // metal blocks keep the pack's own relief
#define DEPTHER_HAND16                 // textures of 16: the relief is Alvorada's own hand, which keeps boards and bricks square
//#define DEPTHER_PACK_DETAIL          // with a PBR pack: its own fine grain and shine on top of the AI's shape
//#define DEPTHER_OUTLINE              // the frame round the block one looks at (it floats over the deep relief)
#define RELIEF_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define CONTACT_SHADOWS
#define INDIRECT_LIGHT
#define TRACED_LIGHT
#define INDIRECT_STRENGTH 1.75 // [0.25 0.5 0.75 1.0 1.25 1.5 1.75 2.0 2.5]
#define NATURAL_FOLIAGE
//#define GLOWING_ORES
#define SEASONS 0 // [0 1 2 3 4 5]
#define SEASON_LENGTH 8 // [1 2 4 8 12 16 24 32]
#define COLORED_LIGHT
#define LIGHT_GLOW
#define LIGHT_GLOW_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0]

// ------------------------------------------------------------------------------------------------
// Iris only lists an on/off option in its menu if it meets it in a plain #ifdef somewhere.
// ------------------------------------------------------------------------------------------------
#ifdef MILKY_WAY
#endif
#ifdef RELIEF
#endif
#ifdef LOCAL_EXPOSURE
#endif
#ifdef LAND_ARRIVES
#endif
#ifdef TRACED_LIGHT
#endif
#ifdef SUN_SHAFTS
#endif
#ifdef PARALLAX
#endif
#ifdef DEPTHER
#endif
#ifdef DEPTHER_PACK_DETAIL
#endif
#ifdef DEPTHER_CALM
#endif
#ifdef DEPTHER_OUTLINE
#endif
#ifdef GLOWING_ORES
#endif
#ifdef BIOME_AIR
#endif
#ifdef FIREFLIES
#endif
#ifdef REAL_FIRE
#endif
#ifdef REAL_SMOKE
#endif
#ifdef FALLING_LEAVES
#endif
#ifdef MOTES
#endif
#ifdef WATER_LIGHT
#endif
#ifdef NETHER_PARTICLES
#endif
#ifdef HEAT_HAZE
#endif
#ifdef HALOS
#endif
#ifdef BIRDS
#endif
#ifdef BODY_EFFECTS
#endif
#ifdef GLOWING_SEA
#endif
#ifdef CAVE_FOG
#endif
#ifdef LONG_EXPOSURE
#endif
#ifdef GRIDLINES
#endif
#ifdef LOADING_SCREEN
#endif
#ifdef WATER_ON_LENS
#endif
#ifdef INDIRECT_LIGHT
#endif
#ifdef MOTION_BLUR
#endif
#ifdef NATURAL_FOLIAGE
#endif
#ifdef COLORED_LIGHT
#endif
#ifdef LIGHT_GLOW
#endif
#ifdef CONTACT_SHADOWS
#endif
#ifdef SHOOTING_STARS
#endif
#ifdef AURORA
#endif
#ifdef RAINBOW
#endif
#ifdef SNOW_COVER
#endif
#ifdef SANDSTORMS
#endif
#ifdef BLIZZARDS
#endif
#ifdef LIGHTNING_FLASHES
#endif
#ifdef SUNBEAMS
#endif
#ifdef CLOUDS
#endif
#ifdef CLOUD_DYNAMIC_WEATHER
#endif
#ifdef CLOUD_HIGH_LAYER
#endif
#ifdef CLOUD_ALTO_LAYER
#endif
#ifdef CLOUD_SHADOWS
#endif
#ifdef COLORED_SHADOWS
#endif
#ifdef SUBSURFACE_SCATTERING
#endif
#ifdef HANDHELD_LIGHT
#endif
#ifdef WATER_REFRACTION
#endif
#ifdef SHORE_WAVES
#endif
#ifdef WATER_RIPPLES
#endif
#ifdef WATER_CAUSTICS
#endif
#ifdef RAIN_PUDDLES
#endif
#ifdef VOLUMETRIC_FOG
#endif
#ifdef TAA
#endif
#ifdef BLOOM
#endif
#ifdef AUTO_EXPOSURE
#endif
#ifdef LAVA_WAVES
#endif
#ifdef WAVING_PLANTS
#endif
#ifdef GRASS_3D
#endif
#ifdef GRASS_REACTS
#endif
#ifdef ROUND_CROWNS
#endif
#ifdef SOFT_LAND
#endif
#ifdef LEAVES_3D
#endif
#ifdef WAVING_LEAVES
#endif
#ifdef LABPBR
#endif

// ------------------------------------------------------------------------------------------------
// (twigs grow in the same stages as the lawn: without it there are none)
#if defined LEAVES_3D && !defined GRASS_3D
    #undef LEAVES_3D
#endif

// Dimensions without a sun
// ------------------------------------------------------------------------------------------------
#if defined WORLD_NETHER || defined WORLD_END
    #define NO_SKY_WORLD
    #undef CLOUDS
    #undef CLOUD_SHADOWS
    #undef RAIN_PUDDLES
#endif

// ------------------------------------------------------------------------------------------------
// Derived quality tables (not options)
// ------------------------------------------------------------------------------------------------
#if SHADOW_QUALITY == 0
    #define SHADOW_BLOCKER_SAMPLES 6
    #define SHADOW_FILTER_SAMPLES 8
#elif SHADOW_QUALITY == 1
    #define SHADOW_BLOCKER_SAMPLES 8
    #define SHADOW_FILTER_SAMPLES 12
#elif SHADOW_QUALITY == 2
    #define SHADOW_BLOCKER_SAMPLES 12
    #define SHADOW_FILTER_SAMPLES 20
#else
    #define SHADOW_BLOCKER_SAMPLES 16
    #define SHADOW_FILTER_SAMPLES 32
#endif

#if CLOUD_QUALITY == 0
    #define CLOUD_STEPS 28
    #define CLOUD_LIGHT_STEPS 4
#elif CLOUD_QUALITY == 1
    #define CLOUD_STEPS 44
    #define CLOUD_LIGHT_STEPS 5
#elif CLOUD_QUALITY == 2
    #define CLOUD_STEPS 64
    #define CLOUD_LIGHT_STEPS 6
#else
    #define CLOUD_STEPS 104
    #define CLOUD_LIGHT_STEPS 10
#endif

#if VL_QUALITY == 0
    #define VL_STEPS 10
#elif VL_QUALITY == 1
    #define VL_STEPS 16
#elif VL_QUALITY == 2
    #define VL_STEPS 26
#else
    #define VL_STEPS 44
#endif

#if REFLECTION_QUALITY == 0
    #define SSR_STEPS 0
#elif REFLECTION_QUALITY == 1
    #define SSR_STEPS 20
#elif REFLECTION_QUALITY == 2
    #define SSR_STEPS 36
#else
    #define SSR_STEPS 64
#endif

const float voxelDistance = 96.0;        // blocks around the player that are always drawn into the shadow pass

#endif // ALV_SETTINGS


// (a fixed day of haze, 0 hazy .. 10 clear, for comparing pictures; -1: every day its own)
#ifndef AIR_DAY
#define AIR_DAY -1
#endif

// What the picture shows: 0 the picture; for finding where the light goes wrong: 1 direct light (sun, moon) on white,
// 2 indirect light (sky, clouds, bounce, lamps) on white, 3 shadows (grey: how much of the sun arrives; blue: taken by a cloud),
// 4 what the air lets through, 5 what the air adds, 6 how squarely the light meets each surface, 7 the normals
#define DEBUG_VIEW 0 // [0 1 2 3 4 5 6 7]
#define ROUGH_DIFFUSE

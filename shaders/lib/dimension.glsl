#ifndef ALV_DIMENSION
#define ALV_DIMENSION

/*
    The dimensions without a sun: the Nether (thick glowing fog coloured by the biome) and the End (islands in the rings of a
    giant planet, lit by a black hole).
    Needs common.glsl, noise.glsl.
*/
#ifdef NO_SKY_WORLD

#ifdef WORLD_NETHER
#include "/lib/inferno.glsl"
#endif

#ifdef WORLD_END
/*
    The sun of the End is the gas that falls into a black hole: a low, golden light with long shadows. Everything else - the shade,
    the dust in the air, the polished stone - takes its colour from the sky around (lib/endsky.glsl).
*/
#include "/lib/endsky.glsl"
vec3 dimFogRadiance() { return vec3(0.020, 0.013, 0.046); }
// (gold on the edges, violet in the shade. A light as yellow as a lamp made the whole island mustard: this one is the white of the inner ring with the gold of the outer)
vec3 dimAmbient()  { return vec3(0.033, 0.025, 0.080); }
vec3 dimLight()    { return vec3(1.00, 0.755, 0.505) * 0.84 * (1.0 + 0.8 * endFlashIntensity); }
float dimFogDensity() { return 0.0016; }
vec3 dimSky(vec3 rd) { return endSky(normalize(rd), 0.5, false); }
// the dust between the islands glows a little by itself: violet here, rose there
vec3 endAirHue(float x) { return mix(vec3(0.16, 0.10, 0.80), vec3(0.78, 0.16, 0.52), smoothstep(0.30, 0.75, x)); }
#endif

#endif // NO_SKY_WORLD
#endif // ALV_DIMENSION

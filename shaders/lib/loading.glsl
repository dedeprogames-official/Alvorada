/*
    The opening: the name ALVORADA and what is still being made ready, over the picture, right after the pack loads and after a
    change of world. (While the card is still compiling no shader runs, so nothing can be shown then: the screen comes with the
    first picture.) What it counts is real: the sky's tables, the coloured light spreading, and the blocks the mason has to make,
    which with the AI on is the network's work.

    A small buffer keeps the state: all zeros when the pack is built, and kept when the window changes its size.
*/
#ifndef ALV_LOADING
#define ALV_LOADING
#include "/lib/settings.glsl"

#if defined LOADING_SCREEN && defined IRIS_FEATURE_SSBO && defined IRIS_FEATURE_COMPUTE_SHADERS && defined IRIS_FEATURE_CUSTOM_IMAGES
    #define LOADING_ON
#endif
// (as in lib/carve.glsl, where the mason's queue lives)
#if defined LOADING_ON && defined RELIEF
    #define LOAD_BLOCKS
#endif

#define ALV_VERSION ivec3(1, 2, 6)      // (as at the top of CHANGELOG.md)

#ifdef LOADING_ON
layout(std430, binding = 1) buffer LoadState {
    float loadTime;         // seconds since the pack was built, the time of the frames added up
    float loadReadyAt;      // loadTime when everything was first ready, 0 before
    float loadShown;        // the bar as it is drawn: it never goes back
    float loadSky;          // 0..1: the sky's tables
    float loadLight;        // 0..1: the coloured light
    uint loadFrames;
    uint loadQuiet;         // frames in a row with next to nothing left in the mason's queue
    uint loadDone, loadTotal;
};
#endif
#endif

// written by depther/instala.py: Depther's places in its buffer (vec4) for the model chosen in the menu - do not edit
#ifndef ALV_DEPTHER
#define ALV_DEPTHER
#include "/lib/settings.glsl"
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
    #define DEPTHER_ON
#endif
#define DEP_BATCH 2
#define DEP_HEAD 26
#if DEPTHER_MODEL == 16
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#define DEP_CALM_GRAIN
#define DEP_GROOVES
#define DEP_STRIDE 49152
#define DEP_IN 0
#define DEP_OUT 40960
#elif DEPTHER_MODEL == 13
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 1.50
#define DEP_NET_METAL
#define DEP_CALM_GRAIN
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#elif DEPTHER_MODEL == 14
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#define DEP_CALM_GRAIN
#define DEP_STRIDE 49152
#define DEP_IN 0
#define DEP_OUT 40960
#elif DEPTHER_MODEL == 11
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#elif DEPTHER_MODEL == 12
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 2.50
#define DEP_STRIDE 49152
#define DEP_IN 0
#define DEP_OUT 40960
#elif DEPTHER_MODEL == 10
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#else
#define DEP_ABSOLUTE
#define DEP_MATERIALS
#define DEP_NORMAL_GAIN 1.50
#define DEP_NET_METAL
#define DEP_CALM_GRAIN
#define DEP_GROOVES
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#endif
#endif

// written by depther/instala.py: Depther's places in its buffer (vec4) - do not edit
#ifndef ALV_DEPTHER
#define ALV_DEPTHER
#if defined DEPTHER && defined IRIS_FEATURE_SSBO && defined LABPBR && defined PARALLAX
    #define DEPTHER_ON
#endif
#define DEP_BATCH 2
#define DEP_HEAD 4
#define DEP_STRIDE 139264
#define DEP_IN 0
#define DEP_OUT 131072
#endif

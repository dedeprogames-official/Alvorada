#ifndef ALV_CLOUD_LIGHT
#define ALV_CLOUD_LIGHT

/*
    Per-frame light setup for the clouds, computed once in a vertex shader (4 vertices) and handed to
    every fragment as flat varyings. Needs common.glsl, atmosphere.glsl, clouds.glsl.
*/

#ifdef STAGE_VERTEX
    #define ALV_FLAT flat out
#else
    #define ALV_FLAT flat in
#endif

ALV_FLAT vec3 vClDir;
ALV_FLAT vec3 vClIrr;
ALV_FLAT float vClMoon;
ALV_FLAT vec3 vClSH0;
ALV_FLAT vec3 vClSH1;
ALV_FLAT vec3 vClSH2;
ALV_FLAT vec3 vClSH3;
ALV_FLAT vec3 vClGround;

#ifdef STAGE_VERTEX
void writeCloudLight() {
    float altKm = (CLOUD_BASE_ALT + CLOUD_TOP_ALT) * 0.0005;
    vec3 sunI  = SUN_IRRADIANCE * atmLightTransmittance(ATM_RG + altKm, gSunDir.y);
    vec3 moonI = MOON_IRRADIANCE * gMoonPhaseLit * atmLightTransmittance(ATM_RG + altKm, gMoonDir.y);
    bool useMoon = luminance(moonI) > luminance(sunI);
    vClDir  = useMoon ? gMoonDir : gSunDir;
    vClIrr  = useMoon ? MOON_IRRADIANCE * gMoonPhaseLit : SUN_IRRADIANCE * mix(vec3(1.0), gLate, 0.75);
    vClMoon = useMoon ? 1.0 : 0.0;

    SH1 sh = shFromSky(gSunDir);
    vClSH0 = sh.c0;
    vClSH1 = sh.c1;
    vClSH2 = sh.c2;
    vClSH3 = sh.c3;

    // light leaving the ground (albedo ~0.2), which fills the cloud bases from below
    vec3 eG = SUN_IRRADIANCE * atmLightTransmittance(ATM_RG + 0.0005, gSunDir.y) * max(gSunDir.y, 0.0)
            + MOON_IRRADIANCE * gMoonPhaseLit * atmLightTransmittance(ATM_RG + 0.0005, gMoonDir.y) * max(gMoonDir.y, 0.0);
    vClGround = (eG * INV_PI + shIrradiance(sh, vec3(0.0, 1.0, 0.0))) * 0.2;
}
#else
CloudLight readCloudLight() {
    CloudLight cl;
    cl.lightDir = vClDir;
    cl.lightIrr = vClIrr;
    cl.moonAmount = vClMoon;
    cl.skySH = SH1(vClSH0, vClSH1, vClSH2, vClSH3);
    cl.groundBounce = vClGround;
    return cl;
}
#endif

#endif // ALV_CLOUD_LIGHT

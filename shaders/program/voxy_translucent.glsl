/*
    Voxy, water and everything see-through: see far_water.glsl
*/
#include "/lib/settings.glsl"
#include "/lib/basics.glsl"
#include "/lib/noise.glsl"
#include "/lib/gbuffer.glsl"
#include "/lib/water.glsl"
#include "/lib/voxy.glsl"
#include "/lib/far_water.glsl"

layout(location = 0) out vec4 waterData;
layout(location = 1) out vec4 waterAux;

void voxy_emitFragment(VoxyFragmentParameters p) {
    vec3 pos = voxyPlayerPos();
    int mat = materialFromBlockId(float(p.customId));
    vec3 n = voxyNormal(p.face);
    vec2 light = voxyLight(p.lightMap);
    if (mat == MAT_WATER) farWaterRecord(pos, n, light, p.tinting.rgb, waterStands(float(p.customId)), frameTimeCounter, waterData, waterAux);
    else farGlassRecord(pos, n, light, p.sampledColour.rgb * p.tinting.rgb, p.sampledColour.a, mat, waterData, waterAux);
}

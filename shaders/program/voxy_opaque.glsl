/*
    Voxy, solid terrain. The mod draws its far chunks right after the game's own ones and calls voxy_emitFragment for
    every pixel; from there on they are treated exactly like near terrain: same G-buffer, same passes.
    (this text is appended to a shader of the mod: uniforms and samplers are declared by it, see voxy.json)
*/
#include "/lib/settings.glsl"
#include "/lib/basics.glsl"
#include "/lib/noise.glsl"
#include "/lib/gbuffer.glsl"
#include "/lib/surface.glsl"
#include "/lib/voxy.glsl"

layout(location = 0) out vec4 out1;
layout(location = 1) out vec4 out2;
layout(location = 2) out vec4 out3;

void voxy_emitFragment(VoxyFragmentParameters p) {
    vec3 wp = voxyPlayerPos() + cameraPosition;
    vec3 texel = p.sampledColour.rgb, n = voxyNormal(p.face);
    if (int(p.customId) == 10000 + MAT_TURF && abs(n.y) < 0.5 && minOf(p.tinting.rgb) > 0.99) texel = turfSide(texel, wp, vec2(climateHeat, climateRain));
    farSurface(texel, p.tinting.rgb, n, voxyLight(p.lightMap), 1.0, wp, materialFromBlockId(float(p.customId)), out1, out2, out3);
}

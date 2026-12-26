#ifndef ALV_SHAFTS
#define ALV_SHAFTS

/*
    Sunlight on its way through air and water, for whoever marches along a line of sight.
    Needs shadows, clouds, water.
*/

// light visibility at p in the colours of the glass on the way, a: without them; and the metres of water the light crossed (0 if none)
vec4 fogShadow(vec3 p, out float waterDepth) {
    waterDepth = 0.0;
    vec3 clip = (shadowProjection * vec4((shadowModelView * vec4(toShadowFrame(p), 1.0)).xyz, 1.0)).xyz;
    float edge = max(maxOf(abs(clip.xy)), abs(clip.z) * SHADOW_Z_SCALE);
    if (edge > 0.98) return vec4(1.0);
    vec3 sp = shadowDistort(clip) * 0.5 + 0.5;
    float v1 = texture(shadowtex1HW, sp);
    vec3 light = vec3(v1);
    float v0 = texture(shadowtex0HW, sp);
    if (v0 < v1 - 0.01) {
        if (textureLod(shadowcolor1, sp.xy, 0.0).r > 0.5) {
            float z0 = textureLod(shadowtex0, sp.xy, 0.0).r;
            waterDepth = max(sp.z - z0, 0.0) / (0.5 * SHADOW_Z_SCALE * abs(shadowProjection[2][2]));
        } else {
            light = v1 * mix(textureLod(shadowcolor0, sp.xy, 0.0).rgb, vec3(1.0), v0);
        }
    }
    return vec4(light, v1);
}

// (drifting particles scatter forwards, but a diver sees shafts of light on every side)
float waterPhase(float cosT) { return mix(1.0 / (4.0 * PI), phaseHG(cosT, 0.66), 0.55) * 1.25; }

// The sun in the water at p: what the surface lets in, drunk on the way down. The swell gathers it into shafts a few metres wide, with dark water in between.
// clear: 1 the sea, less: how much of its taking the water does; wd: metres of water it came through
vec3 sunInWater(vec3 p, vec3 L, vec3 sunlight, float clear, out float wd) {
    vec4 sh = fogShadow(p, wd);
    vec3 sun = sunlight * sh.rgb * cloudShadow(p, L) * 0.97;
    if (wd > 0.0) {
        vec2 top = waterCoord(p + L * wd);
        sun *= waterTransmittance(wd * 0.80 * clear) * mix(1.0, waterCaustics(top, gTime, wd), 0.6);
        float sw = noise2(top * 0.27 + vec2(gTime * 0.11, -gTime * 0.07)) * 0.60
                 + noise2(top * 0.71 - vec2(gTime * 0.16, gTime * 0.10)) * 0.40;
        float shaft = smoothstep(0.40, 0.74, sw);
        sun *= mix(1.0, 0.10 + 3.7 * shaft * shaft, smoothstep(0.5, 4.0, wd));
    }
    return sun;
}

#endif // ALV_SHAFTS

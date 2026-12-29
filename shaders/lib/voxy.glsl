#ifndef ALV_VOXY
#define ALV_VOXY

// What the Voxy programs know about a pixel besides its colour

// camera-relative position (1 / gl_FragCoord.w is the distance along the axis of view, in any projection)
vec3 voxyPlayerPos() {
    vec2 ndc = gl_FragCoord.xy * 2.0 / vec2(viewWidth, viewHeight) - 1.0;
#ifdef TAA
    ndc -= jitterPixels(frameCounter) * 2.0 / vec2(viewWidth, viewHeight);
#endif
    vec4 v = gbufferProjectionInverse * vec4(ndc, 0.0, 1.0);
    vec3 d = v.xyz / v.w;
    return (gbufferModelViewInverse * vec4(d / (-d.z * gl_FragCoord.w), 1.0)).xyz;
}
// faces: down, up, north, south, west, east
vec3 voxyNormal(uint face) {
    float s = (face & 1u) != 0u ? 1.0 : -1.0;
    uint axis = face >> 1;
    return axis == 0u ? vec3(0.0, s, 0.0) : (axis == 1u ? vec3(0.0, 0.0, s) : vec3(s, 0.0, 0.0));
}
// x: block light, y: sky light
vec2 voxyLight(vec2 lm) { return saturate((lm - 1.0 / 32.0) * (32.0 / 30.0)); }

#endif // ALV_VOXY

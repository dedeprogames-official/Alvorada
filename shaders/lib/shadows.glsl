#ifndef ALV_SHADOWS
#define ALV_SHADOWS

/*
    Sun / moon shadow map.

    - the map is distorted towards the camera (much more resolution where you look)
    - percentage-closer soft shadows: a blocker search estimates how far the occluder is, and the filter
      radius grows with that distance, so shadows are crisp at the contact and blur away from it
    - translucent occluders tint the light (stained glass), water is flagged so the receiver can apply
      absorption and caustics
    - the blocker depth doubles as a thickness estimate for subsurface scattering in foliage
*/

const int   shadowMapResolution = 3072;       // [1024 1536 2048 3072 4096 6144 8192]
const float shadowDistance = 192.0;           // [96.0 128.0 160.0 192.0 224.0 256.0 320.0 384.0 512.0]
const float shadowDistanceRenderMul = 1.0;
const float shadowIntervalSize = 2.0;
const bool  shadowHardwareFiltering = true;
#ifdef WORLD_END
const float sunPathRotation = -66.0;            // (low light from the black hole: see lib/dimension.glsl)
#else
const float sunPathRotation = SUN_PATH_ROTATION;
#endif
const float ambientOcclusionLevel = 1.0;
const float eyeBrightnessHalflife = 4.0;
const float wetnessHalflife = 160.0;
const float drynessHalflife = 400.0;
const float centerDepthHalflife = 1.2;

const float SHADOW_DISTORT = 0.88;
const float SHADOW_Z_SCALE = 0.25;

float shadowDistortFactor(vec2 clipXY) {
    return length(clipXY) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT);
}
vec3 shadowDistort(vec3 clip) {
    clip.xy /= shadowDistortFactor(clip.xy);
    clip.z *= SHADOW_Z_SCALE;
    return clip;
}

#if defined STAGE_FRAGMENT && !defined PROGRAM_SHADOW

uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2DShadow shadowtex0HW;
uniform sampler2DShadow shadowtex1HW;
uniform sampler2D shadowcolor0;
uniform sampler2D shadowcolor1;

struct ShadowInfo {
    vec3 light;         // rgb visibility of the direct light (tinted by translucent occluders)
    float blockerDepth; // metres of "stuff" between the surface and the light (for subsurface), < 0 = none
    float waterDepth;   // metres of water the light crossed to get here, 0 = none
    float fade;         // 1 inside the shadow map .. 0 beyond its range
    float beyond;       // visibility of the light out there, where the map has no say
    float leafy;        // how much of what stands in the light is leaves and grass, 0..1
};

vec2 vogelDisk(int i, int n, float rot) {
    float r = sqrt((float(i) + 0.5) / float(n));
    float a = float(i) * 2.39996323 + rot;
    return vec2(cos(a), sin(a)) * r;
}

// world-space size of a shadow map texel at a given (undistorted) clip position
float shadowTexelSize(float distortFactor) {
    return 2.0 * shadowDistance / float(shadowMapResolution) * distortFactor * distortFactor / (1.0 - SHADOW_DISTORT);
}

// p: camera-relative world position; n: geometric normal; L: light direction (all world space)
// noise.x rotates the kernels, noise.y jitters them
ShadowInfo sampleShadow(vec3 p, vec3 n, vec3 L, vec2 noise, int blockerSamples, int filterSamples) {
    ShadowInfo info;
    info.light = vec3(1.0);
    info.blockerDepth = -1.0;
    info.waterDepth = 0.0;
    info.fade = 0.0;
    info.beyond = 1.0;
    info.leafy = 1.0;

    vec3 sv0 = (shadowModelView * vec4(toShadowFrame(p), 1.0)).xyz;
    vec3 clip0 = (shadowProjection * vec4(sv0, 1.0)).xyz;
    float f0 = shadowDistortFactor(clip0.xy);
    float texel = shadowTexelSize(f0);

    float NoL = dot(n, L);
    // normal-offset bias: push the lookup off the surface by about a texel, more at grazing angles
    float slope = sqrt(saturate(1.0 - NoL * NoL));
    // (but far off, where a texel is as large as a door, that would lift the lookup off the ground by the height of a man, and every shadow would lie apart from what
    // casts it. A quarter of a metre at most; the rest goes into the depth that is compared, where it moves nothing sideways)
    float off = texel * (0.75 + 1.75 * slope), offN = min(off, 0.25);
    float sink = (off - offN) * max(abs(NoL), 0.25);
    vec3 pb = p + n * offN + L * texel * 0.25;

    vec3 sv = (shadowModelView * vec4(toShadowFrame(pb), 1.0)).xyz;
    vec3 clip = (shadowProjection * vec4(sv, 1.0)).xyz;
    float edge = max(maxOf(abs(clip.xy)), abs(clip.z) * SHADOW_Z_SCALE);
    info.fade = 1.0 - smoothstep(0.86, 0.98, edge);
    if (info.fade <= 0.0) return info;

    float f = shadowDistortFactor(clip.xy);
    vec3 sp = shadowDistort(clip) * 0.5 + 0.5;
    // conversions between world metres, shadow depth and shadow uv
    float zPerMetre = 0.5 * SHADOW_Z_SCALE * abs(shadowProjection[2][2]);
    float uvPerMetre = 0.5 * abs(shadowProjection[0][0]) / f;
    float tanTheta = min(slope / max(abs(NoL), 0.05), 4.0);

    float rot = noise.x * TAU;

    // ---- 1. blocker search -------------------------------------------------------------------
    // (in the rain the edges are three times as wide, and so is the search, or they would break off half way)
    float searchWorld = clamp(0.30 * SHADOW_SOFTNESS * mix(1.0, 3.0, rainStrength) + texel * 1.5, texel * 2.0, mix(1.2, 2.1, rainStrength));
    float blk = 0.0;
    float blkN = 0.0;
    vec2 leaf = vec2(0.0);
    for (int i = 0; i < blockerSamples; i++) {
        vec2 o = vogelDisk(i, blockerSamples, rot) * searchWorld;
        float z = textureLod(shadowtex1, sp.xy + o * uvPerMetre, 0.0).r;
        float bias = (length(o) * tanTheta * 0.6 + texel * 0.5 + sink) * zPerMetre;
        if (z < sp.z - bias) { blk += z; blkN += 1.0; if ((i & 1) == 0 || leaf.y < 0.5) { leaf += vec2(textureLod(shadowcolor1, sp.xy + o * uvPerMetre, 0.0).g, 1.0); } }
    }
    float penumbra = 0.0;
    if (blkN > 0.0) {
        blk /= blkN;
        info.leafy = leaf.y > 0.0 ? leaf.x / leaf.y : 0.0;
        info.blockerDepth = max(sp.z - blk, 0.0) / zPerMetre;
        // The edge of a shadow widens by the size of the sun in the sky: half a centimetre for each metre between the thing and its shadow. In real sunlight a
        // twig draws a line and a tower a clean cut, and that is what the eye takes for strong light. (Four times as wide, as it was, every noon
        // looked as if a thin cloud lay before the sun.) A little wider than nature, because a block world has no fine twigs to soften it. In the
        // rain and in the storm there is no disc left
        penumbra = info.blockerDepth * mix(0.0066, 0.0200, rainStrength) * SHADOW_SOFTNESS;
    }
    float filterWorld = clamp(penumbra, texel * 0.9, 2.1 + texel);

    // ---- 2. percentage closer filter -----------------------------------------------------------
    vec3 acc = vec3(0.0);
    for (int i = 0; i < filterSamples; i++) {
        vec2 o = vogelDisk(i, filterSamples, rot + 1.3) * filterWorld;
        vec2 uv = sp.xy + o * uvPerMetre;
        float bias = (length(o) * tanTheta * 0.5 + texel * 0.35 + sink) * zPerMetre;
        float v1 = texture(shadowtex1HW, vec3(uv, sp.z - bias));
#ifdef COLORED_SHADOWS
        float v0 = texture(shadowtex0HW, vec3(uv, sp.z - bias));
        if (v0 < v1 - 0.01) {
            vec3 tint = textureLod(shadowcolor0, uv, 0.0).rgb;
            acc += v1 * mix(tint, vec3(1.0), v0);
        } else {
            acc += vec3(v1);
        }
#else
        acc += vec3(v1);
#endif
    }
    info.light = acc / float(filterSamples);

    // ---- 3. is the light coming through water? ---------------------------------------------------
    float z0 = textureLod(shadowtex0, sp.xy, 0.0).r;
    float z1 = textureLod(shadowtex1, sp.xy, 0.0).r;
    if (z0 < z1 - 1e-5 && z0 < sp.z) {
        float flag = textureLod(shadowcolor1, sp.xy, 0.0).r;
        if (flag > 0.5) info.waterDepth = max(sp.z - z0, 0.0) / zPerMetre;
    }
    return info;
}

// A single hardware-filtered tap: for volumetrics and other places that integrate many samples anyway.
// Returns rgb light visibility; a = 1 if the light crossed water.
vec4 sampleShadowSimple(vec3 p) {
    vec3 clip = (shadowProjection * vec4((shadowModelView * vec4(toShadowFrame(p), 1.0)).xyz, 1.0)).xyz;
    if (maxOf(abs(clip.xy)) > 0.98 || abs(clip.z) * SHADOW_Z_SCALE > 0.98) return vec4(1.0, 1.0, 1.0, 0.0);
    vec3 sp = shadowDistort(clip) * 0.5 + 0.5;
    float v1 = texture(shadowtex1HW, sp);
    vec4 r = vec4(v1, v1, v1, 0.0);
#ifdef COLORED_SHADOWS
    float v0 = texture(shadowtex0HW, sp);
    if (v0 < v1 - 0.01) {
        float flag = textureLod(shadowcolor1, sp.xy, 0.0).r;
        if (flag > 0.5) r.a = 1.0;
        else r.rgb = v1 * mix(textureLod(shadowcolor0, sp.xy, 0.0).rgb, vec3(1.0), v0);
    }
#endif
    return r;
}

#endif // STAGE_FRAGMENT && !PROGRAM_SHADOW
#endif // ALV_SHADOWS

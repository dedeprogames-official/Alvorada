#ifndef ALV_SSR
#define ALV_SSR

/*
    Screen space reflections, shared by the water and the wet or polished ground (composite) and by glass
    (gbuffers). Define SSR_SCENE as the picture to look into; that sampler and depthtex1 must be declared.
    Needs common, atmosphere (envSample); with traced.glsl (TRACER) included before it, what is not on the screen is looked for among the blocks.
*/
float edgeFade(vec2 uv) {
    vec2 e = smoothstep(vec2(0.0), vec2(0.07), uv) * smoothstep(vec2(0.0), vec2(0.07), 1.0 - uv);
    return e.x * e.y;
}

// March a view-space ray against depthtex1. Returns the hit uv in xy and the hit confidence in z.
vec3 traceScreen(vec3 P, vec3 R, float dither, int steps) {
    if (steps <= 0) return vec3(0.0);
    float dist = length(P);
    float stepLen = 0.035 * dist + 0.06;
    const float growth = 1.26;
    float t = stepLen * (0.35 + 0.65 * dither);
    float tPrev = 0.0;
    for (int i = 0; i < steps; i++) {
        vec3 p = P + R * t;
        if (p.z > -0.06) break;
        vec3 sp = viewToScreen(p);
        if (sp.x < 0.0 || sp.y < 0.0 || sp.x > 1.0 || sp.y > 1.0) break;
#ifndef FAR_TERRAIN
        if (sp.z >= 1.0) break;
#endif
        float d = sceneDepth1uv(sp.xy);
        float sceneZ = linearDepth(d), rayZ = -p.z;
        if (d >= 0.56 && sceneZ < rayZ) {
            float thick = (t - tPrev) * 1.6 + 0.35 + rayZ * 0.012;
            if (rayZ - sceneZ < thick) {
                // refine between the last two samples
                float lo = tPrev, hi = t;
                vec3 best = sp;
                for (int k = 0; k < ROUNDS(6); k++) {
                    float mid = 0.5 * (lo + hi);
                    vec3 pm = P + R * mid, q = viewToScreen(pm);
                    float dq = sceneDepth1uv(q.xy);
                    if (linearDepth(dq) < -pm.z && dq >= 0.56) { hi = mid; best = q; } else { lo = mid; }
                }
                float dFinal = sceneDepth1uv(best.xy);
                if (dFinal >= SKY_DEPTH) return vec3(0.0);
                // The coarse test above only says "the ray is now behind something". If it passed
                // behind a free-standing thing (a boat, a tree trunk) without touching it, the
                // refined point sits on that thing's silhouette, well in front of where the ray is:
                // that is no reflection, and taking it for one smears the object down the screen.
                float err = abs(linearDepth(dFinal) + (P + R * hi).z);
                float tol = 0.18 + 0.022 * linearDepth(dFinal);
                float conf = 1.0 - smoothstep(tol, tol * 2.0, err);
                return vec3(best.xy, conf * edgeFade(best.xy));
            }
        }
        tPrev = t;
        stepLen *= growth;
        t += stepLen;
    }
    return vec3(0.0);
}

// What a reflected ray sees if nothing on screen stops it: the sky that is actually on screen (through
// the ray's vanishing point, so clouds mirror at full resolution), else the environment map. And where land stands
// in front of that point the ray has met it somewhere, even if nobody could say where: then it sees land. The same
// beyond the left and right edge of the screen: a hillside that runs out of the picture goes on behind its frame.
// (P: where the ray starts. What is nearer than that is something in front of the water, not behind it)
vec3 reflectionMiss(vec3 P, vec3 Rw) {
    vec3 Rv = worldDirToView(Rw), onScreen = vec3(0.0);
    float share = 0.0;                                      // (how much of it the picture itself answers: mostly all, and then nobody has to ask the map)
    if (Rv.z < -1e-4) {
        vec4 c = gbufferProjection * vec4(Rv, 0.0);
        vec2 vp = c.xy / c.w * 0.5 + 0.5 + taaJitterNdc() * 0.5;
        if (vp.y > 0.0 && vp.y < 1.0) {
            vec2 q = vec2(clamp(vp.x, 0.004, 0.996), vp.y);
            float dv = sceneDepth1uv(q);
            if (dv >= SKY_DEPTH) share = edgeFade(vp);
            else if (linearDepth(dv) > -P.z) share = 1.0 - smoothstep(0.10, 0.70, abs(vp.x - q.x));
            if (share > 0.0) onScreen = min(textureLod(SSR_SCENE, q, 0.0).rgb, vec3(24.0));        // keep the solar disc out
            if (share >= 1.0) return onScreen;
        }
    }
    return mix(envSample(normalize(vec3(Rw.x, max(Rw.y, -0.02), Rw.z))), onScreen, share);
}

// How much of what the last reflection showed was lamplight (0..1). By night the eye drains the colour out of everything dim that is not lit by a lamp (final.glsl): a
// mirror has to hand on what it mirrors, or a town full of golden windows lies grey in the water
float gReflLamp = 0.0;

// Reflected radiance for a surface at view position P with world reflection direction Rw.
// around: light of the room it stands in, for rays that leave the screen indoors
vec3 reflectionColor(vec3 P, vec3 Rw, float skyOcc, vec3 around, float dither, int steps) {
    vec3 miss = reflectionMiss(P, Rw) * skyOcc + around * (1.0 - skyOcc);
    gReflLamp = 1.0 - skyOcc;
    vec3 hit = traceScreen(P, worldDirToView(Rw), dither, steps);
#ifdef TRACED_MIRROR
    if (hit.z < 0.98) {
        vec4 blocks = tracedMirror(viewToPlayer(P), Rw);
        miss = mix(miss, blocks.rgb, blocks.a);
        gReflLamp = mix(gReflLamp, gMirrorLamp * (1.0 - gDayFactor), blocks.a);
    }
#endif
    if (hit.z > 0.0) {
        vec4 hc = textureLod(SSR_SCENE, hit.xy, 0.0);
        gReflLamp = mix(gReflLamp, saturate(1.0 - hc.a), hit.z);
        return mix(miss, hc.rgb, hit.z);
    }
    return miss;
}

#endif // ALV_SSR

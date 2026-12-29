#ifndef ALV_FARSHADOW
#define ALV_FARSHADOW

/*
    Shadows of land beyond the reach of the shadow map. Needs common, atmosphere (stateFetch), shadows (shadowDistance)
    and depthtex0.
*/

// The picture itself has to serve: walk from the surface towards the light and look whether something on the screen
// stands in the way. Trees shade each other and hills throw their shadows into the valleys, all the way to the horizon.
// from: where along the way to start looking (blocks)
float farShadow(vec3 viewPos, vec3 Lv, float noise, float from) {
    float z = -viewPos.z;
    float len = max(min(0.60 * z, 280.0), min(from * 2.0, 600.0));
    float bias = 0.35 + 0.0032 * z;
    bool away = Lv.z < -0.15;
    const int N = 22;
    for (int i = 0; i < N; i++) {
        float t = (float(i) + noise) / float(N);
        float s = from + 0.9 + 0.003 * z + len * t * t * (from > 1.0 ? 1.0 : t);
        vec3 p = viewPos + Lv * s;
        if (p.z > -2.0) break;
        vec3 sp = viewToScreen(p);
        if (minOf(min(sp.xy, 1.0 - sp.xy)) < 0.0) break;
        float d = sceneDepth0(ivec2(sp.xy * viewSize()));
        if (d < 0.56 || d >= SKY_DEPTH) continue;
        float there = linearDepth(d);
        float behind = -p.z - there;
        // A thing seen from the front may be thin: what passes well behind it is free. But where the ray runs away from
        // the eye and into a slope that begins here, all that lies behind the surface is the inside of the hill.
        if (behind > bias && (behind < 5.0 + 0.45 * s || (away && there > z - 3.0 - 0.02 * z))) return 0.0;
    }
    return 1.0;
}

// The evening shadow of the mountains. A ridge that hides the sun lays a shadow whose upper edge rises towards it;
// prepare measures the skyline over the sun whenever it is on the screen and remembers how high that edge lies (world
// height above the spot where the eye stood). 1: in the sun .. 0: in the shadow of the land
float ridgeShadow(vec3 playerPos, vec3 L) {
    float edge = stateFetch(STATE_RIDGE).r;
    float flatL = max(length(L.xz), 1e-3);
    float along = dot(playerPos.xz, L.xz) / flatL;
    return smoothstep(-5.0, 5.0, playerPos.y + cameraPosition.y - edge - along * L.y / flatL);
}

// Light at a point that the shadow map calls lit, after asking about the land that the map does not know
float distantShadow(vec3 viewPos, vec3 playerPos, vec3 L, vec3 Lv, float noise) {
#ifdef NO_SKY_WORLD
    return 1.0;
#else
    float flatL = max(length(L.xz), 1e-3);
    float along = dot(playerPos.xz, L.xz) / flatL;
    float R = shadowDistance * 0.92;
    float leave = max(sqrt(max(R * R - dot(playerPos.xz, playerPos.xz) + along * along, 0.0)) - along, 0.0);
    // (by the time the light leaves the map it has climbed above every hill: no doubt left)
    float doubt = 1.0 - smoothstep(28.0, 70.0, leave * L.y / flatL);
    if (doubt <= 0.0) return 1.0;
    vec4 c = gbufferProjection * vec4(Lv, 0.0);
    float inside = 0.0;
    if (c.w > 1e-3) {
        vec2 uv = c.xy / c.w * 0.5 + 0.5;
        inside = smoothstep(0.0, 0.08, minOf(min(uv, 1.0 - uv)));
    }
    float v = inside < 1.0 ? ridgeShadow(playerPos, L) : 1.0;
    if (inside > 0.0) v = mix(v, farShadow(viewPos, Lv, noise, leave), inside);
    return mix(1.0, v, doubt);
#endif
}

#endif // ALV_FARSHADOW

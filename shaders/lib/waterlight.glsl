#ifndef ALV_WATERLIGHT
#define ALV_WATERLIGHT

/*
    Light off the water. A calm surface is a mirror for the sun, and a mirror throws a second beam: up, under the arch of a bridge, against
    the hull of a boat, over the ceiling of a flooded hall, into the crowns along a lake at sunset. The ripples gather it into nets of light
    that never stand still, and that is how one knows, without seeing it, that there is water near.

    For a point above the water the reflected sun stands below the horizon, as deep as the real one stands high. The ray towards it meets the water
    in one place. Is there water (the map of the living water knows its height, ripples.glsl), does the sun reach it (the shadow map), and is the way
    from there free (the map of the blocks)? Then the point is lit from below.

    Needs common, shadows, clouds, water, voxel.
*/
#if defined WATER_LIGHT && defined WATER_RIPPLES && defined VOXEL_LIGHT && !defined NO_SKY_WORLD          // (without the map of the blocks it would shine through every floor)
    #define LIGHT_OFF_WATER
#endif

#ifdef LIGHT_OFF_WATER
uniform sampler2D waterLevelTex;
#ifdef VOXEL_LIGHT
uniform usampler3D voxelTex;
#endif

// height of the water at this place, relative to the eye (-1e4: none that is known)
float waterLevelAt(vec2 xz) {
    if (max(abs(xz.x), abs(xz.y)) > 60.0) return -1e4;
    vec2 v = texelFetch(waterLevelTex, (cameraPositionInt.xz * 8 + ivec2(floor((cameraPositionFract.xz + xz) * 8.0))) & 1023, 0).rg;
    return v.g < 0.5 || abs(float(frameCounter) - v.g) > 600.0 ? -1e4 : v.r - cameraPosition.y;
}

// p: camera-relative, n: normal, L: towards the sun, sun: its light.  -> irradiance
vec3 lightOffWater(vec3 p, vec3 n, vec3 L, vec3 sun) {
    vec3 D = vec3(L.x, -L.y, L.z);
    float nd = dot(n, D);
    if (nd < 0.02 || L.y < 0.03 || dot(p, p) > 70.0 * 70.0) return vec3(0.0);
    const float RISE[5] = float[5](0.7, 2.4, 5.5, 11.0, 20.0);
    float h = -1.0;
    vec3 W = vec3(0.0);
    for (int k = 0; k < 5; k++) {
        vec3 q = p + D * (RISE[k] / L.y);
        float y = waterLevelAt(q.xz);
        if (y < -9e3) continue;
        float up = p.y - y;
        if (up < 0.04 || up > 28.0) continue;
        W = p + D * (up / L.y);
        if (abs(waterLevelAt(W.xz) - y) < 0.3) { h = up; break; }
    }
    if (h < 0.0) return vec3(0.0);
    vec3 lit = sampleShadowSimple(W + vec3(0.0, 0.10, 0.0) + L * 0.12).rgb;
    if (maxOf(lit) < 0.01) return vec3(0.0);
#ifdef VOXEL_LIGHT
    // (nothing solid may stand between the water and here: the light does not go through a floor)
    vec3 way = p + n * 0.35 - W;
    if (dot(way, way) > 60.0 * 60.0) return vec3(0.0);
    int steps = int(clamp(length(way) * 1.3, 2.0, 78.0));                                     // (shorter than a block, or a wall falls between two of them)
    for (int i = 0; i < steps; i++) {
        vec3 c = voxelCoord(W + way * ((float(i) + 0.75) / (float(steps) + 0.5)));
        if (insideVoxels(c) && voxelKind(texelFetch(voxelTex, ivec3(c), 0).r) == VOX_SOLID) return vec3(0.0);
    }
#endif
    // (the net is sharp right above the water and widens into a slow shimmer with the distance; a mirror that is a little rough gives a soft edge)
    float net = waterCaustics(waterCoord(W), gTime, 1.3), sharp = exp(-h * 0.055);
    net = mix(1.0, net * net * 0.9 + 0.1, sharp);
    return sun * lit * (cloudBeam(cloudShadow(W, L)) * fresnelDielectric(max(L.y, 0.03), WATER_IOR) * net * nd * 1.7);
}
#endif

#endif // ALV_WATERLIGHT

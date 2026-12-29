#ifndef ALV_WAVING
#define ALV_WAVING

/*
    Wind animation for foliage, shared by the gbuffers and the shadow pass so shadows follow the leaves.
    One wind for everything that grows: fronts that run across the land one behind the other (windWave), in gusts that come and go
    (windGust), and on top of them the tremble of every single leaf.
    Needs noise.glsl and material.glsl. Vertex stage only.
*/

const vec2 WIND_DIR = vec2(0.946, 0.324);
// Ask with this set to frameTime where everything was a frame ago (for the memory of the picture, composite_taa.glsl)
float gWindBack = 0.0;

// Gusts sweep over the land in wide waves: 0.25 in the lull .. 1.75
float windGust(vec2 xz) {
    vec2 gp = xz * 0.021 - WIND_DIR * (frameTimeCounter - gWindBack) * 0.085;
    float g = noise2(gp) * 0.65 + noise2(gp * 2.7 + 9.3) * 0.35;
    return 0.25 + 1.5 * g * g;
}
float windStorm() { return 1.0 + 1.3 * rainStrength + 1.2 * thunderStrength * rainStrength; }

// The waves of the wind over a meadow. Nobody sees the wind; what one sees is how it lays the grass down: a front runs across the field at the
// pace of a jogger, everything it reaches bows, all together, and swings back up behind it, and seven or eight steps behind comes the next. They
// are what makes a field look alive, and they are only there if neighbours move alike: a blade that sways to a beat of its own is noise.
// xz: absolute position  -> x: how hard the wind presses here and now (0.1 in a lull, 0.6 on average, 1.5 in the crest of a gust), y: sideways, about -1 .. 1
vec2 windWaveAt(vec2 q, float gust, float t) {
    // (no front is a straight line: it bulges, here it is early, there it is late; and it keeps that shape while it travels)
    float late = (noise2(vec2(q.x * 0.050 - t * 0.21, q.y * 0.085) + 31.0) - 0.5) * 7.5 + (noise2(vec2(q.x * 0.16 - t * 0.67, q.y * 0.21) + 7.0) - 0.5) * 2.0;
    float a = q.x * 0.80 - t * 3.40 + late, b = q.x * 1.28 + q.y * 0.46 - t * 4.90 + late * 1.5;
    // it comes quickly and lets go slowly
    float front = 0.5 + 0.5 * sin(a - 0.55 * sin(a));
    float press = 0.28 + 1.05 * front * sqrt(front) + 0.22 * (0.5 + 0.5 * sin(b));
    return vec2(gust * press, sin(a * 0.5 + late) * 0.6 + sin(b + 1.0) * 0.4);
}
vec2 windWave(vec2 xz) { return windWaveAt(vec2(dot(xz, WIND_DIR), dot(xz, vec2(-WIND_DIR.y, WIND_DIR.x))), windGust(xz), frameTimeCounter - gWindBack); }        // (along the wind and across it)
// now, and a frame ago (a gust takes seconds to come: it is the same for both)
vec2 windWave2(vec2 xz, out vec2 before) {
    vec2 q = vec2(dot(xz, WIND_DIR), dot(xz, vec2(-WIND_DIR.y, WIND_DIR.x)));
    float gust = windGust(xz);
    before = windWaveAt(q, gust, frameTimeCounter - frameTime);
    return windWaveAt(q, gust, frameTimeCounter);
}

// worldPos: absolute position of the vertex.  top: is this vertex at the free end of the plant?
vec3 wavingOffset(vec3 worldPos, int mat, bool top, float skyLight) {
    if (!matIsFoliage(mat)) return vec3(0.0);
    float t = (gTime - gWindBack) * (mat == MAT_WATER_PLANT ? 0.6 : 1.0);         // (under water everything takes its time)
    float exposure = saturate(skyLight * 1.4 - 0.2);                 // no wind deep indoors / in caves
    float storm = windStorm(), gust = windGust(worldPos.xz);
    vec2 wave = windWave(worldPos.xz);

    // per-position flutter
    float ph = dot(worldPos, vec3(0.71, 0.37, 0.53));
    float f1 = sin(t * 2.30 + ph * 1.9);
    float f2 = sin(t * 3.70 + ph * 3.1 + 1.7);
    float f3 = sin(t * 1.15 + ph * 0.7 + 0.4);

    float amp = 0.0;
    vec3 off = vec3(0.0);
    if (mat == MAT_LEAVES) {
#ifdef WAVING_LEAVES
        amp = 0.030;
        off = vec3(f1 * WIND_DIR.x + f2 * 0.35, f3 * 0.45, f1 * WIND_DIR.y - f2 * 0.35) * amp * (0.6 + 0.6 * gust);
        // (the branch goes along with the front, its leaves tremble)
        off.xz += WIND_DIR * (wave.x - 0.5) * 0.045;
#endif
    } else {
#ifdef WAVING_PLANTS
        if (mat == MAT_PLANT)            amp = top ? 0.105 : 0.0;
        else if (mat == MAT_PLANT_LOWER) amp = top ? 0.060 : 0.0;
        else if (mat == MAT_PLANT_UPPER) amp = top ? 0.130 : 0.060;
        else if (mat == MAT_VINE)        amp = 0.022;
        // (a swell that runs up the stalk, both ways: pushed one way at every height alike they stood off their root like a stick held sideways)
        else if (mat == MAT_WATER_PLANT) { amp = 0.050; gust = 1.0; storm = 1.0; exposure = 1.0; wave = vec2(0.50 * sin(t * 1.15 + worldPos.y * 0.95 + worldPos.x * 0.31), 0.90 * sin(t * 0.83 + worldPos.y * 1.20 + worldPos.z * 0.27)); }
        else if (mat == MAT_LILY)        { amp = 0.0; }
        else if (mat == MAT_STEM)        amp = top ? 0.022 : 0.012;
        // (they bow with the front that runs through the grass around them, and tremble a little by themselves)
        float tremble = 0.35 + 0.65 * min(gust, 1.2);
        vec2 h = WIND_DIR * (wave.x * 1.55 + f1 * 0.16 * tremble) + vec2(-WIND_DIR.y, WIND_DIR.x) * (wave.y * 0.22 + f2 * 0.14 * tremble);
        off.xz = h * amp;
        // keep the blade length: tips dip as they lean
        off.y = -dot(off.xz, off.xz) * 1.8;
#endif
    }
    return off * exposure * storm * WAVING_STRENGTH;
}

#ifdef ROUND_CROWNS
// No two blocks of a crown are alike: every corner is moved a little, the same way for all the blocks that meet there. (That is all that can be done without a
// map of what is around: with one, see softCorner in shape.glsl.)  p: the corner, relative to the eye
vec3 crownWhim(vec3 p) {
    return (hash33(vec3((ivec3(floor(p + cameraPositionFract + 0.5)) + cameraPositionInt) & 1023)) - 0.5) * vec3(0.46, 0.38, 0.46);
}
#endif

#endif // ALV_WAVING

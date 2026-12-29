#ifndef ALV_RAINBOW
#define ALV_RAINBOW

/*
    The rainbow.

    It is no thing that stands somewhere, but it is not in front of everything either: it is light that comes back out of a curtain of rain, and the curtain hangs a
    kilometre and more away, on the side opposite the sun, where the shower is that has just passed. Whatever stands nearer than the rain - a house, a wood, the hills -
    stands in front of it. Where the curtain has a gap the bow has one too, so it is seldom whole: a foot that glows over the land, a piece of the arc, once in a while
    all of it. And it goes with the rain, in two or three minutes.

    The colours are computed (tools/gen_rainbow.py): sunlight in drops of half a millimetre after Airy, spread by the width of the sun. Red outside at 42.5 degrees, violet
    at 40.5, then a brighter sky within, because the light of all the other rays comes back there. Between the bow and the second one no light comes back at all: the
    sky is darker there than anywhere else (Alexander's band). The second bow has its colours the other way round, it is wider and much fainter, and shows only
    when the first is at its best.
*/
const vec3 BOW[41] = vec3[41](       // 36 .. 44 degrees from the point opposite the sun
    vec3(0.111, 0.137, 0.197), vec3(0.112, 0.139, 0.202), vec3(0.113, 0.141, 0.206), vec3(0.114, 0.144, 0.210), vec3(0.117, 0.147, 0.214), vec3(0.119, 0.150, 0.218),
    vec3(0.122, 0.152, 0.224), vec3(0.125, 0.153, 0.229), vec3(0.128, 0.156, 0.236), vec3(0.131, 0.160, 0.243), vec3(0.135, 0.164, 0.251), vec3(0.138, 0.168, 0.259),
    vec3(0.142, 0.173, 0.268), vec3(0.145, 0.180, 0.278), vec3(0.150, 0.185, 0.289), vec3(0.153, 0.192, 0.302), vec3(0.159, 0.198, 0.318), vec3(0.164, 0.206, 0.335),
    vec3(0.164, 0.214, 0.356), vec3(0.183, 0.222, 0.380), vec3(0.183, 0.236, 0.411), vec3(0.192, 0.243, 0.453), vec3(0.200, 0.259, 0.492), vec3(0.215, 0.276, 0.595),
    vec3(0.261, 0.278, 0.829), vec3(0.291, 0.284, 0.999), vec3(0.180, 0.384, 0.845), vec3(0.000, 0.656, 0.460), vec3(0.168, 0.857, 0.117), vec3(0.726, 0.752, 0.000),
    vec3(0.969, 0.432, 0.000), vec3(0.695, 0.162, 0.000), vec3(0.329, 0.043, 0.000), vec3(0.115, 0.008, 0.000), vec3(0.032, 0.001, 0.000), vec3(0.008, 0.000, 0.000),
    vec3(0.002, 0.000, 0.000), vec3(0.000, 0.000, 0.000), vec3(0.000, 0.000, 0.000), vec3(0.000, 0.000, 0.000), vec3(0.000, 0.000, 0.000));
const vec3 BOW2[21] = vec3[21](      // 49 .. 57 degrees
    vec3(0.001, 0.000, 0.000), vec3(0.004, 0.000, 0.000), vec3(0.019, 0.001, 0.000), vec3(0.076, 0.006, 0.000), vec3(0.228, 0.035, 0.000), vec3(0.426, 0.138, 0.000),
    vec3(0.376, 0.321, 0.000), vec3(0.025, 0.392, 0.033), vec3(0.000, 0.270, 0.219), vec3(0.110, 0.132, 0.402), vec3(0.125, 0.115, 0.429), vec3(0.096, 0.118, 0.290),
    vec3(0.083, 0.113, 0.211), vec3(0.084, 0.103, 0.197), vec3(0.081, 0.098, 0.175), vec3(0.063, 0.095, 0.159), vec3(0.075, 0.093, 0.148), vec3(0.085, 0.077, 0.140),
    vec3(0.039, 0.087, 0.129), vec3(0.084, 0.080, 0.125), vec3(0.052, 0.074, 0.118));
const float BOW_FAR = 1500.0;        // how far off the curtain hangs (blocks)

float rainbowAmount() {
#ifdef RAINBOW
    return bowFade * (1.0 - smoothstep(0.10, 0.85, rainStrength)) * gSunVis * (1.0 - smoothstep(0.44, 0.68, gSunDir.y)) * RAINBOW_BRIGHTNESS;
#else
    return 0.0;
#endif
}
vec3 bowAt(float a) {
    float t = clamp((a - 36.0) * 5.0, 0.0, 39.999), u = clamp((a - 49.0) * 2.5, 0.0, 19.999);
    int i = int(t), j = int(u);
    vec3 one = mix(BOW[i], BOW[i + 1], t - float(i)) * (a < 36.0 ? 0.35 + 0.65 * smoothstep(4.0, 36.0, a) : (a > 44.0 ? 0.0 : 1.0));
    vec3 two = a > 49.0 ? mix(BOW2[j], BOW2[j + 1], u - float(j)) * (1.0 - smoothstep(54.5, 59.0, a)) : vec3(0.0);
    // (the second one: some days, and then as a breath)
    return one + two * 0.30 * smoothstep(0.50, 0.85, hash11(float(worldDay % 64) * 3.11 + 9.0));
}
// What the curtain adds to a view of 'color' in the direction rd that ends after dist blocks. sunC: the light of the sun
vec3 throughRainbow(vec3 color, vec3 rd, float dist, vec3 sunC) {
    float amount = rainbowAmount() * smoothstep(0.55 * BOW_FAR, 1.4 * BOW_FAR, dist);
    if (amount <= 0.003) return color;
    float a = degrees(acos(clamp(dot(rd, -gSunDir), -1.0, 1.0)));
    if (a > 60.0) return color;
    // where in the curtain the ray goes through: cells of rain that drift with the wind, other ones every day
    vec2 way = rd.xz / max(length(rd.xz), 0.05), at = cameraPosition.xz + way * BOW_FAR;
    float up = rd.y / max(length(rd.xz), 0.05) * BOW_FAR, day = float(worldDay % 64) * 5.37;
    float rain = noise2(at / 780.0 + vec2(day, gTime * 0.006)) * 0.66 + noise2(at / 290.0 + vec2(gTime * 0.013, day)) * 0.34;
    rain = mix(0.20, 1.0, smoothstep(0.32, 0.62, rain)) * mix(0.62, 1.0, hash11(day + 3.0));
    // (it comes out of the cloud above and is densest near the ground, where the drops of the whole shower are: the feet are the brightest)
    rain *= mix(1.0, 0.42, smoothstep(0.35, 1.25, up / max(CLOUD_ALTITUDE + 60.0 - cameraPosition.y, 80.0))) * smoothstep(-0.05, 0.02, rd.y);
    float k = amount * rain;
    // (the shower itself: a slate grey that makes the colours burn)
    color *= mix(vec3(1.0), vec3(0.74, 0.79, 0.86), 0.80 * k * (1.0 - smoothstep(36.0, 60.0, a)));
    vec3 bow = bowAt(a);
    bow = max(mix(vec3(luminance(bow)), bow, 1.18), 0.0);
    return color + bow * sunC * (1.10 * k);
}

#endif // ALV_RAINBOW

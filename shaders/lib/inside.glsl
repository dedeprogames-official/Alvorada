#ifndef ALV_INSIDE
#define ALV_INSIDE

/*
    What is seen with the head inside of something: powder snow, lava.

    The head in powder snow.

    Snow sends nearly all light on and swallows a little of the red. From within one sees no walls and no world: a soft white that is brighter above, with the loose grains of the
    drift a hand or two before the eye, each at its own distance, so that they slide past each other when one moves. What is closer than a step shows through it, pale and blue.
    At the edges frost grows, the longer one stays. (The game paints a fog of its own for this, and a shader pack does not get it: until now one looked through the snow at every
    block around.) Needs common.glsl and noise.glsl.
*/

uniform float frost;          // how long one has been in it, 0..1, eased (shaders.properties)

// grains as a field in space: two slices of flat noise, the third direction slides them past each other
float powderGrain(vec3 p) {
    return noise2(p.xz + p.y * vec2(0.71, -0.53)) * 0.6 + noise2(p.zy * 2.3 + p.x * vec2(-0.47, 0.82) + 17.0) * 0.4;
}

// The light that reaches the eye inside the drift, as it stands on the finished picture (linear, 0..1)
vec3 powderLight(vec3 rd) {
    float sky = float(eyeBrightnessSmooth.y) / 240.0, lamp = float(eyeBrightnessSmooth.x) / 240.0;
    vec3 day = mix(vec3(0.66, 0.74, 0.86), vec3(0.82, 0.70, 0.62), gGolden);
    vec3 c = mix(vec3(0.030, 0.045, 0.085), day, gDayFactor) * sky * sqrt(sky) * (1.0 - 0.35 * rainStrength)
           + vec3(0.62, 0.40, 0.20) * lamp * lamp;
    // (brighter above, where the light comes in, bluer below, where it has been through more snow; a soft glow where the sun stands)
    c *= (0.70 + 0.42 * smoothstep(-0.8, 0.9, rd.y)) * mix(vec3(0.82, 0.92, 1.08), vec3(1.0), smoothstep(-0.3, 0.8, rd.y));
    c += vec3(0.09, 0.08, 0.07) * pow4(saturate(dot(rd, gSunDir))) * sky * gDayFactor;
    return max(c, vec3(0.004, 0.005, 0.008));
}

// color: what would be seen, dist: blocks to it, hand: it is the own hand
vec3 powderSnow(vec3 color, vec3 rd, float dist, bool hand, vec2 uv) {
    vec3 light = powderLight(rd);
    vec3 eye = fract(cameraPosition / 64.0) * 64.0;               // (small numbers: the grain stays sharp far from the middle of the world)
    // the drift before the eye: three layers, the far one first
    vec3 col = light;
    const vec3 reach = vec3(1.30, 0.62, 0.26), fine = vec3(3.6, 7.0, 15.0), deep = vec3(0.16, 0.20, 0.15);
    for (int i = 0; i < 3; i++) {
        float n = powderGrain((eye + rd * reach[i]) * fine[i] + vec3(0.0, float(i) * 7.3, 0.0));
        float lump = smoothstep(0.46, 0.80, n), pit = 1.0 - smoothstep(0.18, 0.46, n);
        col *= 1.0 + deep[i] * (0.75 * lump - 0.85 * pit);
    }
    // grains that catch the light, pinpoints that come and go as the eye moves
    vec3 g = (eye + rd * 0.34) * 150.0;
    float glint = smoothstep(0.86, 0.93, noise2(g.xz + g.y * vec2(1.37, 0.91))) * smoothstep(0.70, 0.90, noise2(g.zy * 0.7 + gTime * 0.9 + g.x));
    col += light * glint * 0.42;
    // what is close shows through, pale and blue
    float through = hand ? 0.62 : exp(-max(dist, 0.0) * 2.6);
    col = mix(col, color * vec3(0.74, 0.86, 1.04) + light * 0.22, through * 0.85);
    // frost on the lashes: a crust of grains that creeps in from the rim, in clumps, with needles of light in it (drawn as long streaks it looked like water running)
    if (frost > 0.003) {
        vec2 q = (uv - 0.5) * vec2(aspectRatio, 1.0);
        float r = length(q / vec2(aspectRatio, 1.0) * 2.0);
        float clump = noise2(q * 11.0 + 5.0) * 0.6 + noise2(q * 27.0 + 19.0) * 0.4;
        float ice = smoothstep(0.0, 0.42, r - (1.38 - 0.60 * frost) + 0.62 * (clump - 0.5));
        if (ice > 0.0) {
            vec2 g = q * 190.0 + (noise2v(q * 60.0) - 0.5) * 3.0;
            float grain = noise2(g), spark = smoothstep(0.80, 0.95, noise2(g * 0.47 + 31.0)) * smoothstep(0.55, 0.85, noise2(q * 40.0 + gTime * 0.2));
            vec3 crust = light * (0.98 + 0.30 * smoothstep(0.35, 0.75, clump) + 0.22 * (grain - 0.5) + 0.45 * spark) * vec3(0.93, 0.97, 1.05);
            col = mix(col, crust, saturate(ice * (0.55 + 0.45 * smoothstep(0.30, 0.70, grain))) * (0.55 + 0.40 * frost));
        }
    }
    return col;
}

// The head under the melt. A step far and no further: a glow from all sides, brighter in the veins where the hot rock wells up, darker where a crust turns over, all of it slowly rising. What is
// close stands black in it. (The game's own red fog is not handed to a shader pack either: one looked through the lava as through air)
vec3 lavaInside(vec3 color, vec3 rd, float dist, bool hand, vec2 uv) {
    vec3 eye = fract(cameraPosition / 64.0) * 64.0, rise = vec3(0.0, -gTime * 0.33, 0.0);
    float a = powderGrain((eye + rd * 0.9) * 1.6 + rise), b = powderGrain((eye + rd * 0.45) * 3.7 + rise * 2.2 + 31.0);
    float vein = 1.0 - abs(a * 0.65 + b * 0.35 - 0.5) * 2.0;
    vec3 col = mix(vec3(0.22, 0.028, 0.004), vec3(0.92, 0.27, 0.022), smoothstep(0.30, 0.72, a * 0.55 + b * 0.45));
    col += vec3(0.75, 0.46, 0.08) * smoothstep(0.82, 0.99, vein) * smoothstep(0.35, 0.65, b);
    col *= 0.82 + 0.30 * smoothstep(-0.7, 0.9, rd.y) + 0.05 * sin(gTime * 2.3 + a * 6.0);
    float through = hand ? 0.40 : exp(-max(dist, 0.0) * 3.2);
    col = mix(col, color * vec3(0.55, 0.14, 0.04), through * 0.82);
    // (the lids close against the heat: dark from the rim inwards)
    float edge = length((uv - 0.5) * vec2(1.9, 2.1));
    return col * (1.0 - 0.55 * smoothstep(0.55, 1.35, edge));
}

#endif

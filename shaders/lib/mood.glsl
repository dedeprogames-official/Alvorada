#ifndef ALV_MOOD
#define ALV_MOOD
/*
    Mood : the feeling of the whole picture in one click.
    Each mood is a short row of factors and nothing else. They multiply what the single options say, so everything can still be tuned on top of it, and Natural leaves all as it is.
    Weather, place and hour keep their say: a mood is what a colourist does with a film, not another world.
*/
#if MOOD == 1
// Golden: the last warm hour of the day. The light is honey, it stands in the air, the shade stays clean
const float M_LIGHT = 0.02, M_COLOR = 1.08, M_CONTRAST = 0.04, M_WARM = 0.80, M_GLOW = 1.60, M_LIFT = 1.0, M_CORNER = 0.10, M_GRAIN = 0.0, M_FRINGE = 0.0;
const float M_HAZE = 1.40, M_MIST = 1.40, M_AIR = 1.60, M_RAYS = 1.80, M_DUST = 1.80, M_OPEN = 0.0;
const vec3  M_DARKS = vec3(1.05, 0.98, 1.00), M_LIGHTS = vec3(1.13, 1.00, 0.74);
#elif MOOD == 2
// Crystal: the morning after a cold front. One sees to the end of the world, and every colour is washed
const float M_LIGHT = 0.04, M_COLOR = 1.20, M_CONTRAST = 0.09, M_WARM = -0.30, M_GLOW = 0.40, M_LIFT = 0.90, M_CORNER = -0.15, M_GRAIN = 0.0, M_FRINGE = 0.0;
const float M_HAZE = 0.18, M_MIST = 0.15, M_AIR = 0.35, M_RAYS = 0.80, M_DUST = 0.60, M_OPEN = 0.0;
const vec3  M_DARKS = vec3(0.95, 1.00, 1.08), M_LIGHTS = vec3(0.99, 1.00, 1.03);
#elif MOOD == 3
// Misty: damp air, soft light, hills one behind the other
const float M_LIGHT = 0.05, M_COLOR = 0.84, M_CONTRAST = -0.05, M_WARM = -0.10, M_GLOW = 1.60, M_LIFT = 1.2, M_CORNER = 0.03, M_GRAIN = 0.0, M_FRINGE = 0.0;
const float M_HAZE = 3.20, M_MIST = 2.20, M_AIR = 1.90, M_RAYS = 1.50, M_DUST = 1.30, M_OPEN = 0.004;
const vec3  M_DARKS = vec3(0.97, 1.00, 1.04), M_LIGHTS = vec3(0.99, 1.00, 1.00);
#elif MOOD == 4
// Dreamy: everything bright flows a little over its edges, and there is no real black
const float M_LIGHT = 0.12, M_COLOR = 1.04, M_CONTRAST = -0.13, M_WARM = 0.06, M_GLOW = 3.80, M_LIFT = 1.7, M_CORNER = -0.08, M_GRAIN = 0.0, M_FRINGE = 0.0;
const float M_HAZE = 1.30, M_MIST = 1.50, M_AIR = 1.30, M_RAYS = 1.40, M_DUST = 1.60, M_OPEN = 0.016;
const vec3  M_DARKS = vec3(1.10, 0.94, 1.16), M_LIGHTS = vec3(1.06, 0.98, 0.98);
#elif MOOD == 5
// Dramatic: little light, and all of it counts
const float M_LIGHT = -0.40, M_COLOR = 0.88, M_CONTRAST = 0.22, M_WARM = -0.05, M_GLOW = 1.30, M_LIFT = 0.25, M_CORNER = 0.30, M_GRAIN = 0.0, M_FRINGE = 0.0;
const float M_HAZE = 1.20, M_MIST = 1.20, M_AIR = 1.30, M_RAYS = 2.20, M_DUST = 1.60, M_OPEN = 0.0;
const vec3  M_DARKS = vec3(0.84, 1.00, 1.20), M_LIGHTS = vec3(1.11, 1.00, 0.84);
#elif MOOD == 6
// Old film: a print that has lain in a drawer for forty years. Cream for white, green-blue for black, grain
const float M_LIGHT = 0.04, M_COLOR = 0.62, M_CONTRAST = -0.04, M_WARM = 0.24, M_GLOW = 1.70, M_LIFT = 1.0, M_CORNER = 0.32, M_GRAIN = 1.6, M_FRINGE = 0.60;
const float M_HAZE = 1.10, M_MIST = 1.00, M_AIR = 1.10, M_RAYS = 1.20, M_DUST = 1.30, M_OPEN = 0.022;
const vec3  M_DARKS = vec3(0.90, 1.03, 1.05), M_LIGHTS = vec3(1.12, 1.00, 0.74);
#else
const float M_LIGHT = 0.0, M_COLOR = 1.0, M_CONTRAST = 0.0, M_WARM = 0.0, M_GLOW = 1.0, M_LIFT = 1.0, M_CORNER = 0.0, M_GRAIN = 0.0, M_FRINGE = 0.0;
const float M_HAZE = 1.0, M_MIST = 1.0, M_AIR = 1.0, M_RAYS = 1.0, M_DUST = 1.0, M_OPEN = 0.0;
const vec3  M_DARKS = vec3(1.0), M_LIGHTS = vec3(1.0);
#endif

// Darks and lights each lean to a colour of their own (at the brightness they had), and the deepest black may be a little open. On the finished picture, still in light
vec3 moodTone(vec3 c) {
#if MOOD == 0
    return c;
#else
    const vec3 Y = vec3(0.2126, 0.7152, 0.0722);
    float l = dot(c, Y);
    vec3 lean = mix(M_DARKS / dot(M_DARKS, Y), M_LIGHTS / dot(M_LIGHTS, Y), smoothstep(0.10, 0.80, sqrt(max(l, 0.0))));
    return mix(c * lean, M_DARKS, M_OPEN);
#endif
}

#endif // ALV_MOOD

#ifndef ALV_TONEMAP
#define ALV_TONEMAP

/*
    Display transform.

    Film does not see light linearly, it sees it in stops. So the scene is first encoded as exposure
    (log2) over a fixed window around middle grey - 9 stops down, 4.8 up - and a sigmoid is laid over
    that window: a straight middle section (the contrast of the picture), a toe that keeps the shadows
    from turning to ink, and a long shoulder that lets the sun, the clouds and white sand roll off
    softly instead of clipping.

    The curve works per channel, which is what makes very bright, very saturated light bleach towards
    white the way it does on film. To keep that from twisting hues on the way (blue sky going purple,
    orange going yellow too early) the colours are pulled a little towards grey before the curve and
    pushed back out after it.
*/
const float TM_MIN_EV   = -9.0;
const float TM_MAX_EV   = 4.8;
const float TM_PIVOT_X  = 0.652174;     // where middle grey sits in the window: 9 / 13.8
const float TM_PIVOT_Y  = 0.4587;       // 0.18 ^ (1 / 2.2): middle grey stays middle grey
const float TM_SLOPE    = 2.2;
const float TM_TOE_POW  = 1.5;
const float TM_TOE_SCL  = 0.523910;     // makes the toe land exactly on 0
const float TM_SHO_POW  = 2.40;
const float TM_SHO_SCL  = 0.687020;     // makes the shoulder land exactly on 1
const float TM_INSET    = 0.86;
const float TM_LOOK_SAT = 1.08;         // colour back after the curve, and a little more: daylight on a summer field is vivid

vec3 alvSigmoid(vec3 t) {
    vec3 d = TM_SLOPE * (t - TM_PIVOT_X);
    vec3 up = d / pow(1.0 + pow(max(d, vec3(0.0)) / TM_SHO_SCL, vec3(TM_SHO_POW)), vec3(1.0 / TM_SHO_POW));
    vec3 dn = d / pow(1.0 + pow(max(-d, vec3(0.0)) / TM_TOE_SCL, vec3(TM_TOE_POW)), vec3(1.0 / TM_TOE_POW));
    return saturate(TM_PIVOT_Y + mix(dn, up, step(0.0, d)));
}

// How much of its colour bright light keeps. On film a wheat field in the sun, a lamp or the sky beside the sun bleach
// towards white, channel by channel; the eye sees them golden, orange, blue. Part of the way back to the eye
const float TM_KEEP_HUE = 0.55;

// low: 1 with a low sun. Then all of the way back: a sunset that bleaches is a white hole in a golden sky
vec3 tonemapAlvorada(vec3 c, float low) {
    c = max(c, vec3(0.0));
    float l = luminance(c);
    vec3 ci = mix(vec3(l), c, TM_INSET);
    vec3 t = saturate((log2(max(ci, vec3(1e-8)) / 0.18) - TM_MIN_EV) / (TM_MAX_EV - TM_MIN_EV));
    vec3 y = alvSigmoid(t);
    y = max(mix(vec3(luminance(y)), y, TM_LOOK_SAT / TM_INSET), vec3(0.0));
    vec3 film = pow(y, vec3(2.2));
    // the brightness of the same curve, with the proportions of the light kept (and pushed into the screen's gamut
    // towards white only as far as needed)
    float tl = saturate((log2(max(l, 1e-8) / 0.18) - TM_MIN_EV) / (TM_MAX_EV - TM_MIN_EV));
    float Y = pow(alvSigmoid(vec3(tl)).x, 2.2);
    vec3 keep = c * (Y / max(l, 1e-8));
    float mx = max(keep.r, max(keep.g, keep.b));
    // (long before the gamut ends it begins to give way: stopped short at the rim, every glow had an edge, like a disc cut out of paper)
    const float KNEE = 0.62;
    if (mx > KNEE) {
        float to = max(KNEE + (1.0 - KNEE) * (1.0 - exp(-(mx - KNEE) / (1.0 - KNEE))), Y);
        keep = mix(vec3(Y), keep, (to - Y) / max(mx - Y, 1e-5));
    }
    return mix(film, max(keep, vec3(0.0)), mix(TM_KEEP_HUE, 1.0, low) * smoothstep(0.04, 0.55, Y));
}

// Reinhard on luminance, used to weight samples in temporal filters
vec3 tmRange(vec3 c)    { return c / (1.0 + luminance(c)); }
vec3 tmRangeInv(vec3 c) { return c / max(1.0 - luminance(c), 1e-4); }

vec3 applySaturation(vec3 c, float s) {
    float l = luminance(c);
    return max(mix(vec3(l), c, s), vec3(0.0));
}
// Colour for what has little of it: grey-green hills and pale stone come alive, a poppy stays as it is
vec3 applyVibrance(vec3 c, float v) {
    float mx = max(c.r, max(c.g, c.b)), mn = min(c.r, min(c.g, c.b)), s = (mx - mn) / max(mx, 1e-5);
    return applySaturation(c, 1.0 + v * (1.0 - s) * smoothstep(0.02, 0.16, s));
}
// The Hunt effect: a colour looks more colourful the brighter the light it is seen in. A clear sky out of doors shines with
// thousands of nits and looks a deep blue; the same chromaticity on a screen of a few hundred looks pale. Film and every phone
// camera make up for it (the deep blue sky of any holiday photo), and so does this, on the blues and azures of a bright day,
// a little darker as they grow deeper. The greens of grass and leaves and the warm colours of sunlit things already look as
// they do out of doors: they are left alone, and so is violet.
vec3 applyDaylightBlue(vec3 c, float amount) {
    float mx = max(c.r, max(c.g, c.b));
    float mn = min(c.r, min(c.g, c.b));
    float ch = mx - mn;
    if (amount <= 0.0 || ch < 1e-5 || c.b < mx) return c;          // (blue has to be the strongest channel)
    float toBlue = saturate((c.b - c.g) / ch);                      // 0 cyan .. 1 blue
    float w = smoothstep(0.0, 0.25, toBlue) * (1.0 - smoothstep(0.0, 0.15, (c.r - c.g) / ch));
    // (it grows in with the colour itself. A grey that is a hair blue is a grey: treated as blue it was darkened as well, and where
    // the sky pales towards the sun a disc stood out along the line between a hair blue and a hair warm)
    w *= smoothstep(0.04, 0.34, ch / max(mx, 1e-5));
    float l = luminance(c);
    vec3 s = max(mix(vec3(l), c, 1.0 + amount * w), vec3(0.0));
    return s * (1.0 - 0.12 * amount * w);
}
// The shade of a clear day is blue, but whoever stands in it does not see blue stones: the eye takes the light it stands in for white, most of the way. A camera set
// to daylight shows them navy. (only what is a little blue and rather dark. A blue door stays a blue door)
vec3 applyShadeSense(vec3 c, float amount) {
    float mx = max(c.r, max(c.g, c.b)), mn = min(c.r, min(c.g, c.b)), ch = mx - mn;
    if (amount <= 0.0 || ch < 1e-5 || c.b < mx) return c;
    float l = luminance(c), s = ch / max(mx, 1e-5);
    float w = smoothstep(0.02, 0.22, s) * (1.0 - smoothstep(0.62, 0.90, s)) * (1.0 - smoothstep(0.22, 0.62, l)) * saturate((c.b - c.g) / ch * 3.0);
    return mix(vec3(l), c, 1.0 - amount * w);
}
// What glows by its own heat grows yellow as it grows bright, and only then white: red embers, orange flames, a yellow melt. (Film bleaches it channel by channel, and a sea of
// lava turned the colour of salmon.) Only fire: red over green over next to no blue. The brightness stays as it was
vec3 applyHeat(vec3 c, float amount) {
    float r = max(c.r, 1e-6), g = c.g / r, l = luminance(c);
    float w = amount * (1.0 - smoothstep(0.10, 0.42, c.b / r)) * smoothstep(0.02, 0.10, g) * (1.0 - smoothstep(0.55, 0.85, g));
    if (w <= 0.0) return c;
    // (orange for a long way, yellow only near the top: a sea that is yellow all over is honey)
    float heat = smoothstep(-2.0, 3.4, log2(max(l, 1e-6) / 0.18));
    vec3 hot = vec3(1.0, mix(g, 0.62, heat * heat), c.b / r * mix(1.0, 0.35, heat));
    hot *= l / max(luminance(hot), 1e-6);
    return mix(c, hot, w);
}
// Contrast around display mid grey, in log space, on the brightness alone: the colours keep their proportions. (A power per
// channel would also turn the yellow-green of a sunny meadow into a bluish green, and every sunlit thing a little colder)
vec3 applyContrastLuma(vec3 c, float k) {
    float l = max(luminance(c), 1e-7);
    return max(c, vec3(0.0)) * pow(l / 0.18, k - 1.0);
}
// +1 warm .. -1 cool
vec3 applyWhiteBalance(vec3 c, float t) {
    vec3 warm = vec3(1.08, 1.0, 0.90);
    vec3 cool = vec3(0.92, 1.0, 1.10);
    return c * mix(vec3(1.0), t > 0.0 ? warm : cool, abs(t));
}

#endif // ALV_TONEMAP

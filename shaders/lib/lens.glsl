#ifndef ALV_LENS
#define ALV_LENS

/*
    Water on the glass in front of the eye.

    Coming up: in the first picture the whole pane is under a sheet of water and everything behind it swims. It runs off within a second and a half, fast at first and then
    slower and slower, the way every film of water drains: a place in it that hangs s below the upper edge after t seconds runs at s / t. So nothing in it moves at one speed, all of it is drawn out
    lengthwise, the top is clear first, dry tongues open between wet lanes, and the lanes grow thin and tear. When the sheet has gone a few beads are left. They sit still, one or
    the other slips once, and after some seconds they have dried. (Before, there were drops all over it that crept down one by one, like rain on a window)

    Going down: the air that is pulled along, and the first second is bubbles, large ones first, all of them upwards.

    The thickness of the water is a height, and its slope bends the view. Everything is a function of the place and of the seconds since the eye crossed the surface
    (STATE_LENS, kept by prepare.glsl), so it looks the same at thirty frames a second and at two hundred. Lengths are in heights of the picture.
*/

float lensNoise3(vec2 x) { return 0.571 * noise2(x) + 0.286 * noise2(x * 2.03 + vec2(17.1, 41.7)) + 0.143 * noise2(x * 4.12 + vec2(5.3, 9.1)); }
float lensNoise2(vec2 x) { return 0.667 * noise2(x) + 0.333 * noise2(x * 2.03 + vec2(17.1, 41.7)); }

// How high the water stands at q (x: 0 .. aspect, y: 0 at the bottom .. 1 at the top), t seconds after the eye came out. run: how fast its front goes down (heights per second).
// thick: how much of the full sheet is left here, wet: is there any
float lensWater(vec2 q, float t, float run, out float thick, out float wet) {
    float s = 1.0 - q.y, since = t + 0.12, pace = s / since, p = min(pace, run);
    float film = sqrt(saturate(pace / run));                                                     // (thin at the top, whole below the front)
    float bend = lensNoise2(vec2(q.x * 2.2 + 11.0, p * 1.1 + 3.0)) - 0.5;
    float lane = lensNoise3(vec2(q.x * 8.5 + 3.0 * bend + 5.0, p * 1.7 + 2.0 * bend + 2.0));      // (tied to the pace: it is drawn out and carried down by itself)
    float bar = 0.64 - 0.80 * smoothstep(0.04 * run, 1.05 * run, pace) + 0.26 * smoothstep(0.5, 2.7, t);
    float u = saturate((lane - bar) / 0.60), full = smoothstep(0.75 * run, 1.10 * run, pace);
    thick = mix(sqrt(1.0 - sqr(1.0 - u)), 1.0, full) * (0.30 + 0.70 * film);
    wet = smoothstep(0.02, 0.30, thick);
    // the waves on it: drawn out in the lanes, sliding as a whole where it is still thick, and a few big ones that rush off with the first of it
    float wave = mix(lensNoise3(vec2(q.x * 7.0, p * 2.4 - 0.5 * t)), lensNoise3(vec2(q.x * 7.0 + 7.0, (s - 0.8 * run * since) * 4.8 / run)), smoothstep(0.7 * run, run, pace)) - 0.5;
    float gone = 0.875 * (1.0 - exp(-t / 0.70));
    float rush = (lensNoise3(vec2(q.x * 2.2 + 3.0, (s - gone) * 1.8)) - 0.5 + 0.5 * (lensNoise2(vec2(q.x * 6.0 + 9.0, (s - 1.1 * gone) * 4.5)) - 0.5)) * 0.150 * exp(-t / 0.70) * smoothstep(0.0, 0.3, film);
    return 0.060 * thick + wet * 0.100 * (0.35 + 0.65 * film * film) * wave + rush;
}
// What stays behind: beads, small balls of glass that show the world upside down. Not before the sheet has left the place, not more than a dozen or so at a time.
// xy: where to look instead, z: how much of the pixel is bead, w: how close to its rim. up: the rim looks to the sky (> 0) or to the ground
vec4 lensBead(vec2 q, float t, float run, float amount, int layer, out float up) {
    vec2 cell = layer == 0 ? vec2(0.21, 0.36) : vec2(0.085, 0.14), sizes = layer == 0 ? vec2(0.016, 0.034) : vec2(0.005, 0.013);
    vec2 p = vec2(q.x, 1.0 - q.y), id = floor(p / cell);
    vec3 a = hash33(vec3(id, 40.0 + 30.0 * float(layer))), b = hash33(vec3(id, 41.0 + 30.0 * float(layer))), c = hash33(vec3(id, 42.0 + 30.0 * float(layer)));
    up = 0.0;
    if (a.x > (layer == 0 ? 0.22 : 0.15) * amount) return vec4(0.0);
    float size = mix(sizes.x, sizes.y, a.y * a.y), top = id.y * cell.y + 1.05 * size, low = (id.y + 1.0) * cell.y - 1.05 * size, y0 = mix(top, low, 0.55 * b.x);
    float born = y0 / (0.5 * run) + 0.4 + 1.4 * b.y, life = (1.6 + 2.6 * b.z) * mix(0.7, 1.3, a.y), slips = born + 0.6 + 1.8 * c.x;
    float u = smoothstep(slips, slips + 0.30, t), way = c.y < 0.45 ? (low - y0) * mix(0.3, 1.0, c.z) : 0.0;          // (it sits or it runs, it never creeps)
    float rad = size * smoothstep(born, born + 0.35, t) * (1.0 - smoothstep(born + life - 1.2, born + life, t)) * (1.0 - 0.15 * u);
    if (rad < 0.0025) return vec4(0.0);
    vec2 d = p - vec2(id.x * cell.x + 1.05 * size + (cell.x - 2.1 * size) * a.z, y0 + way * u);
    // (none of them is a circle: heavier below, and drawn out while it runs)
    d.x *= 1.0 + 0.16 * (b.x - 0.5) + 0.22 * clamp(-d.y / rad, -1.0, 1.0);
    d.y /= 1.12 + 2.2 * u * (1.0 - u);
    float r = length(d) / rad;
    if (r >= 1.0) return vec4(0.0);
    vec2 dir = d / max(length(d), 1e-5), look = -d - dir * rad * 3.3 * r * (0.45 + 0.55 * r * r);
    up = -dir.y * r * r;
    return vec4(look.x, -look.y, 1.0 - smoothstep(0.88, 1.0, r), smoothstep(0.68, 1.0, r));
}

// Going in. What a camera sees that is dropped into a lake: for a moment nothing but light, for it is wrapped in air, millions of bubbles far too small and far too close to be seen one by one.
// They are not white, they are the water itself, only brighter and paler. The cloud goes up, and so the view clears from below; its lower rim is in rags, and a fine fizz trails behind it.
// (Before, there were combed white wisps and rings with an outline: a drawing of bubbles)
// how thick the air is at q, t seconds after the eye went in (0 .. 1). grain: lighter and darker folds in it
float plungeAir(vec2 q, float t, out float grain) {
    float rise = 0.62 * (1.0 - exp(-t * 3.4)) + 0.20 * t;                    // (thrown down with him, and then on its way up)
    vec2 p = q - vec2(0.0, rise);
    p += (vec2(lensNoise2(p * 1.7 + vec2(3.0, t * 0.6)), lensNoise2(p * 1.7 + vec2(31.0, 7.0 - t * 0.5))) - 0.5) * 0.20;
    float n = 0.48 * noise2(p * 2.1 + 5.0) + 0.27 * noise2(p * 4.7 + 23.0) + 0.16 * noise2(p * 10.3 + 41.0) + 0.09 * noise2(p * 23.0 + 3.0);
    grain = n;
    float under = q.y + (noise2(vec2(q.x * 2.1 + 9.0, 3.0 + t * 0.8)) - 0.5) * 0.60 + (n - 0.5) * 0.55 - mix(-0.75, 1.30, smoothstep(0.0, 1.10, t));
    return smoothstep(-0.12, 0.62, under) * smoothstep(0.22, 0.66, n + 0.42 * exp(-t * 5.5)) * (1.0 - smoothstep(0.75, 1.45, t));
}
// one size of the fizz: specks of light, every column at a pace of its own, drawn out by it as in any film. How bright
float plungeFizz(vec2 q, float t, float cell, float pace, float share, float seed) {
    float column = floor(q.x / cell), own = pace * (0.65 + 0.70 * hash12(vec2(column, seed)));
    vec2 g = vec2(q.x / cell, (q.y - own * (0.50 * (1.0 - exp(-t * 3.0)) + 0.55 * t)) / cell), c = floor(g);
    vec3 r = hash33(vec3(c, seed));
    if (r.z > share) return 0.0;
    float size = r.z / share, now = own * (1.5 * exp(-t * 3.0) + 0.55);      // (its speed, heights a second)
    vec2 d = g - c - 0.5 - vec2((r.x - 0.5) * 0.5 + 0.10 * sin(t * 9.0 + r.y * 40.0), (r.y - 0.5) * 0.4);
    float rad = mix(0.055, 0.13, size * size), streak = now * 0.012 / cell;  // (a shutter of an eightieth of a second)
    d.y = max(abs(d.y) - streak * 0.5, 0.0);
    return exp(-dot(d, d) / (rad * rad)) * mix(0.35, 1.0, size) / (1.0 + streak * 0.6 / rad);
}

#endif // ALV_LENS

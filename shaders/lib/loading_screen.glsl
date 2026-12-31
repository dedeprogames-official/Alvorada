/*
    The opening screen, drawn over the finished picture by final.glsl: the name in the colours of the menu, a bar, and what is being
    made ready. The state comes from program/final_loading.glsl. LOADING_TEST (not an option) draws a fixed state, to look at it.
*/
#ifndef ALV_LOADING_SCREEN
#define ALV_LOADING_SCREEN
#include "/lib/loading.glsl"
#ifdef LOADING_ON
#include "/lib/loading_font.glsl"

// the AI at work (as DEPTHER_ON in lib/depther.glsl): then the mason's queue is the network's
#if defined DEPTHER && defined LABPBR && defined PARALLAX && defined LOAD_BLOCKS
    #define LOAD_AI
#endif

bool loadGlyph(int g, ivec2 q) {
    if (g == LOAD_EACUTE) {
        if ((q.y == -2 && q.x == 3) || (q.y == -1 && q.x == 2)) return true;
        g = 4;                                              // (the E under the accent)
    }
    if (q.x < 0 || q.x > 4 || q.y < 0 || q.y > 6) return false;
    uvec2 f = LOAD_FONT[g];
    uint row = q.y < 4 ? f.x >> uint(5 * q.y) : f.y >> uint(5 * (q.y - 4));
    return ((row >> uint(4 - q.x)) & 1u) != 0u;
}

// is the spot p (screen pixels from the top left of the words) lit by them? s: screen pixels to a pixel of the letters
bool loadWords(vec2 p, ivec2 words, float s, bool bold, out int letter) {
    ivec2 f = ivec2(floor(p / s));
    int adv = bold ? 7 : 6;
    letter = 0;
    if (f.x < 0 || f.y < -2 || f.y > 6 || f.x >= words.y * adv) return false;
    letter = f.x / adv;
    ivec2 q = ivec2(f.x - letter * adv, f.y);
    int g = LOAD_TEXT[words.x + letter];
    return loadGlyph(g, q) || (bold && loadGlyph(g, q - ivec2(1, 0)));
}
float loadWidth(int letters, float s, bool bold) { return float(letters * (bold ? 7 : 6) - 1) * s; }

// words with the shadow the game gives its letters
void loadPrint(inout vec3 c, vec2 p, ivec2 words, float s, vec3 ink, float a) {
    int i;
    if (loadWords(p - vec2(s), words, s, false, i)) c = mix(c, ink * 0.25, a);
    if (loadWords(p, words, s, false, i)) c = mix(c, ink, a);
}

// the same for a row of glyphs made up here (numbers), of n glyphs
bool loadRow(vec2 p, int codes[12], int n, float s) {
    ivec2 f = ivec2(floor(p / s));
    if (f.x < 0 || f.y < 0 || f.y > 6 || f.x >= n * 6) return false;
    int i = f.x / 6;
    return loadGlyph(codes[i], ivec2(f.x - i * 6, f.y));
}
int loadNumber(inout int codes[12], int n, uint v) {
    int len = v > 999u ? 4 : (v > 99u ? 3 : (v > 9u ? 2 : 1));
    for (int i = len - 1; i >= 0; i--) { codes[n + i] = LOAD_DIGIT_0 + int(v % 10u); v /= 10u; }
    return n + len;
}
// a row of numbers that ends at the right of p
void loadRight(inout vec3 c, vec2 p, int codes[12], int n, float s, vec3 ink, float a) {
    vec2 q = p + vec2(loadWidth(n, s, false), 0.0);      // (p is from the right end of the row)
    if (loadRow(q - vec2(s), codes, n, s)) c = mix(c, ink * 0.25, a);
    if (loadRow(q, codes, n, s)) c = mix(c, ink, a);
}

const vec3 LOAD_COLOURS[8] = vec3[](                        // (the letters of the name in the menu: §9 §5 §d §c §6 §e §f §f)
    vec3(0.333, 0.333, 1.0), vec3(0.667, 0.0, 0.667), vec3(1.0, 0.333, 1.0), vec3(1.0, 0.333, 0.333),
    vec3(1.0, 0.667, 0.0), vec3(1.0, 1.0, 0.333), vec3(1.0, 1.0, 1.0), vec3(1.0, 1.0, 1.0));

// one line of the list: a tick or a turning dot, the words, and on the right how far it is
void loadItem(inout vec3 c, vec2 p, float wide, float s, ivec2 words, ivec2 more, bool done, int codes[12], int n, float a) {
    if (p.y < -3.0 * s || p.y > 9.0 * s) return;
    vec3 ink = done ? vec3(0.92) : vec3(0.78);
    if (done) {
        if (loadGlyph(LOAD_TICK, ivec2(floor(p / s)))) c = mix(c, vec3(0.45, 0.95, 0.55), a);
    } else {
        ivec2 q = ivec2(floor((p - vec2(0.0, 0.5 * s)) / (2.0 * s)));      // (a ring of 3 x 3, as tall as the letters)
        if (all(greaterThanEqual(q, ivec2(0))) && all(lessThan(q, ivec2(3))) && q != ivec2(1)) {
            // (round the ring of eight, one lit bright and the one before it half)
            float turn = fract(frameTimeCounter * 1.3) * 8.0;
            const int ORDER[9] = int[](0, 1, 2, 7, 0, 3, 6, 5, 4);
            float d = mod(turn - float(ORDER[q.y * 3 + q.x]), 8.0);
            c = mix(c, vec3(1.0, 0.72, 0.25), a * (d < 1.0 ? 1.0 : (d < 2.0 ? 0.55 : 0.18)));
        }
    }
    vec2 t = p - vec2(9.0 * s, 0.0);
    loadPrint(c, t, words, s, ink, a);
    if (more.y > 0) loadPrint(c, t - vec2(float(words.y * 6) * s, 0.0), more, s, ink, a);
    if (done) {
        int i;
        vec2 r = t - vec2(wide - 9.0 * s - loadWidth(LOAD_OK.y, s, false), 0.0);
        if (loadWords(r - vec2(s), LOAD_OK, s, false, i)) c = mix(c, vec3(0.1, 0.25, 0.12), a);
        if (loadWords(r, LOAD_OK, s, false, i)) c = mix(c, vec3(0.45, 0.95, 0.55), a);
    } else if (n > 0) {
        loadRight(c, t - vec2(wide - 9.0 * s, 0.0), codes, n, s, vec3(0.70), a);
    }
}

vec3 loadingScreen(vec3 color) {
    float shown = loadShown, ready = loadReadyAt, t = loadTime;
    float sky = loadSky, light = loadLight;
    uint done = loadDone, total = loadTotal, quiet = loadQuiet, frames = loadFrames;
#ifdef LOADING_TEST
    shown = 0.62; ready = 0.0; t = 3.0; sky = 1.0; light = 0.7; done = 312u; total = 540u; quiet = 0u; frames = 40u;
#endif
    float a = ready > 0.0 ? 1.0 - smoothstep(0.3, 1.2, t - ready) : 1.0;
    // (never stuck over the picture: nothing is drawn if the state never moved, or long after it should have gone)
    if (a <= 0.0 || frames == 0u || frames > 6000u) return color;

    vec2 view = vec2(viewWidth, viewHeight), p = vec2(gl_FragCoord.x, viewHeight - gl_FragCoord.y);
    float s = max(1.0, floor(min(viewHeight / 270.0, viewWidth / 420.0)));
    float wide = 200.0 * s, high = 98.0 * s;
    vec2 o = floor(vec2((view.x - wide) * 0.5, (view.y - high) * 0.5));
    // the world behind sinks into a night with the first light of dawn low in it
    vec2 m = (p - view * 0.5) / view.y;
    float low = (m.y - 0.16) * 4.5;                                      // (pow() of a negative number is undefined)
    float glow = exp(-low * low) * exp(-m.x * m.x * 2.2);
    vec3 back = mix(vec3(0.020, 0.018, 0.042), vec3(0.17, 0.075, 0.072), glow);
    color = mix(color, back + (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0, 0.86 * a);

    // the name, bold, each letter its colour
    float big = 3.0 * s;
    vec2 q = p - vec2(o.x + floor((wide - loadWidth(LOAD_TITLE.y, big, true)) * 0.5), o.y);
    int i;
    if (loadWords(q - vec2(big), LOAD_TITLE, big, true, i)) color = mix(color, LOAD_COLOURS[i] * 0.25, a);
    if (loadWords(q, LOAD_TITLE, big, true, i)) color = mix(color, LOAD_COLOURS[i], a);

    // the version below, as in the menu
    int v[12];
    int n = 0;
    v[n++] = LOAD_V;
    n = loadNumber(v, n, uint(ALV_VERSION.x)); v[n++] = LOAD_DOT;
    n = loadNumber(v, n, uint(ALV_VERSION.y)); v[n++] = LOAD_DOT;
    n = loadNumber(v, n, uint(ALV_VERSION.z));
    float ia = 0.0;
#ifdef LOAD_AI
    ia = float(LOAD_IA.y * 6) * s;
#endif
    q = p - vec2(o.x + floor((wide - loadWidth(n, s, false) - ia) * 0.5), o.y + 25.0 * s);
    if (loadRow(q - vec2(s), v, n, s)) color = mix(color, vec3(0.25, 0.25, 0.08), a);
    if (loadRow(q, v, n, s)) color = mix(color, vec3(1.0, 1.0, 0.333), a);
#ifdef LOAD_AI
    loadPrint(color, q - vec2(float(n * 6) * s, 0.0), LOAD_IA, s, vec3(1.0, 0.333, 1.0), a);
#endif

    // the bar, in the colours of the name, and the share of it
    int share[12];
    int ns = loadNumber(share, 0, uint(floor(clamp(shown, 0.0, 1.0) * 100.0 + 0.5)));
    share[ns++] = LOAD_PERCENT;
    loadRight(color, p - o - vec2(wide, 34.0 * s), share, ns, s, vec3(0.85), a);
    vec2 b = p - o - vec2(0.0, 43.0 * s);
    if (b.x >= 0.0 && b.x < wide && b.y >= 0.0 && b.y < 5.0 * s) {
        bool edge = b.x < s || b.x >= wide - s || b.y < s || b.y >= 4.0 * s;
        if (edge) color = mix(color, vec3(0.55, 0.52, 0.62), a * 0.8);
        else if (b.x - s < (wide - 2.0 * s) * clamp(shown, 0.0, 1.0)) {
            float u = (b.x - s) / (wide - 2.0 * s) * 5.0;
            int k = int(floor(u));
            const int STOPS[6] = int[](0, 2, 3, 4, 5, 6);      // (blue, pink, red, gold, yellow, white)
            vec3 fill = mix(LOAD_COLOURS[STOPS[min(k, 5)]], LOAD_COLOURS[STOPS[min(k + 1, 5)]], fract(u));
            color = mix(color, fill * (b.y < 2.0 * s ? 1.0 : 0.82), a);
        } else color = mix(color, vec3(0.0), a * 0.35);
    }

    // what is being made ready
    int codes[12];
    float row = 55.0 * s;
    vec2 at = p - o - vec2(0.0, row);
    loadItem(color, at, wide, s, LOAD_COMPILED, ivec2(0), true, codes, 0, a);
    row += 11.0 * s;

    n = loadNumber(codes, 0, uint(floor(clamp(sky, 0.0, 1.0) * 100.0)));
    codes[n++] = LOAD_PERCENT;
    loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_SKY, ivec2(0), sky >= 1.0, codes, n, a);
    row += 11.0 * s;
#ifdef COLORED_LIGHT
    n = loadNumber(codes, 0, uint(floor(clamp(light, 0.0, 1.0) * 100.0)));
    codes[n++] = LOAD_PERCENT;
    loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_LIGHT, ivec2(0), light >= 1.0, codes, n, a);
    row += 11.0 * s;
#endif
#ifdef LOAD_BLOCKS
    bool made = ready > 0.0 || (quiet > 20u && (total > 0u || frames > 90u));
    n = loadNumber(codes, 0, done);
    codes[n++] = LOAD_SLASH;
    n = loadNumber(codes, n, total);
#ifdef LOAD_AI
#if DEPTHER_PICK == 131
    ivec2 model = LOAD_M131;
#elif DEPTHER_PICK == 120
    ivec2 model = LOAD_M120;
#elif DEPTHER_PICK == 121
    ivec2 model = LOAD_M121;
#elif DEPTHER_PICK == 110
    ivec2 model = LOAD_M110;
#elif DEPTHER_PICK == 111
    ivec2 model = LOAD_M111;
#elif DEPTHER_PICK == 100
    ivec2 model = LOAD_M100;
#else
    ivec2 model = LOAD_M130;
#endif
    loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_NET, model, made, codes, total > 0u ? n : 0, a);
#else
    loadItem(color, p - o - vec2(0.0, row), wide, s, LOAD_TILES, ivec2(0), made, codes, total > 0u ? n : 0, a);
#endif
#endif
    return color;
}
#endif
#endif

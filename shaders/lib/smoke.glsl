#ifndef ALV_SMOKE
#define ALV_SMOKE

/*
    Smoke.

    The game lets a camp fire throw up a puff now and then, flat pictures that turn towards whoever looks. Real smoke is one body. It leaves the embers as a thin rope, runs up faster than a
    man walks, draws air in from all sides and so grows wider the higher it gets, and it rolls: small rolls at its foot, large ones on top, each of them carried up by the rest. The wind has
    little hold on it down where it is hot and quick, and takes it away further up. It bends, because every part of it still goes the way it was pushed when it was born. One sees through its rim,
    the sun shines into it from the side and right through it from behind, and by night the fire paints it from below.

    So it is a volume here, and the eye's ray walks through it. Where the fires are, the shadow pass tells (it sees the land on all sides, not only what is in the picture): every one of them
    leaves its place in a table, and shadowcomp_smoke.glsl makes fires of them: a camp fire is one, but forty blocks that burn side by side are one as well, with one body of flames as high as
    a house and one column that can be seen for miles. It looks up how far it is to the next roof, and composite_fog_apply.glsl draws the ones that count.

    The table lives in the last lines of the book of the carver (lib/carve.glsl): there is no room for another image.
*/
#if defined REAL_SMOKE && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && !defined WORLD_END
#define SMOKE_ON
#endif

const int SMOKE_ROW = 1025, SMOKE_LIST = 1029, SMOKE_MAX = 10;          // two tables of two lines, turn and turn about; the line with the list: eight cells for every fire
const float SMOKE_REACH = 260.0;                                         // blocks

ivec2 smokeCell(int k, int turn) { return ivec2(k & 1023, SMOKE_ROW + (turn & 1) * 2 + ((k >> 10) & 1)); }
// one number for a burning block: x and z (512 blocks, then it begins again), y, how much sky it sees, and what burns (0 a camp fire, 1 open fire)
uint smokePack(ivec3 cell, float sky, uint kind) { return uint(cell.x & 511) | (uint(cell.z & 511) << 9) | (uint(clamp(cell.y + 64, 0, 511)) << 18) | (uint(saturate(sky) * 15.0 + 0.5) << 27) | (kind << 31); }
// its middle, from the eye
vec3 smokeFoot(uint v) {
    ivec3 c = ivec3(int(v & 511u), int((v >> 18) & 511u) - 64, int((v >> 9) & 511u)), d = c - cameraPositionInt;
    // (its number holds only 512 blocks each way. What is further off than that was not reported from here: see smokeReport)
    d.x = ((d.x + 256) & 511) - 256;
    d.z = ((d.z + 256) & 511) - 256;
    return vec3(d) + 0.5 - cameraPositionFract;
}
#if defined SMOKE_ON && defined SMOKE_WRITER
layout(r32ui) uniform uimage2D carveDirImg;
// middle: of the block, from the eye
void smokeReport(vec3 middle, float sky, uint kind) {
    if (max(abs(middle.x), abs(middle.z)) > 250.0) return;                                                      // (its number would stand for a place on the other side)
    ivec3 c = ivec3(floor(middle + cameraPositionFract)) + cameraPositionInt;
    if (c.y < -64 || c.y > 447) return;
    uint h = uint(c.x) * 0x9E3779B1u ^ uint(c.y) * 0x85EBCA77u ^ uint(c.z) * 0xC2B2AE3Du;
    h ^= h >> 15;
    imageStore(carveDirImg, smokeCell(int((h * 0x2C1B3C6Du) >> 21), frameCounter), uvec4(smokePack(c, sky, kind)));
    imageStore(carveDirImg, ivec2(1021 + (frameCounter & 1), SMOKE_LIST), uvec4(1u));                          // (something burns: the table is worth looking into)
}
#endif

#ifdef SMOKE_ON
struct Fire { vec3 at; float top, wide, sky, many, roof, seed; bool open; vec4 low, high; };  // low, high: blocks to the next wall (+x, -x, +z, -z) near the fire and under its roof.  at: its foot, top: how high the smoke goes, wide: of the flames, roof: 1 if something is in its way
vec2 smokeWind() {
    float gust = 0.55 + 0.45 * sin(gTime * 0.23 + 1.7 * sin(gTime * 0.091));
    return vec2(0.88, 0.47) * mix(0.10, 0.34, gust) * (1.0 + 1.3 * rainStrength + 1.6 * thunderStrength);
}
// how much of the wind reaches it: none under a roof, little where the sky is hidden. (Indoors the draught bent the column through the walls)
float smokeOpen(Fire s) { return (1.0 - s.roof) * smoothstep(0.30, 0.80, s.sky); }
float smokeRise(Fire s) { return 1.45 * (1.0 + 0.55 * log2(1.0 + s.wide)); }            // blocks a second: a big fire draws harder
float smokeWide(Fire s, float h) {
    // (over a broad fire the air rushes in from all sides and ties the column up before it opens)
    float r = s.wide * mix(1.0, 0.74, smoothstep(0.0, 2.2 * s.wide, h)) + 0.082 * h + 0.12 * (1.0 - exp(-h * 1.1));
    return r * (1.0 + 2.6 * s.roof * smoothstep(0.66, 1.0, h / s.top));                 // (and under a ceiling it spreads and lies there, up to the walls)
}
// The drum that holds all of a column, whatever the wind does to it: xy: its middle, z: how wide (blocks, from the eye). shadowcomp_smoke.glsl leaves it in the table beside the fire, in two cells
// (SMOKE_DRUM), and a ray that misses it need not ask for anything else. (Every pixel used to read all there is to know about every fire around: a tenth of the frame, with no fire in the picture)
vec3 smokeDrum(Fire s, vec2 wind) {
    vec2 lean = wind * (0.30 * s.top * sqrt(s.top) / (1.0 + 0.35 * s.wide) * smokeOpen(s));
    return vec3(s.at.xz + lean * 0.5, 0.5 * length(lean) + 0.18 * s.top + smokeWide(s, s.top) * 1.5 + 0.25);
}
const int SMOKE_DRUM = 512, SMOKE_WALLS = 80;                              // (cells of the list, behind the eight of every fire)
#endif

#if defined SMOKE_ON && defined SMOKE_READER
uniform usampler2D carveDirTex;
// (and cloudBillowTex, which the clouds have asked for already)

#ifdef VOXEL_LIGHT
// (what smoke does not pass: blocks, glass and water. Leaves let it through)
bool smokeStopped(uint v) { return voxelKind(v) == VOX_SOLID || (voxelKind(v) == VOX_TINT && !voxelIsLeaf(v)); }
#endif
Fire smokeFire(int i) {
    float v[8];
    for (int k = 0; k < 8; k++) v[k] = uintBitsToFloat(texelFetch(carveDirTex, ivec2(i * 8 + k, SMOKE_LIST), 0).r);
    Fire f;
    f.at = vec3(v[0], v[1], v[2]);
    f.top = v[3];
    f.wide = v[4];
    f.sky = v[5];
    f.many = max(v[6], 1.0);
    f.open = v[7] > 1.5;
    f.roof = fract(v[7]) > 0.25 ? 1.0 : 0.0;
    f.low = unpackUnorm4x8(texelFetch(carveDirTex, ivec2(SMOKE_WALLS + i * 2, SMOKE_LIST), 0).r) * 25.5;
    f.high = unpackUnorm4x8(texelFetch(carveDirTex, ivec2(SMOKE_WALLS + i * 2 + 1, SMOKE_LIST), 0).r) * 25.5;
    // (an open fire grows and wanders: by the stretch of land it is on. They all had one number, and a row of burning houses smoked in step)
    f.seed = f.open ? fract(dot(vec3(ivec3(floor((f.at + cameraPositionFract + vec3(cameraPositionInt & 2047)) / 16.0)) & 127), vec3(0.137, 0.071, 0.293))) * 17.0 : fract(dot(vec3((ivec3(floor(f.at + cameraPositionFract + 0.01)) + cameraPositionInt) & 1023), vec3(0.137, 0.071, 0.293))) * 17.0;       // (of its block, not of the eye: it must not change while one walks)
    return f;
}

// the middle of the column, h above the embers: what the wind has done to it since, and which way it was pushed when it was born
vec2 smokeMiddle(Fire s, float h, vec2 wind) {
    float born = gTime - h / smokeRise(s), calm = 1.0 / (1.0 + 0.35 * s.wide);
    return wind * (0.30 * h * sqrt(h) * calm * smokeOpen(s)) + (noise2v(vec2(born * 0.37 * calm + s.seed, s.seed * 3.7)) - 0.5) * (0.10 + 0.21 * h) + (noise2v(vec2(born * 1.15 * calm + s.seed * 5.0, 9.0)) - 0.5) * (0.06 + 0.075 * h);
}
// how much of it is at p (from the embers): the share of light that it takes away in a block is 1 - exp(-this)
float smokeAt(Fire s, vec3 p, vec2 wind, bool fine) {
    float h = p.y;
    if (h <= 0.0 || h >= s.top) return 0.0;
    // nothing goes through a wall: beyond the next one, each of the four ways, there is none of it
    vec4 wall = h < 0.5 * s.top ? s.low : s.high;
    float inside = saturate((min(min(wall.x - p.x, wall.y + p.x), min(wall.z - p.z, wall.w + p.z)) + 0.05) * 2.6);
    if (inside <= 0.0) return 0.0;
    float r = smokeWide(s, h);
    vec2 q = p.xz - smokeMiddle(s, h, wind);
    float e = length(q) / r;
    if (e > 1.55) return 0.0;
    // the rolls: as large as the column is wide. They grow with it, so from one height to the next one size hands over to the double of it
    float lev = log2(r / 0.13), k = floor(lev), f = smoothstep(0.15, 0.85, lev - k), size = 1.0 / (0.13 * exp2(k));
    vec3 u = vec3(q.x, h - gTime * smokeRise(s), q.y);
    u.xz += (noise2v(vec2(u.y * 0.9 / (1.0 + s.wide) + s.seed, 3.0)) - 0.5) * r * 0.5;
    vec3 a = textureLod(cloudBillowTex, u * (size * 0.205) + s.seed, 0.0).rgb, b = textureLod(cloudBillowTex, u * (size * 0.1025) + s.seed + 0.37, 0.0).rgb, n = mix(a, b, f) - 0.54;
    float body = (s.open ? 1.32 - 0.92 * e : 1.0 - e) + n.r * 1.25 + n.g * 0.75;           // (a blaze never lets go of its column)
    if (fine) {
        body += n.b * 0.42;
        if (r > 0.8 && body > -0.1) body += (textureLod(cloudBillowTex, u.zyx * (size * 0.71) + 0.13, 0.0).g - 0.54) * 0.30;      // (a broad column seen from nearby has small rolls as well)
    }
    float d = smoothstep(0.05, 0.75, body) * (0.75 + 0.9 * n.g + 0.5 * n.r);
    // (it brings nothing with it but what left the fire: the wider, the thinner)
    float thin = 6.2 * pow(0.13 / r, 1.12) * pow(1.0 + s.wide / 0.13, 0.55) * (s.open ? 1.0 / (1.0 + 0.12 * s.wide) : 1.0);
    // (under a roof it is only half of it: the rest has found its way out, and nobody lives in a smokehouse)
    thin *= mix(1.0, 0.42, s.roof);
    thin *= 1.0 + 0.9 * s.roof * smoothstep(0.66, 0.90, h / s.top) * inside;           // (and what has gathered under the ceiling is thick)
    return max(d, 0.0) * thin * inside * smoothstep(0.0, 0.85 + 0.5 * s.wide, h) * (1.0 - smoothstep(mix(0.42, 0.94, s.roof), 1.0, h / s.top));
}
// The body of a fire of many blocks, above the flames that stand on every single one of them. x: heat, y: how much of it there is (per block)
float smokeFlames(Fire s) { return 0.55 + 1.15 * pow(s.many, 0.36); }                                       // how high they reach
vec2 blazeAt(Fire s, vec3 p) {
    float high = smokeFlames(s), h = p.y / high, e = length(p.xz) / (s.wide * mix(1.12, 0.62, saturate(h)) + 0.1);
    if (h > 1.6 || e > 1.35) return vec2(0.0);
    float cell = 0.55 + 0.16 * s.wide, rush = gTime * (2.6 + 0.7 * s.wide);
    vec3 u = vec3(p.x, (p.y - rush) * 0.42, p.z) / cell;
    u.xz += (noise2v(vec2(p.y * 0.7 / cell - rush * 0.45, s.seed)) - 0.5) * 0.9 * saturate(h * 1.5);
    float n = textureLod(cloudBillowTex, u * 0.145, 0.0).r * 0.55 + textureLod(cloudBillowTex, u.zyx * 0.17 + 0.21, 0.0).g * 0.30 + textureLod(cloudBillowTex, u * 0.21 + 0.43, 0.0).b * 0.15 - 0.54;
    // (at the foot it is one sheet of fire; higher up only the strongest tongues are left, and they tear off)
    float body = 0.66 - 0.92 * h - 0.55 * smoothstep(0.40, 1.3, e) + n * mix(1.4, 2.5, saturate(h));
    return vec2(saturate(body * 1.25), smoothstep(0.02, 0.42, body) * mix(1.0, 0.45, saturate(h)) * 3.0 / (0.6 + 0.5 * s.wide));
}
// rgb: light it throws to the eye, a: how much of what lies behind comes through
vec4 renderSmoke(vec3 rd, float dist, float dither, float pixelAngle) {
    vec4 sum = vec4(0.0, 0.0, 0.0, 1.0);
    int count = min(int(texelFetch(carveDirTex, ivec2(1023, SMOKE_LIST), 0).r), SMOKE_MAX);
    // which of the fires the ray passes at all, and at which height
    uint near_ = 0u;
    float across = dot(rd.xz, rd.xz);
    for (int i = 0; i < count; i++) {
        vec2 m = unpackUnorm2x16(texelFetch(carveDirTex, ivec2(SMOKE_DRUM + i * 2, SMOKE_LIST), 0).r) * 800.0 - 400.0;
        float side = m.x * rd.z - m.y * rd.x, on = dot(m, rd.xz), R = float(texelFetch(carveDirTex, ivec2(SMOKE_DRUM + i * 2 + 1, SMOKE_LIST), 0).r) * 0.01;
        // (whoever stands in it sees it wherever he looks)
        if (dot(m, m) < R * R || (on > 0.0 && side * side < R * R * across && on - R * sqrt(across) < dist * across)) near_ |= 1u << uint(i);
    }
    if (near_ == 0u) return sum;
    LightEnv env = getLightEnv();
    vec2 wind = smokeWind();
    float flat_ = max(length(rd.xz), 0.12), c = dot(rd, env.lightDir);
    // (small grains: most of the light goes on nearly straight, so against the sun it shines, and with the sun in one's back it is a dull grey)
    float phase = 0.36 + 0.10 * c * c + 1.25 * pow(saturate(c * 0.5 + 0.5), 9.0);
    vec3 skyUp = shIrradiance(env.ambient, vec3(0.0, 1.0, 0.0)), skySide = shIrradiance(env.ambient, normalize(vec3(-rd.x, 0.15, -rd.z)));
    float eye = max(stateFetch(STATE_EXPOSURE).r, 0.25);
    for (int i = 0; i < count && sum.a > 0.02; i++) {
        if ((near_ >> uint(i) & 1u) == 0u) continue;
        Fire s = smokeFire(i);
        if (s.top < 0.5) continue;
        // a drum that holds all of it
        vec3 drum = smokeDrum(s, wind);
        vec2 m = drum.xy;
        float R = drum.z, b = dot(m, rd.xz), a = dot(rd.xz, rd.xz), q = b * b - a * (dot(m, m) - R * R);
        if (q <= 0.0) continue;
        q = sqrt(q);
        float t0 = max((b - q) / max(a, 1e-6), 0.0), t1 = min((b + q) / max(a, 1e-6), dist);
        if (abs(rd.y) > 1e-4) { float y0 = s.at.y / rd.y, y1 = (s.at.y + s.top) / rd.y; t0 = max(t0, min(y0, y1)); t1 = min(t1, max(y0, y1)); }
        else if (s.at.y > 0.0 || s.at.y + s.top < 0.0) continue;
        if (t1 <= t0) continue;
        // (the fires are read out of the box of the shadows: at its rim they went out all at once)
        float fade = 1.0 - smoothstep(0.75, 0.97, length(s.at) / min(SMOKE_REACH, shadowDistance)), sky = skyVisibility(s.sky), blaze = s.open && s.many > 2.5 ? smokeFlames(s) * 1.6 : 0.0;
        vec3 grain = s.open ? vec3(0.250, 0.235, 0.225) : vec3(0.80, 0.835, 0.88);
#ifdef NO_SKY_WORLD
        float cs = 0.0;
#else
        float cs = cloudShadow(s.at, env.lightDir);
#endif
        float flick = 0.72 + 0.56 * noise2(vec2(gTime * 3.7 + s.seed, s.seed));
        vec3 sunE = env.lightColor * SUN_STRENGTH * (cs * phase * smoothstep(0.02, 0.4, sky));
        vec3 shade = vec3(1.0);
        float t = t0;
        bool first = true;
        for (int n = 0; n < 60 && t < t1 && sum.a > 0.02; n++) {
            vec3 p = rd * t - s.at;
            float h = clamp(p.y, 0.0, s.top), r = smokeWide(s, h), away = length(p.xz - smokeMiddle(s, h, wind)) - 1.45 * r;
            if (h < blaze) away = min(away, length(p.xz) - 1.4 * s.wide);
            // (outside: straight to its skin. Inside: a dozen steps from side to side)
            if (away > 0.0) { t += max(away * 0.8 / flat_, 0.03); first = true; continue; }
            float ds = max(min(r * 0.21, 0.55 + 0.04 * r), t * pixelAngle * 1.5);
            if (h < blaze) ds = min(ds, 0.10 + 0.12 * s.wide);
            if (first) { t += ds * dither; first = false; p = rd * t - s.at; if (t >= t1) break; }
            float d = smokeAt(s, p, wind, true) * fade;
#ifdef VOXEL_LIGHT
            if (d > 0.0) { vec3 vc = voxelCoord(p + s.at); if (insideVoxels(vc) && smokeStopped(texelFetch(voxelTex, ivec3(vc), 0).r)) d = 0.0; }
#endif
            vec3 glow = vec3(0.0);
            float burn = 0.0;
            if (p.y < blaze) {
                vec2 f = blazeAt(s, p);
                vec4 g = flameLight(f.x, false);
                burn = f.y;
                glow = g.rgb * (g.a * min(6.5, 5.5 / eye) * EMISSIVE_STRENGTH * 0.95);
                d *= smoothstep(0.25, 0.95, p.y / blaze) * (1.0 - saturate(f.y));               // (where it burns there is no smoke yet)
            }
            if (d + burn > 0.002) {
                if ((n & 3) == 0 || n < 4) shade = sampleShadowSimple(p + s.at).rgb;
                // what stands between this place and the sun
                float w = smokeWide(s, p.y), thick = 0.0;
                for (int k = 0; k < ROUNDS(2); k++) thick += smokeAt(s, p + env.lightDir * (w * (k == 0 ? 0.38 : 1.05)), wind, false) * (w * (k == 0 ? 0.55 : 0.80));
                vec3 L = sunE * shade * (0.78 * exp(-thick) + 0.34 * exp(-thick * 0.28));
                L += mix(skySide, skyUp, 0.55) * (AMBIENT_STRENGTH * 0.62 * sky * mix(0.55, 1.0, exp(-thick * 0.7)));
                // the fire under it
                float over = max(p.y - 0.6 * s.wide, 0.0) / (1.0 + 0.7 * s.wide);
                vec3 lamp = blockLightAt(saturate(1.0 - over * 0.085), p + s.at, vec3(0.0));
                vec3 below = lamp / (1.0 + maxOf(lamp) * eye * 0.125) * (flick * (s.open ? 0.55 : 0.34) * exp(-over * 0.42)) * (lamp.b > lamp.r ? vec3(1.0) : vec3(1.10, 0.92, 0.74));          // (soul fire is blue in its smoke as well)
#ifdef VOXEL_LIGHT
                // (and whatever else shines in the room, in its own colour: without that the smoke in a lit kitchen hung there like soot)
                vec3 room = voxelLight(p + s.at) * 0.9;
                below = max(below, room / (1.0 + maxOf(room) * eye * 0.125));
#endif
                L += below + vec3(0.004) * MIN_LIGHT;
                float pass = exp(-(d + burn) * ds);
                sum.rgb += sum.a * (1.0 - pass) * (grain * L * d + glow * burn) / (d + burn);
                sum.a *= pass;
            }
            t += ds;
        }
    }
    return sum;
}
#endif
#endif // ALV_SMOKE

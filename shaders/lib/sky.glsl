#ifndef ALV_SKY
#define ALV_SKY

/*
    Things that sit *in* the sky at full resolution: sun disc, moon with phases, stars, Milky Way.
    Needs common.glsl, atmosphere.glsl, noise.glsl.
*/
#include "/lib/dimension.glsl"
#include "/lib/skyfx.glsl"

uniform sampler2D moonTex;     // rg: surface normal, b: albedo (tools/gen_moon.py)
uniform sampler2D milkyWayTex; // the home galaxy from inside, in galactic coordinates (tools/gen_milkyway.py)

const float SUN_DISC_MAX = 260.0;     // display clamp for the solar disc radiance (bloom does the rest)

// The northern celestial pole, read off the path the sun really takes (Minecraft's north is -z)
vec3 celestialNorth(vec3 sunDir) {
    vec2 yz = sunDir.y < 0.0 ? -sunDir.yz : sunDir.yz;
    float k = length(yz);
    float rho = radians(SUN_PATH_ROTATION);
    vec2 u = k > 0.02 ? yz / k : vec2(cos(rho), -sin(rho));
    return vec3(0.0, u.y, -u.x);
}
// Basis that rotates with the sky: x towards the sun, z the celestial pole.
mat3 celestialBasis(vec3 sunDir) {
    vec3 pole = -celestialNorth(sunDir);
    vec3 x = normalize(sunDir - pole * dot(sunDir, pole));
    vec3 y = cross(pole, x);
    return mat3(x, y, pole);
}

vec3 renderSun(vec3 rd, vec3 sunDir, vec3 viewTrans, float pixelAngle) {
    float rad = radians(SUN_ANGULAR_RADIUS);
    float ang = acos(clamp(dot(rd, sunDir), -1.0, 1.0));
    float edge = 1.0 - smoothstep(rad - pixelAngle, rad + pixelAngle, ang);
    if (edge <= 0.0) return vec3(0.0);
    float x = saturate(ang / rad);
    float mu = sqrt(max(1.0 - x * x, 0.0));
    // limb darkening, stronger in blue
    vec3 limb = pow(vec3(max(mu, 0.02)), vec3(0.32, 0.44, 0.60));
    float solid = TAU * (1.0 - cos(rad));
    vec3 L = SUN_IRRADIANCE / solid * limb;
    L = L * SUN_DISC_MAX / (SUN_DISC_MAX + luminance(L));
    return L * viewTrans * edge;
}

// The Moon: the real near side, relief and all, lit from the direction its phase demands. The terminator
// falls across the mountains and crater rims by itself.
vec3 renderMoon(vec3 rd, vec3 moonDir, vec3 sunDir, vec3 viewTrans, float pixelAngle) {
    float rad = radians(MOON_ANGULAR_RADIUS);
    float cosA = dot(rd, moonDir);
    float ang = acos(clamp(cosA, -1.0, 1.0));
    float ph = float(moonPhase) * (TAU / 8.0);
    float full = 0.5 + 0.5 * cos(ph);
    // moonlight scattered by the air around it: a tight aureole and a wide, faint one
    vec3 col = vec3(0.62, 0.76, 1.0) * full * (0.0075 * exp(-ang / rad * 0.80) + 0.0022 * exp(-ang / rad * 0.20)) * step(0.0, cosA);
    if (cosA > cos(rad + pixelAngle * 2.0)) {
        // the disc turns with the sky: its north points at the celestial pole
        vec3 north = celestialNorth(sunDir);
        vec3 ty = normalize(north - moonDir * dot(north, moonDir));
        vec3 tx = cross(moonDir, ty);
        vec2 d = vec2(dot(rd, tx), dot(rd, ty)) / sin(rad);
        float r2 = dot(d, d);
        float edge = 1.0 - smoothstep(1.0 - 2.0 * pixelAngle / rad, 1.0, sqrt(r2));
        if (edge > 0.0) {
            vec4 t = texture(moonTex, vec2(d.x, -d.y) * 0.985 * 0.5 + 0.5);
            vec3 n = vec3(t.rg * 2.0 - 1.0, 0.0);
            n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
            vec3 b = vec3(d, sqrt(max(1.0 - r2, 0.0)));
            vec3 l = vec3(-sin(ph), 0.0, cos(ph));                     // waning: lit from the left
            float ci = saturate(dot(n, l)) * smoothstep(-0.04, 0.10, dot(b, l));
            // moon dust throws light back where it came from: the full disc is flat, not a shaded ball
            float f = 2.0 * ci / (ci + b.z + 0.06);
            float albedo = pow(t.b * 1.15, 1.70) * 1.32;                // (contrast the eye makes up for)
            vec3 lit = mix(vec3(1.0, 0.985, 0.96), vec3(0.96, 0.98, 1.0), smoothstep(0.4, 0.8, albedo)) * albedo * f;
            // the dark side is never black: the Earth shines on it
            vec3 earthshine = vec3(0.50, 0.68, 1.0) * albedo * 0.011 * (1.15 - full);
            col = mix(col, lit * 0.115 + earthshine, edge);
        }
    }
    return col * gMoonVis * viewTrans;
}

// One layer of procedural stars: the sky direction is cut into cells, a cell holds at most one star.
// Brightness follows a steep power law (a handful of bright stars, many faint ones), like the real sky.
vec3 starLayer(vec3 d, float scale, float density, float seed, float pixelAngle) {
    vec3 cell = floor(d * scale);
    vec3 h = hash33(cell + seed);
    if (h.x > density) return vec3(0.0);
    vec3 sp = normalize(cell + 0.25 + 0.5 * hash33(cell + seed + 7.7));
    float ang = acos(clamp(dot(d, sp), -1.0, 1.0));
    float size = pixelAngle * 0.75;                         // about one pixel, whatever the resolution
    float core = exp(-sqr(ang / size));
    if (core < 0.003) return vec3(0.0);
    float mag = pow(h.y, 9.0) * 0.9 + pow(h.y, 3.0) * 0.07 + 0.012;
    vec3 tint = mix(vec3(1.0), blackbody(mix(3800.0, 12000.0, h.z)), 0.55);
    float tw = 0.86 + 0.14 * sin(gTime * (1.5 + 5.0 * h.z) + h.x * 100.0);
    return tint * (core * mag * tw);
}

vec3 renderStars(vec3 rd, vec3 sunDir, float pixelAngle) {
    if (STARS_AMOUNT <= 0.0) return vec3(0.0);
    vec3 d = rd * celestialBasis(sunDir);     // direction in the rotating sky frame
    vec3 col = vec3(0.0);
    col += starLayer(d, 46.0, 0.034, 3.0, pixelAngle);
    col += starLayer(d, 83.0, 0.030, 11.0, pixelAngle) * 0.55;
#ifdef MILKY_WAY
    // The band of the home galaxy: a billion suns too far to tell apart, clouds of them and the dark lanes of dust in front,
    // brightest and yellowest towards its heart. (latitude and longitude around a tilted great circle)
    vec3 gn = normalize(vec3(0.42, 0.33, 0.85));
    vec3 gx = normalize(cross(gn, vec3(0.0, 1.0, 0.0)));
    vec3 gy = cross(gn, gx);
    vec2 guv = vec2(atan(dot(d, gy), dot(d, gx)) / TAU + 0.5, asin(clamp(dot(d, gn), -1.0, 1.0)) / PI + 0.5);
    vec3 mw = textureLod(milkyWayTex, guv, 0.0).rgb;
    mw *= mw;
    col += mw * 0.019;
    // the band is made of stars: more faint ones where it is bright
    col += starLayer(d, 170.0, 0.13 * saturate(luminance(mw) * 3.5), 23.0, pixelAngle) * 0.24;
    col += starLayer(d, 290.0, 0.16 * saturate(luminance(mw) * 3.0), 61.0, pixelAngle) * 0.12;
#endif
    return col * STARS_AMOUNT * 0.16;
}

// Everything behind the clouds for a world-space direction.
// viewTrans = transmittance of the whole atmosphere along rd (so the sun reddens at the horizon).
vec3 renderSkyBackground(vec3 rd, float pixelAngle) {
#if defined WORLD_END && defined STAGE_FRAGMENT
    return endSky(rd, blueNoise(gl_FragCoord.xy).r, true);
#elif defined NO_SKY_WORLD
    return dimSky(rd);
#else
    vec3 sky = atmSkyVisible(rd, gSunDir);
    vec3 viewTrans = atmLightTransmittance(atmCameraRadius(), rd.y);
    vec3 col = sky;
    col += renderSun(rd, gSunDir, viewTrans, pixelAngle);
    col += renderMoon(rd, gMoonDir, gSunDir, viewTrans, pixelAngle);
    // stars come out through astronomical twilight (sun 5..15 degrees below the horizon)
    float night = (1.0 - smoothstep(-0.26, -0.08, gSunDir.y));
    if (night > 0.001 && rd.y > -0.05) {
        // no star shines through the Moon
        float behind = 1.0 - smoothstep(cos(radians(MOON_ANGULAR_RADIUS) * 1.02), cos(radians(MOON_ANGULAR_RADIUS) * 0.98), dot(rd, gMoonDir));
        col += renderStars(rd, gSunDir, pixelAngle) * viewTrans * night * behind;
        col += nightAir(rd);
        col += renderMeteors(rd, pixelAngle) * viewTrans;
    }
    return col;
#endif
}

#endif // ALV_SKY

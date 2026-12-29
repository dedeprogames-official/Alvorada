#ifndef ALV_ATMOSPHERE
#define ALV_ATMOSPHERE

/*
    Physically based atmosphere.

    A spherical planet with Rayleigh, Mie and ozone, lit by the sun and the moon. Three small lookup
    tables live in an atlas (colortex4, fixed 1024x1024) and are refreshed every frame by the
    "prepare" program:

      TRANS  transmittance to the top of the atmosphere                (r, mu)
      MS     isotropic multiple-scattering transfer (Hillaire 2020)    (mu_sun, altitude)
      SKYA   sky radiance, everything that is smooth: Rayleigh single scattering with its phase,
             multiple scattering, and the whole moon contribution
      SKYB   the sun's Mie single scattering WITHOUT phase function, so that the forward peak can be
             applied per pixel at full resolution (the angle to the sun is constant along a view ray,
             so the phase function factors out of the integral exactly)

    The same atlas also carries the sky+cloud environment map and the cloud shadow map.
    Lengths are kilometres in here.
*/

uniform sampler2D colortex4;

const float ATLAS_SIZE = 1024.0;
// regions: xy = origin (px), zw = size (px)
const vec4 REGION_ENV    = vec4(  0.0,   0.0, 512.0, 512.0);
const vec4 REGION_CSHAD  = vec4(512.0,   0.0, 512.0, 512.0);
const vec4 REGION_TRANS  = vec4(  0.0, 512.0, 256.0,  64.0);
const vec4 REGION_MS     = vec4(256.0, 512.0,  32.0,  32.0);
const vec4 REGION_STATE  = vec4(288.0, 512.0,  32.0,  32.0);
const vec4 REGION_SKYA   = vec4(  0.0, 576.0, 256.0, 192.0);
const vec4 REGION_SKYB   = vec4(256.0, 576.0, 256.0, 192.0);

bool inRegion(vec2 fragCoord, vec4 region) {
    return all(greaterThanEqual(fragCoord, region.xy)) && all(lessThan(fragCoord, region.xy + region.zw));
}
// p in [0,1]^2 where 0 and 1 are the CENTRES of the first / last texel of the region
vec4 atlasSample(vec4 region, vec2 p) {
    vec2 px = region.xy + 0.5 + saturate(p) * (region.zw - 1.0);
    return textureLod(colortex4, px / ATLAS_SIZE, 0.0);
}
// inverse: fragment coordinate inside a region -> [0,1]^2 with texel centres on 0 and 1
vec2 regionParam(vec2 fragCoord, vec4 region) {
    return saturate((fragCoord - region.xy - 0.5) / (region.zw - 1.0));
}

// ------------------------------------------------------------------------------------------------
// Medium
// ------------------------------------------------------------------------------------------------
const float ATM_RG = 6371.0;
const float ATM_RT = 6471.0;
const vec3  ATM_RAYLEIGH  = vec3(5.802e-3, 13.558e-3, 33.1e-3);
// Aerosol: the same haze that the air near the ground holds (the visibility of the day, see fog.glsl), stirred up to the top of a
// summer boundary layer: an optical depth of ~0.07 on a clear day, ~0.25 on a hazy one. It is the haze, not the air, that makes a
// real sky luminous and pale towards the horizon; a sky of pure air is a dark, saturated blue.
#define ATM_MIE_EXT0  (max(3.912 / gAirVis.x - 0.01356, 0.012) * ATMOSPHERE_HAZE)
#define ATM_MIE_SCA   (ATM_MIE_EXT0 * gAirVis.z)
#define ATM_MIE_ABS   (ATM_MIE_EXT0 * (1.0 - gAirVis.z))
const vec3  ATM_OZONE     = vec3(0.650e-3, 1.881e-3, 0.085e-3);
const float ATM_HR = 8.0;
const float ATM_HM = 1.2;
const vec3  ATM_GROUND_ALBEDO = vec3(0.25, 0.23, 0.16);      // (earth and grass: the light it throws back is warm)
const float ATM_MIE_G = 0.78;

// Light sources. E = irradiance at the top of the atmosphere, in scene units:
// a white Lambert surface facing the sun in space has radiance 1.
const vec3 SUN_IRRADIANCE  = vec3(1.0, 0.985, 0.965) * PI;
const vec3 MOON_IRRADIANCE = vec3(0.62, 0.76, 1.0) * PI * 0.012;

vec3 atmScatteringR(float h) { return ATM_RAYLEIGH * exp(-max(h, 0.0) / ATM_HR); }
float atmScatteringM(float h) { return ATM_MIE_SCA * exp(-max(h, 0.0) / ATM_HM); }
vec3 atmExtinction(float h) {
    h = max(h, 0.0);
    float dR = exp(-h / ATM_HR);
    float dM = exp(-h / ATM_HM);
    float dO = max(0.0, 1.0 - abs(h - 25.0) / 15.0);
    return ATM_RAYLEIGH * dR + (ATM_MIE_SCA + ATM_MIE_ABS) * dM + ATM_OZONE * dO;
}

float phaseRayleigh(float c) { return (3.0 / (16.0 * PI)) * (1.0 + c * c); }
float phaseHG(float c, float g) {
    float g2 = g * g;
    return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * c, 1e-5), 1.5));
}
float phaseCS(float c, float g) {   // Cornette-Shanks
    float g2 = g * g;
    return (3.0 / (8.0 * PI)) * ((1.0 - g2) * (1.0 + c * c)) / ((2.0 + g2) * pow(max(1.0 + g2 - 2.0 * g * c, 1e-5), 1.5));
}
// The phase used for the sun's aerosol glow in the sky: a lobe plus a tight aureole. (The lobe is a narrow one. With g = 0.78 the whole third of the
// sky around an afternoon sun was one even sheet of beige, as bright as a cloud and without a colour; a real one burns close to the sun and is
// blue again two hands further on)
#ifndef SKY_GLOW_G
#define SKY_GLOW_G 0.87
#endif
float phaseSkyMie(float c) {
    // (and it levels off softly: the last degrees around the disc are gold, not a white hole in the sky)
    // (with the sun high the glow is a small one: ten degrees off the disc the sky is blue again. A broad one, grey against the blue, looks like a dirty lens. It
    // grows as the sun comes down, and in the evening it fills the west)
    float high = smoothstep(0.13, 0.42, gSunDir.y);
    // (and it is light, not a stain: strong right at the sun, and gone soon. Wide and weak, the same glow was a beige disc half as wide as the picture)
    float p = phaseCS(c, mix(SKY_GLOW_G, 0.88, high)) * mix(0.215, 0.070, high) + phaseHG(c, 0.965) * mix(0.050, 0.150, high);
    // (hot in the middle and falling off all the way: held down, the last ten degrees round the sun were one flat disc with a rim)
    return p / (1.0 + p * (1.0 / 20.0));
}
// ... and for the air between the hills. There the broad lobe is what one wants: a valley against the light is filled with it
float phaseAirMie(float c) {
    float p = mix(phaseCS(c, 0.74), phaseHG(c, 0.93), 0.06);
    return p / (1.0 + p * (1.0 / 2.6));
}

// distance along a ray (origin radius r, cos zenith mu) to the sphere of radius R; (near, far)
vec2 atmRaySphere(float r, float mu, float R) {
    float disc = r * r * (mu * mu - 1.0) + R * R;
    if (disc < 0.0) return vec2(-1.0);
    float s = sqrt(disc);
    return vec2(-r * mu - s, -r * mu + s);
}
float atmHorizonCos(float r) {
    float s = ATM_RG / r;
    return -sqrt(max(1.0 - s * s, 0.0));
}

// ------------------------------------------------------------------------------------------------
// Transmittance LUT  (Bruneton's (r, mu) mapping)
// ------------------------------------------------------------------------------------------------
vec2 atmTransParam(float r, float mu) {
    float H = sqrt(ATM_RT * ATM_RT - ATM_RG * ATM_RG);
    float rho = sqrt(max(r * r - ATM_RG * ATM_RG, 0.0));
    float disc = r * r * (mu * mu - 1.0) + ATM_RT * ATM_RT;
    float d = max(-r * mu + sqrt(max(disc, 0.0)), 0.0);
    float dMin = ATM_RT - r;
    float dMax = rho + H;
    return vec2((d - dMin) / (dMax - dMin), rho / H);
}
void atmTransFromParam(vec2 p, out float r, out float mu) {
    float H = sqrt(ATM_RT * ATM_RT - ATM_RG * ATM_RG);
    float rho = H * p.y;
    r = sqrt(rho * rho + ATM_RG * ATM_RG);
    float dMin = ATM_RT - r;
    float dMax = rho + H;
    float d = dMin + p.x * (dMax - dMin);
    mu = d <= 0.0 ? 1.0 : (H * H - rho * rho - d * d) / (2.0 * r * d);
    mu = clamp(mu, -1.0, 1.0);
}
vec3 atmComputeTransmittance(float r, float mu) {
    float dTop = atmRaySphere(r, mu, ATM_RT).y;
    const int N = 48;
    float dt = dTop / float(N);
    vec3 od = vec3(0.0);
    for (int i = 0; i < N; i++) {
        float t = (float(i) + 0.5) * dt;
        float ri = sqrt(t * t + 2.0 * r * mu * t + r * r);
        od += atmExtinction(ri - ATM_RG);
    }
    return exp(-od * dt);
}
// transmittance from a point (radius r) towards a light at cos zenith mu, no planet occlusion
vec3 atmTransmittance(float r, float mu) {
    r = clamp(r, ATM_RG + 1e-4, ATM_RT - 1e-4);
    return atlasSample(REGION_TRANS, atmTransParam(r, mu)).rgb;
}
// ... with the planet's shadow and a soft terminator (the sun is a disc, and the air refracts)
vec3 atmLightTransmittance(float r, float mu) {
    r = clamp(r, ATM_RG + 1e-4, ATM_RT - 1e-4);
    float vis = smoothstep(-0.014, 0.014, mu - atmHorizonCos(r));
    return atlasSample(REGION_TRANS, atmTransParam(r, mu)).rgb * vis;
}

// ------------------------------------------------------------------------------------------------
// Multiple scattering LUT
// ------------------------------------------------------------------------------------------------
vec3 atmMultiScatter(float h, float muS) {
    vec2 p = vec2(muS * 0.5 + 0.5, saturate(h / (ATM_RT - ATM_RG)));
    return atlasSample(REGION_MS, p).rgb;
}
vec3 atmComputeMultiScatter(vec2 p) {
    float muS = p.x * 2.0 - 1.0;
    float r = ATM_RG + clamp(p.y * (ATM_RT - ATM_RG), 0.005, ATM_RT - ATM_RG - 0.005);
    vec3 sunDir = vec3(sqrt(max(1.0 - muS * muS, 0.0)), muS, 0.0);
    const int SQ = 8;
    const int STEPS = 20;
    vec3 lumTotal = vec3(0.0);
    vec3 fmsTotal = vec3(0.0);
    for (int i = 0; i < SQ; i++) {
        for (int j = 0; j < SQ; j++) {
            float u = (float(i) + 0.5) / float(SQ);
            float v = (float(j) + 0.5) / float(SQ);
            float cosT = 1.0 - 2.0 * u;
            float sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
            float phi = TAU * v;
            vec3 dir = vec3(sinT * cos(phi), cosT, sinT * sin(phi));
            float mu = dir.y;
            float nu = dot(dir, sunDir);
            vec2 tg = atmRaySphere(r, mu, ATM_RG);
            bool hitGround = tg.x > 0.0;
            float tMax = hitGround ? tg.x : atmRaySphere(r, mu, ATM_RT).y;
            float dt = tMax / float(STEPS);
            vec3 T = vec3(1.0);
            vec3 L = vec3(0.0);
            vec3 F = vec3(0.0);
            for (int k = 0; k < STEPS; k++) {
                float t = (float(k) + 0.5) * dt;
                float ri = sqrt(t * t + 2.0 * r * mu * t + r * r);
                float hi = ri - ATM_RG;
                float muSi = (r * muS + t * nu) / ri;
                vec3 sca = atmScatteringR(hi) + vec3(atmScatteringM(hi));
                vec3 ext = max(atmExtinction(hi), vec3(1e-9));
                vec3 Tstep = exp(-ext * dt);
                vec3 sunT = atmLightTransmittance(ri, muSi);
                vec3 S = sca * sunT * (1.0 / (4.0 * PI));
                L += T * (S - S * Tstep) / ext;
                F += T * (sca - sca * Tstep) / ext;
                T *= Tstep;
            }
            if (hitGround) {
                float muSg = (r * muS + tMax * nu) / ATM_RG;
                vec3 sunT = atmLightTransmittance(ATM_RG + 1e-3, muSg);
                L += T * sunT * max(muSg, 0.0) * ATM_GROUND_ALBEDO * INV_PI;
            }
            lumTotal += L;
            fmsTotal += F;
        }
    }
    float inv = 1.0 / float(SQ * SQ);
    return (lumTotal * inv) / (1.0 - fmsTotal * inv);
}

// ------------------------------------------------------------------------------------------------
// Sky-view LUT.  u: azimuth from the sun (0..pi), v: elevation, non-linear around the horizon.
// The two halves (above / below the horizon) never share a bilinear footprint.
// ------------------------------------------------------------------------------------------------
vec2 atmSkyParam(vec3 dir, vec3 sunDir, float r) {
    float horizonZenith = acos(atmHorizonCos(r));
    float theta = acos(clamp(dir.y, -1.0, 1.0));
    float rows = REGION_SKYA.w;
    float lo = 0.5 / (rows - 1.0);     // half a texel in param space
    float v;
    if (theta <= horizonZenith) {
        float c = sqrt(saturate(1.0 - theta / horizonZenith));
        v = mix(0.5 + lo, 1.0, c);
    } else {
        float c = sqrt(saturate((theta - horizonZenith) / (PI - horizonZenith)));
        v = mix(0.5 - lo, 0.0, c);
    }
    vec2 dh = dir.xz;
    vec2 sh = sunDir.xz;
    float ld = length(dh);
    float ls = length(sh);
    float cosPhi = (ld > 1e-5 && ls > 1e-5) ? dot(dh, sh) / (ld * ls) : 1.0;
    float u = acos(clamp(cosPhi, -1.0, 1.0)) / PI;
    return vec2(u, v);
}
// param -> direction in the LUT's local frame (y up, sun at azimuth 0 i.e. in the +x half-plane)
vec3 atmSkyDirFromParam(vec2 p, float r) {
    float horizonZenith = acos(atmHorizonCos(r));
    float rows = REGION_SKYA.w;
    float lo = 0.5 / (rows - 1.0);
    float theta;
    if (p.y >= 0.5) {
        float c = saturate((p.y - (0.5 + lo)) / (0.5 - lo));
        theta = horizonZenith * (1.0 - c * c);
    } else {
        float c = saturate(((0.5 - lo) - p.y) / (0.5 - lo));
        theta = horizonZenith + (PI - horizonZenith) * c * c;
    }
    float phi = p.x * PI;
    float st = sin(theta);
    return vec3(st * cos(phi), cos(theta), st * sin(phi));
}

// How much brighter than the bare physics the sunlit sky is drawn.
//  - by day: a constant, the photographer's choice of exposing for the sky rather than the ground
//  - at twilight: the eye (and a long exposure) follows the fading light, so the afterglow is held
//    up for a while as the sun sinks, instead of dropping a thousandfold within a few degrees
vec3 atmSkyGain(float muS) {
    float dip = clamp(-muS, 0.0, 0.15);
    // once the sun is down, ozone high up in the long light path swallows the orange: the blue hour
    vec3 blueHour = mix(vec3(1.0), vec3(0.58, 0.92, 1.22), smoothstep(0.015, 0.10, dip));
    return SKY_BRIGHTNESS * exp(30.0 * dip) * blueHour;
}

// March one sky-view texel. muS = cos of the sun's zenith angle. moonScale folds in the lunar phase.
void atmComputeSkyView(float r, vec3 dir, float muS, float moonScale, out vec3 skyA, out vec3 skyB) {
    vec3 eSun = SUN_IRRADIANCE * atmSkyGain(muS);
    vec3 sunLocal = vec3(sqrt(max(1.0 - muS * muS, 0.0)), muS, 0.0);
    float mu = dir.y;
    float nu = dot(dir, sunLocal);
    vec2 tg = atmRaySphere(r, mu, ATM_RG);
    bool hitGround = tg.x > 0.0;
    float tMax = hitGround ? tg.x : atmRaySphere(r, mu, ATM_RT).y;
    const int STEPS = 40;
    vec3 T = vec3(1.0);
    skyA = vec3(0.0);
    skyB = vec3(0.0);
    float pR  = phaseRayleigh(nu);
    float pMm = phaseCS(-nu, ATM_MIE_G);
    vec3 eMoon = MOON_IRRADIANCE * moonScale;
    for (int k = 0; k < STEPS; k++) {
        float a0 = float(k) / float(STEPS);
        float a1 = float(k + 1) / float(STEPS);
        float t0 = tMax * a0 * a0;
        float t1 = tMax * a1 * a1;
        float t = mix(t0, t1, 0.5);
        float dt = t1 - t0;
        float ri = sqrt(t * t + 2.0 * r * mu * t + r * r);
        float hi = ri - ATM_RG;
        float muSi = (r * muS + t * nu) / ri;
        vec3 scaR = atmScatteringR(hi);
        float scaM = atmScatteringM(hi);
        vec3 ext = max(atmExtinction(hi), vec3(1e-9));
        vec3 Tstep = exp(-ext * dt);
        vec3 sunT  = atmLightTransmittance(ri, muSi);
        vec3 moonT = atmLightTransmittance(ri, -muSi);
        vec3 msS = atmMultiScatter(hi, muSi);
        vec3 msM = atmMultiScatter(hi, -muSi);
        vec3 scaAll = scaR + vec3(scaM);
        vec3 SA = (scaR * pR * sunT + scaAll * msS) * eSun
                + (scaR * pR * moonT + scaM * pMm * moonT + scaAll * msM) * eMoon;
        vec3 SB = scaM * sunT * eSun;
        vec3 w = T * (1.0 - Tstep) / ext;
        skyA += SA * w;
        skyB += SB * w;
        T *= Tstep;
    }
    if (hitGround) {
        float muSg = (r * muS + tMax * nu) / ATM_RG;
        vec3 eS = atmLightTransmittance(ATM_RG + 1e-3, muSg) * max(muSg, 0.0) * eSun;
        vec3 eM = atmLightTransmittance(ATM_RG + 1e-3, -muSg) * max(-muSg, 0.0) * eMoon;
        vec3 amb = (atmMultiScatter(0.0, muSg) * eSun + atmMultiScatter(0.0, -muSg) * eMoon) * PI;
        skyA += T * ATM_GROUND_ALBEDO * INV_PI * (eS + eM + amb);
    }
}

// camera radius in km from the world Y (sea level 63)
float atmCameraRadius() {
    return ATM_RG + clamp((eyeAltitude - 63.0) * 0.001, 0.0005, 60.0);
}

// Clear sky radiance (no sun disc, no clouds) for a world direction.
const int STATE_ZENITH_IX = 6;
vec3 stateFetch(int i);
// Under a closed rain deck the sky is the deck itself: brightest overhead and a third of that at the horizon (the overcast sky
// of the CIE), grey all round. The clear sky of the tables lies above it: its sunlit haze has no business down here, or the
// horizon of a storm glows pale and greenish behind the rain. (STATE_ZENITH is what the deck looked like overhead last frame,
// measured at sin(elevation) 0.85)
vec3 overcastSky(vec3 dir) {
    float s = saturate(dir.y);
    return stateFetch(STATE_ZENITH_IX) * ((1.0 + 2.0 * s) / 2.70);
}
// The side of the sun. Light that has been handed on from grain to grain a few times still knows roughly where it came from: morning and afternoon the
// low air is brighter and warmer towards the sun, over a wide arc, and cooler behind one's back. The tables hold only the mean of all directions.
// c: cosine of the angle to the sun, up: how high one looks (1 at the horizon .. 0)
#ifndef SUN_SIDE
#define SUN_SIDE 1.0
#endif
#ifndef SKY_MILK
#define SKY_MILK 1.0            // how much white there is in the blue of the day (prepare.glsl)
#endif
vec3 sunSide(float c, float up, float sunY) {
    float s = (1.0 - smoothstep(0.34, 0.86, sunY)) * smoothstep(0.02, 0.20, sunY) * (1.0 - rainStrength) * up * SUN_SIDE;
    // (and at noon it is the blue of the sky above that fills it, all round: distance is blue by day)
    vec3 noon = mix(vec3(1.0), vec3(0.88, 0.985, 1.13), smoothstep(0.40, 0.82, sunY) * (1.0 - rainStrength) * up * SUN_SIDE);
    return noon * mix(vec3(1.0), mix(vec3(0.92, 0.99, 1.10), vec3(1.62, 1.40, 1.04), smoothstep(-0.15, 0.95, c)), s);
}
vec3 atmSky(vec3 dir, vec3 sunDir) {
    vec2 p = atmSkyParam(dir, sunDir, atmCameraRadius());
    vec3 a = atlasSample(REGION_SKYA, p).rgb * sunSide(dot(dir, sunDir), 1.0 - smoothstep(0.02, 0.42, dir.y), sunDir.y);
    vec3 b = atlasSample(REGION_SKYB, p).rgb;
    // (the glow round the disc has gone the longest way through the haze: white at noon, from the middle of the afternoon on it is gold)
    b *= mix(vec3(1.0), vec3(1.05, 1.00, 0.74), (1.0 - smoothstep(0.26, 0.78, sunDir.y)) * smoothstep(-0.05, 0.06, sunDir.y) * (1.0 - rainStrength));
    vec3 sky = a + b * phaseSkyMie(dot(dir, sunDir));
    // (Blue air behind golden haze adds up to grey, and round a morning sun the sky was the colour of paper. What one remembers of such an hour is the gold: close to the sun, as
    // long as it is not high, the haze wins. Only close to it: further off the same tint took the blue away and left a brown stain)
    sky *= mix(vec3(1.0), vec3(1.15, 1.00, 0.72), smoothstep(0.80, 0.988, dot(dir, sunDir)) * (1.0 - smoothstep(0.20, 0.66, sunDir.y)) * smoothstep(-0.05, 0.05, sunDir.y) * (1.0 - rainStrength));
    // (The last light runs along the ground. When the sun is on the horizon or under it, the lowest hand's breadth of the sky is ember and rose for a wide arc to both sides
    // of it, and only right behind one's back it is the blue shadow of the earth. The tables, with one scattering and a mean of the rest, leave that band grey)
    {
        float dusk = smoothstep(-0.22, -0.06, sunDir.y) * (1.0 - smoothstep(0.03, 0.17, sunDir.y)) * (1.0 - rainStrength);
        if (dusk > 0.0) {
            float toSun = 0.5 + 0.5 * dot(normalize(dir.xz + vec2(1e-4, 0.0)), normalize(sunDir.xz + vec2(1e-4, 0.0)));
            // (right over the sun it is bright enough by itself)
            // (and on the far side the belt of Venus: a band of rose a hand's breadth over the horizon, where the last red light comes back out of the air, and under it the
            // dusty blue of the shadow of the earth)
            float away = 1.0 - smoothstep(0.22, 0.66, toSun);
            sky *= mix(vec3(1.0), mix(vec3(1.52, 1.10, 1.14), vec3(1.16, 1.00, 1.12), (1.0 - smoothstep(0.0, 0.07, dir.y))), dusk * away * (1.0 - smoothstep(0.14, 0.42, dir.y)));
            sky *= mix(vec3(1.0), mix(vec3(4.30, 2.45, 1.10), vec3(2.10, 1.35, 0.85), smoothstep(0.86, 1.0, toSun)), dusk * exp(-max(dir.y, 0.0) * 5.0) * smoothstep(0.06, 0.74, toSun));
        }
    }
#ifndef NO_SKY_WORLD
    if (rainStrength > 0.001) {
        // (through the gaps of a shower overhead the sky is the sky, pale with damp; towards the horizon the gaps close up
        // behind one another, and a thunderstorm is all deck)
        float covered = mix(mix(0.93, 0.55, smoothstep(0.02, 0.40, dir.y)), 1.0, thunderStrength);
        sky = mix(sky, overcastSky(dir), rainStrength * covered * (1.0 - max(dryStorm, snowStorm) * 0.5));
    }
#endif
    return sky;
}
// What the eye should see in a direction that may point below the horizon. The lookup tables hold a
// planet with bare ground down there; in the game that region is "beyond the loaded world", so we show
// the horizon haze instead, slowly deepening towards the nadir. The world's edge fades into this.
vec3 atmSkyVisible(vec3 dir, vec3 sunDir) {
    if (dir.y >= 0.0) return atmSky(dir, sunDir);
    vec2 h = dir.xz / max(length(dir.xz), 1e-4);
    vec3 horizon = atmSky(normalize(vec3(h.x, 0.004, h.y)), sunDir);
    float down = saturate(-dir.y);
    return horizon * mix(1.0, 0.62, smoothstep(0.0, 0.55, down));
}
// Same, split, so a caller can apply its own phase / skip the aureole
void atmSkySplit(vec3 dir, vec3 sunDir, out vec3 a, out vec3 b) {
    vec2 p = atmSkyParam(dir, sunDir, atmCameraRadius());
    a = atlasSample(REGION_SKYA, p).rgb;
    b = atlasSample(REGION_SKYB, p).rgb;
}

// Direct irradiance reaching an altitude (km above sea level) from the sun / moon
vec3 atmSunIrradiance(float altKm, float muS) {
    return SUN_IRRADIANCE * atmLightTransmittance(ATM_RG + max(altKm, 0.0005), muS);
}
vec3 atmMoonIrradiance(float altKm, float muM, float moonScale) {
    return MOON_IRRADIANCE * moonScale * atmLightTransmittance(ATM_RG + max(altKm, 0.0005), muM);
}

// ------------------------------------------------------------------------------------------------
// Environment map (sky + clouds), octahedral, +Y at the centre of the square
// ------------------------------------------------------------------------------------------------
vec2 envParam(vec3 dir) { return encodeNormal(dir.xzy); }
vec3 envDirFromParam(vec2 p) { return decodeNormal(p).xzy; }
vec3 envSample(vec3 dir) { return atlasSample(REGION_ENV, envParam(dir)).rgb; }

// ------------------------------------------------------------------------------------------------
// Order-1 spherical harmonics of a radiance field (4 RGB coefficients) and its cosine convolution
// ------------------------------------------------------------------------------------------------
struct SH1 { vec3 c0; vec3 c1; vec3 c2; vec3 c3; };

void shAdd(inout SH1 sh, vec3 dir, vec3 L, float w) {
    sh.c0 += L * (0.282095 * w);
    sh.c1 += L * (0.488603 * dir.y * w);
    sh.c2 += L * (0.488603 * dir.z * w);
    sh.c3 += L * (0.488603 * dir.x * w);
}
// irradiance / pi  (i.e. the radiance a white Lambert surface with normal n reflects)
vec3 shIrradiance(SH1 sh, vec3 n) {
    // cosine lobe convolution: A0 = pi, A1 = 2pi/3 ; divided by pi
    vec3 e = sh.c0 * 0.282095 + (sh.c1 * n.y + sh.c2 * n.z + sh.c3 * n.x) * (0.488603 * 2.0 / 3.0);
    return max(e, vec3(0.0));
}
// plain reconstruction of the radiance in a direction
vec3 shRadiance(SH1 sh, vec3 d) {
    return max(sh.c0 * 0.282095 + (sh.c1 * d.y + sh.c2 * d.z + sh.c3 * d.x) * 0.488603, vec3(0.0));
}

// Project the environment map (sky + clouds + ground) onto SH1. 8x8 stratified directions. (above: only what lies above the horizon)
SH1 shFromEnv(bool above) {
    SH1 sh = SH1(vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
    const int SQ = 12;
    for (int i = 0; i < SQ; i++) {
        for (int j = 0; j < SQ; j++) {
            float u = (float(i) + 0.5) / float(SQ);
            float v = (float(j) + 0.5) / float(SQ);
            float cosT = 1.0 - 2.0 * u;
            float sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
            float phi = TAU * v;
            vec3 d = vec3(sinT * cos(phi), cosT, sinT * sin(phi));
            if (above && cosT < 0.0) continue;
            shAdd(sh, d, envSample(d), 4.0 * PI / float(SQ * SQ));
        }
    }
    return sh;
}
SH1 shFromEnv() { return shFromEnv(false); }
// Project the clear sky (no clouds) onto SH1 - used to light the clouds themselves.
SH1 shFromSky(vec3 sunDir) {
    SH1 sh = SH1(vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
    const int SQ = 6;
    for (int i = 0; i < SQ; i++) {
        for (int j = 0; j < SQ; j++) {
            float u = (float(i) + 0.5) / float(SQ);
            float v = (float(j) + 0.5) / float(SQ);
            float cosT = 1.0 - 2.0 * u;
            float sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
            float phi = TAU * v;
            vec3 d = vec3(sinT * cos(phi), cosT, sinT * sin(phi));
            // the aureole is far too sharp for SH1: use the broad lobe only
            vec3 a, b;
            atmSkySplit(d, sunDir, a, b);
            vec3 L = a + b * phaseCS(dot(d, sunDir), 0.6);
            shAdd(sh, d, L, 4.0 * PI / float(SQ * SQ));
        }
    }
    return sh;
}

// ------------------------------------------------------------------------------------------------
// Per-frame state texels (written by prepare, one frame late, read by everybody)
// ------------------------------------------------------------------------------------------------
const int STATE_ENV_SH   = 0;   // 4 texels: SH1 of the environment map (sky + clouds + ground)
const int STATE_LIGHT    = 4;   // direct irradiance / pi of the shadow-casting body at the camera
const int STATE_HORIZON  = 5;   // mean radiance of the horizon ring (fog colour)
const int STATE_ZENITH   = 6;   // mean radiance around the zenith
const int STATE_RIDGE    = 8;   // r: world height of the edge of the shadow that far land throws over the eye (see farshadow.glsl)
const int STATE_SURF     = 9;   // rgb: how much each of the three swells matters on the coast around the camera (see shore.glsl)
const int STATE_SKY_SH   = 12;  // 4 texels: SH1 of the sky and the clouds alone, without the ground
const int STATE_LENS     = 16;  // r: seconds since the eye came out of the water, g: since it went in, b: how wet it was by then (+2 while it is under water). See lens.glsl
const int STATE_VOID     = 11;  // r: how much of what lies below the horizon is empty: islands in the sky, a world that is still loading (0..1)
const int STATE_GLARE    = 10;  // r: how much of the sun's disc the eye has in front of it right now (see the glare in final.glsl); g: the hour (sunAngle) of the last frame, b: 1
const int STATE_EXPOSURE = 7;   // r: smoothed exposure multiplier, g: light level it was derived from, b: age, a: 1 + half of amidLamps()

vec3 stateFetch(int i) {
    return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i, 0), 0).rgb;
}
// How far the eye has got used to the lamps before it (0..1, program/prepare.glsl): it does where they fill the picture, a lake of lava, a lane full of signs. A light seen from the dark dazzles
// and fills the air with its halo; whoever is used to it sees lamps with a colour and walls with a grain
float amidLamps() { return saturate(texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(STATE_EXPOSURE, 0), 0).a * 2.0 - 2.0); }

// A night sky is not black. The air glows by itself, and holds the last of the moon and the lamps of the land: a deep blue, paler towards the rim. The eye that has
// narrowed for a lit street still sees it, so it follows the exposure most of the way
vec3 nightAir(vec3 rd) {
    float night = (1.0 - smoothstep(-0.26, -0.08, gSunDir.y));
    if (night <= 0.001) return vec3(0.0);
    float low = 1.0 - saturate(rd.y);
    low *= low * low;
    vec3 navy = mix(vec3(0.23, 0.46, 1.10), vec3(0.42, 0.62, 1.00), low) * (0.62 + 1.75 * low);
    return navy * (night * NIGHT_BLUE * 0.0150 / pow(max(stateFetch(STATE_EXPOSURE).r, 1.0), 0.80)) * (1.0 - rainStrength);
}

// How far the land at p has dissolved into the sky behind it. Everybody who asks what lies behind that edge has to ask this one: with two answers about, a
// hill faded away and left a hole of its own shape in the clouds. The edge is where the far terrain could reach, always: it used to be moved in to the end of the
// game's own chunks whenever no far land was in the picture, and out again when some came into it, and with every turn of the head the hills between
// the two went and came back
float edgeFadeNow(vec3 p) { return worldEdgeFade(p); }

// Rows 1..4 of the same region: the rim of the loaded world in 128 directions, as it was last seen.
// r: 1 where it ends in water, 0 where it ends on land; g: how sure that is (it was never looked at, or it was long ago)
const int RIM_BINS = 128;
vec2 rimFetch(int i) {
    i &= RIM_BINS - 1;
    return texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i & 31, 1 + (i >> 5)), 0).rg;
}
// x: how sure it is that land or sea goes on beyond the rim in this direction (0: there is nothing out there, or nobody has looked), y: how far off the rim is
vec2 rimKnown(vec2 dir) {
    float a = (atan(dir.y, dir.x) / TAU + 0.5) * float(RIM_BINS) - 0.5;
    int i = int(floor(a)) & (RIM_BINS - 1), j = (i + 1) & (RIM_BINS - 1);
    vec4 p = texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(i & 31, 1 + (i >> 5)), 0), q = texelFetch(colortex4, ivec2(REGION_STATE.xy) + ivec2(j & 31, 1 + (j >> 5)), 0);
    return mix(vec2(p.g, p.a), vec2(q.g, q.a), smoothstep(0.0, 1.0, a - floor(a))) * vec2(1.0, 1000.0) - vec2(0.0, 1000.0);
}
// Does the sea go on beyond the rim in this direction? guess: what to assume where nobody has looked yet
float rimSea(vec2 dir, float guess) {
    float a = (atan(dir.y, dir.x) / TAU + 0.5) * float(RIM_BINS) - 0.5;
    int i = int(floor(a));
    vec2 v = mix(rimFetch(i), rimFetch(i + 1), smoothstep(0.0, 1.0, a - float(i)));
    return saturate(mix(guess, v.r, v.g));
}
SH1 stateSkySH() {
#ifdef NO_SKY_WORLD
    return SH1(stateFetch(STATE_ENV_SH), stateFetch(STATE_ENV_SH + 1), stateFetch(STATE_ENV_SH + 2), stateFetch(STATE_ENV_SH + 3));
#else
    return SH1(stateFetch(STATE_SKY_SH), stateFetch(STATE_SKY_SH + 1), stateFetch(STATE_SKY_SH + 2), stateFetch(STATE_SKY_SH + 3));
#endif
}
SH1 stateEnvSH() {
    return SH1(stateFetch(STATE_ENV_SH), stateFetch(STATE_ENV_SH + 1), stateFetch(STATE_ENV_SH + 2), stateFetch(STATE_ENV_SH + 3));
}

#endif // ALV_ATMOSPHERE

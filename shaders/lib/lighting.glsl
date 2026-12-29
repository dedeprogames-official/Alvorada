#ifndef ALV_LIGHTING
#define ALV_LIGHTING

/*
    Surface shading shared by the deferred pass (opaque) and the forward programs (translucent).
    Needs: common, atmosphere, clouds (cloud shadows), shadows, water, material.
*/

#ifdef STAGE_FRAGMENT

#include "/lib/voxel.glsl"
#include "/lib/dimension.glsl"

struct Surface {
    vec3 albedo;        // linear
    vec3 normal;        // world, shading
    vec3 flatNormal;    // world, geometric
    vec3 pos;           // camera-relative world position
    vec3 view;          // unit vector from the surface to the eye, world
    float blockLight;   // 0..1
    float skyLight;     // 0..1
    float ao;           // combined ambient occlusion, 0..1
    float smoothness;   // perceptual
    float f0;           // dielectric F0; >= 0.9 means metal (albedo is the specular colour)
    float emission;     // 0..1
    float sss;          // 0..1
    int material;
    vec3 indirect;      // light that bounced off the surroundings, / pi
    bool traced;        // ... or all of the light but the sun's own, sky and all (traced.glsl)
};

struct LightEnv {
    vec3 lightDir;      // towards the sun or the moon (whichever casts the shadow map)
    vec3 lightColor;    // its irradiance / pi at the camera
    SH1 ambient;        // sky + clouds + ground
    SH1 sky;            // sky + clouds alone
};

// The balance between sun and sky. A hair more sun and less sky than the bare physics gives the
// picture its modelling: that is what a polariser and a good hour do for a landscape photographer.
const float SUN_STRENGTH = 1.24;
const float AMBIENT_STRENGTH = 0.80;

LightEnv getLightEnv() {
    LightEnv e;
    e.lightDir = gLightDir;
    e.lightColor = stateFetch(STATE_LIGHT);
    e.ambient = stateEnvSH();
    e.sky = stateSkySH();
    return e;
}

#ifndef TRACED_GAIN
#define TRACED_GAIN 1.20
#endif
#ifndef SHADE_COOL
#define SHADE_COOL 0.28     // how far the shade takes its colour from the top of the sky instead of its pale rim
#endif
#ifndef SKY_SHEEN
#define SKY_SHEEN 0.6       // how much of the sky shows on rough things at a grazing look
#endif
#ifndef SIDE_FILL
#define SIDE_FILL 0.50
#endif
#ifndef GROUND_FILL
#define GROUND_FILL 0.48    // how much of the light of the sunlit ground below the horizon reaches what stands on it
#endif
/*
    The light of the shade (irradiance / pi). It comes from above: a roof has half a sphere of sky over it, a wall sees half of that, the underside of a
    bridge none of it. That is what gives a house its form when the sun is gone: three sides in three tones. The ground does send light back, but not as
    the tables have it, bare and in full sun as far as one can see: it is grass, darker than rock, and half of it lies in the shade of whatever stands
    there. The light it really gives is looked for on the screen (deferred_ao), and only a share of the table's is left here for what the screen misses.
    Where there is no ground at all it is the mist down there that shines (farworld.glsl).
    The rim of the sky is pale, its top is blue, and the top counts for more than its share: it is what the eye takes for the colour of shade. And the rim
    is the brightest part of it, but who stands in a street, in a wood or between hills does not see it: a wall gets less than the open sky would give
*/
vec3 fillLight(LightEnv env, vec3 n) {
#ifdef NO_SKY_WORLD
    return shIrradiance(env.ambient, n);
#else
    vec3 sky = shIrradiance(env.sky, n);
    vec3 top = stateFetch(STATE_ZENITH);
    float l = luminance(sky);
    sky = mix(sky, top * (l / max(luminance(top), 1e-6)), SHADE_COOL * gDayFactor * (1.0 - rainStrength));
    sky *= mix(1.0, mix(SIDE_FILL, 1.0, smoothstep(-1.0, 1.0, n.y)), gDayFactor * (1.0 - 0.5 * rainStrength));
    vec3 ground = max(shIrradiance(env.ambient, n) - shIrradiance(env.sky, n), vec3(0.0)) * mix(1.0, GROUND_FILL, gDayFactor);
    float empty = stateFetch(STATE_VOID).r;
    if (empty > 0.01) {
        vec3 mist = env.lightColor * (0.30 * max(gLightDir.y, 0.0)) + shIrradiance(env.sky, vec3(0.0, 1.0, 0.0)) * 0.60;
        ground = mix(ground, mist * ((0.5 - 0.5 * n.y) * 0.42), empty);
    }
    return sky + ground;
#endif
}

// ------------------------------------------------------------------------------------------------
// Block light: warm, with an inverse-square core and a long soft tail (so rooms read as lit, not spotted)
// ------------------------------------------------------------------------------------------------
vec3 blockLightHued(float l, vec3 hue, float known) {
    if (l <= 0.0) return vec3(0.0);
    float d = (1.0 - l) * 15.0;                              // blocks away from a level-15 source
    float core = 1.0 / (1.0 + d * d * 0.55);
    // (a lamp makes a pool of light, and beyond the pool it is night: a street lit evenly from end to end looks like day with a brown filter)
    float tail = l * l * l * 0.080;
    float i = (core * core * 2.8 + core * 0.42 + tail) * BLOCKLIGHT_BRIGHTNESS;
    // (on a rainy day a lamp is a warm spot under itself, no more: there is ten times its light everywhere)
    i *= 1.0 - 0.52 * rainStrength * gDayFactor;
    // close to the flame the light is pale yellow, it reddens as it thins out (like a real flame's glow)
    vec3 warm = mix(vec3(1.0, 0.46, 0.16), vec3(1.0, 0.73, 0.43), saturate(core * 1.6));
    vec3 col = mix(vec3(1.0, 0.93, 0.85), warm, BLOCKLIGHT_WARMTH);
    if (known > 0.0) {
        // the colour of the lamps that light this spot, a little paler where the lamp is right there;
        // deep reds and blues look dim for their energy: help them half the way
        vec3 h = mix(hue, vec3(1.0), 0.24 * saturate(core * 1.6));
        h *= sqrt(0.60 / max(luminance(h), 0.08));
        col = mix(col, h, known);
    }
    return col * i;
}
// p: camera-relative position, n: the direction the surface faces (0 in mid-air)
vec3 blockLightAt(float l, vec3 p, vec3 n) {
#ifdef VOXEL_LIGHT
    if (l <= 0.0) return vec3(0.0);
    float known;
    vec3 hue = voxelLightHue(p, n, known);
    return blockLightHued(l, hue, known);
#else
    return blockLightHued(l, vec3(1.0), 0.0);
#endif
}

#ifndef COVER_FALL
#define COVER_FALL 0.40
#endif
// how much of the sky a point sees, from the vanilla sky light value
float skyVisibility(float skyLight) {
#ifdef WORLD_END
    return 1.0;                                         // (the game keeps no account of it there)
#endif
    // (each block further in under a roof or a tree takes a quarter of it: what is under cover is dark, and the way in is a slope from light to dark)
    return exp2((skyLight - 1.0) * 15.0 * COVER_FALL) * smoothstep(0.0, 0.25, skyLight);
}

// A rough matt surface: earth, stone, bark, wool. It does not dim with the cosine as a smooth one does. Its facets that face the
// light are seen most when the light comes from behind the eye, so it is flatter and brighter then, and darker against the light
// (Oren-Nayar, in the form of Fujii). sigma: the spread of its facets, in radians
float roughDiffuse(vec3 N, vec3 L, vec3 V, float sigma) {
    float NoL = dot(N, L), NoV = saturate(dot(N, V));
    float s2 = sigma * sigma;
    float A = 1.0 - 0.5 * s2 / (s2 + 0.33);
    float B = 0.45 * s2 / (s2 + 0.09);
    float sv = dot(L, V) - NoL * NoV;                   // sin(i) sin(r) cos(difference of azimuths)
    float t = sv > 0.0 ? max(max(NoL, NoV), 1e-3) : 1.0;
    return saturate(NoL) * max(A + B * sv / t, 0.0);
}

// Jimenez et al. multi-bounce AO approximation: bright surfaces brighten their own creases
vec3 multiBounceAO(float ao, vec3 albedo) {
    vec3 a = 2.0404 * albedo - 0.3324;
    vec3 b = -4.7951 * albedo + 0.6417;
    vec3 c = 2.7552 * albedo + 0.6903;
    return max(vec3(ao), ((ao * a + b) * ao + c) * ao);
}

// ------------------------------------------------------------------------------------------------
// GGX specular for the sun / moon disc
// ------------------------------------------------------------------------------------------------
float ggxD(float NoH, float a) {
    float a2 = a * a;
    float d = NoH * NoH * (a2 - 1.0) + 1.0;
    return a2 / (PI * d * d);
}
float ggxVisibility(float NoL, float NoV, float a) {
    float a2 = a * a;
    float gv = NoL * sqrt(NoV * NoV * (1.0 - a2) + a2);
    float gl = NoV * sqrt(NoL * NoL * (1.0 - a2) + a2);
    return 0.5 / max(gv + gl, 1e-5);
}
vec3 fresnelSchlick3(float c, vec3 f0) {
    return f0 + (1.0 - f0) * pow5(1.0 - saturate(c));
}
float roughnessFromSmoothness(float s) {
    float r = 1.0 - s;
    return max(r * r, 0.0025);
}
// radiance of the direct specular highlight for light of colour (irradiance/pi) lc
vec3 specularHighlight(vec3 N, vec3 V, vec3 L, vec3 f0, float alpha, vec3 lc) {
    float NoL = dot(N, L);
    if (NoL <= 0.0) return vec3(0.0);
    // the sun is a disc, not a point: widen the lobe a little so mirrors do not alias
    float a = max(alpha, 0.012);
    vec3 H = normalize(V + L);
    float NoH = saturate(dot(N, H));
    float NoV = max(dot(N, V), 0.05);
    float VoH = saturate(dot(V, H));
    float D = ggxD(NoH, a);
    float Vis = ggxVisibility(NoL, NoV, a);
    vec3 F = fresnelSchlick3(VoH, f0);
    return lc * PI * NoL * D * Vis * F;
}

#ifndef CROWN_SHAPE
#define CROWN_SHAPE 1.0
#endif
#ifndef NEG_FILL
#define NEG_FILL 0.40
#endif
#ifndef LEAF_GLOW
#define LEAF_GLOW 0.70
#endif
// (measured on the same trees from the same spot: the sunny side of a crown a hundred steps away was a third darker than one expects it, with the dark between the leaves as it should be)
#ifndef CROWN_SUN
#define CROWN_SUN 0.28
#endif
#ifndef NEEDLE_GLOW
#define NEEDLE_GLOW 0.48
#endif
#ifndef BLADE_GLOW
#define BLADE_GLOW 0.60
#endif
// ------------------------------------------------------------------------------------------------
// The shading function.  shadow.light = rgb direct visibility.
#ifndef AMID_WALL
#define AMID_WALL 3.2
#endif
#ifndef LAVA_HOLD
#define LAVA_HOLD 0.40
#endif
#ifndef LAVA_PALE
#define LAVA_PALE 0.30
#endif
#ifndef AMID_LAMP
#define AMID_LAMP 0.36
#endif
// Returns outgoing radiance (diffuse + direct specular + emission). Environment reflections are added
// later by the reflection pass.
// ------------------------------------------------------------------------------------------------
// How much of the last shaded surface's light came from lamps (0..1). Travels in the alpha of colortex0
// to the final pass, where night vision turns moonlit things blue and grey but leaves lamplight alone.
float gLampShare = 0.0;

#if DEBUG_VIEW > 0
vec3 gDbgDirect, gDbgIndirect, gDbgShadow;      // (see DEBUG_VIEW)
#endif
vec3 shadeSurface(Surface s, LightEnv env, ShadowInfo shadow, float cloudSh) {
    vec3 N = s.normal;
    vec3 L = env.lightDir;
    // A tuft of grass is a bundle of blades pointing every which way, not two crossed cards: lit like
    // the ground it grows from, plus whatever the sun pushes through it.
    // (ivy lies flat on its wall and is lit like it, a little from above)
    bool tuft = s.material >= MAT_PLANT && s.material <= MAT_STEM && s.material != MAT_VINE;
    if (s.material == MAT_VINE) N = normalize(mix(N, vec3(0.0, 1.0, 0.0), 0.30));
    // (a blade that is geometry of its own - it says its ground is level - may keep more of the way it lies)
    vec3 Nblade = N;                                    // (the way the blade itself faces: its sheen goes by that)
    if (tuft) N = normalize(mix(N, vec3(0.0, 1.0, 0.0), s.flatNormal.y > 0.9 ? 0.42 : 0.82));
    float NoL = dot(N, L);
    vec3 fillUp = fillLight(env, vec3(0.0, 1.0, 0.0)), fillN = fillLight(env, N);       // (what the sky sheds on the ground, and on this face)
    bool metal = s.f0 >= 0.9;
    vec3 f0 = metal ? s.albedo : vec3(s.f0);
    // (a block of metal in this world is scratched and dull, not a mirror: it keeps some colour of its own,
    // or it would be a black hole in every room without a view of the sky)
    vec3 diffAlbedo = metal ? s.albedo * (s.material == MAT_METAL ? 0.42 : 0.14) : s.albedo;

    // ---- visibility of the direct light -----------------------------------------------------
    float skyVis = skyVisibility(s.skyLight);
    // beyond the shadow map: fall back on the sky light value (it knows about roofs and caves)
#ifdef NO_SKY_WORLD
    vec3 vis = mix(vec3(1.0), shadow.light, shadow.fade);
#else
    vec3 vis = mix(vec3(smoothstep(0.55, 0.95, s.skyLight) * shadow.beyond), shadow.light, shadow.fade);
    // While chunks are still loading the shadow map does not know the rock above a cave, and the sun would
    // shine right through it. Where the game says that no daylight comes in, none does.
    if (shadow.waterDepth <= 0.0) vis *= smoothstep(0.0, 0.10, s.skyLight);
#endif
    // The colour of the sun is the one the air leaves it (env.lightColor, from the transmittance of the atmosphere): warm white at
    // noon, gold as it sinks, red at the end. (A fixed yellow on top made noon look like the end of the afternoon)
    // A cloud in front of the sun takes away its disc, and with it every hard shadow; what it lets through comes down soft from the
    // whole of its underside. beam: how much of the disc is left, glow: the light the cloud passes on (see clouds.glsl)
    float beam = cloudBeam(cloudSh);
    float cloudGlow = max(cloudSh - beam, 0.0);
    vec3 lc = env.lightColor * SUN_STRENGTH * mix(1.9, 1.0, gDayFactor);           // (moonlight, a little more than there is)

    // light that crossed water: absorbed along the way, focused by the waves
    vec3 waterT = vec3(1.0);
    float underwater = 0.0;
    if (shadow.waterDepth > 0.0) {
        underwater = 1.0;
        // (at the surface the light bends down: under water the sun is never lower than forty degrees, so its way to the floor is shorter than the straight line that
        // the shadow map measures, and by evening much shorter. That is what keeps the shallows warm and bright at sunset)
        float down = shadow.waterDepth * max(L.y, 0.02), cosW = sqrt(1.0 - (1.0 - L.y * L.y) / (WATER_IOR * WATER_IOR));
        waterT = waterTransmittance(down / cosW) * (1.0 - fresnelDielectric(max(L.y, 0.02), WATER_IOR));
        vec3 Lw = normalize(vec3(L.xz / WATER_IOR, cosW)).xzy;
        vec2 surfXZ = waterCoord(s.pos + Lw * (down / cosW));
        waterT *= waterCaustics(surfXZ, gTime, down);
    }
    lc *= waterT;
    // (what soaks through a cloud has been from drop to drop until it forgot the sun: it comes down in the colour of the sky, and the land under a cloud
    // is cool. In the colour of the sun it made a lukewarm light, the same on every side, neither sun nor shade)
    vec3 lcGlow = lc * cloudGlow;
#ifndef NO_SKY_WORLD
    {
        vec3 up = fillUp;
        lcGlow = mix(lcGlow, up * (luminance(lcGlow) / max(luminance(up), 1e-6)), 0.80 * gDayFactor);
    }
#endif
    lc *= beam;

    // (no paint is without the other colours: even a pure orange sends back a twentieth of the blue that falls on it. Blocks that have none at all are neon)
    s.albedo = max(s.albedo, vec3(0.05 * maxOf(s.albedo)));
    // ---- direct diffuse ----------------------------------------------------------------------
    float wrap = 0.35 * s.sss;
    float lambert = saturate((NoL + wrap) / (1.0 + wrap));
#ifdef ROUGH_DIFFUSE
    if (s.sss <= 0.0 && !metal && underwater <= 0.0) lambert = roughDiffuse(N, L, s.view, mix(0.45, 0.20, saturate(s.smoothness * 1.6)));
#endif
    // (in a tuft the bent normal hides which side of a blade the eye has in front of it: looking towards the sun it sees the faces
    // in their own shade, lit only by what comes through them. That is what makes a backlit meadow glow green and gold instead
    // of shining white)
    if (tuft) lambert *= mix(1.0, 0.30, smoothstep(-0.10, 0.80, dot(-s.view, L)));
    vec3 direct = lc * vis * lambert;

    vec3 transmitted = vec3(0.0);
    // Against a low sun a crown is a shape: a dark heart with a burning rim. The eye has narrowed for the bright air around it, and it is this black that makes the air shine
    float against = s.material == MAT_LEAVES || s.material == MAT_VINE ? CROWN_SHAPE * smoothstep(0.10, 0.72, dot(-s.view, L)) * (1.0 - smoothstep(0.36, 0.78, L.y)) : 0.0;
    // The sunny side of a crown is a thousand small mirrors and lamps, one behind the other: what the first leaf does not send back the next one does. Close by one sees each of them; from further off
    // they are one bright thing, and the gaps between them must not count for more than the leaves
    if (s.material == MAT_LEAVES || s.material == MAT_VINE) direct *= 1.0 + CROWN_SUN * mix(0.35, 1.0, smoothstep(16.0, 64.0, length(s.pos))) * (1.0 - against) * gDayFactor * (1.0 - rainStrength);
#ifdef SUBSURFACE_SCATTERING
    if (s.sss > 0.0) {
        // Light coming through the leaf. It casts no hard shadow, it only dims with the amount of
        // foliage in the way; it has lost what the pigment absorbs, so it is purer in colour (and a
        // little yellower) than the light the leaf reflects; and it keeps its direction, so leaves
        // between the eye and the sun light up.
        // (a crown is many leaves deep: the light that crosses a whole block of them is mostly gone, and its shaded side stays dark. But the outermost ones
        // have nothing in front of them but themselves: against the sun they light up, all along the edge of the crown, around a dark heart)
        bool crownLeaf = s.material == MAT_LEAVES;
        float through = shadow.blockerDepth < 0.0 ? 1.0 : (crownLeaf ? exp(-max(shadow.blockerDepth - 0.45, 0.0) * mix(2.3, 4.6, against)) : exp(-shadow.blockerDepth * mix(1.9, s.material >= MAT_PLANT && s.material <= MAT_PLANT_UPPER ? 1.35 : 0.44, s.sss)));
        // (that much for leaves in front of leaves. A wall lets nothing through: at its foot the lawn is dark)
        if (shadow.blockerDepth >= 0.0) through *= shadow.leafy;
        // (far away nobody counts the leaves in between: a crown simply is darker on the side it turns away)
        vec3 visFar = vis * mix(0.26, 1.0, smoothstep(-0.25, 0.60, NoL));
        vec3 visT = mix(visFar, max(vis, vec3(through)), shadow.fade);
        float VoL = dot(-s.view, L);
        float forward = pow4(saturate(VoL * 0.5 + 0.5));
        float spread = saturate(0.62 - 0.55 * NoL);
        float mx = max(maxOf(s.albedo), 1e-3);
        // (a green leaf lets through a tenth to a quarter of the light, and what passes has been through its chlorophyll twice:
        // a pure yellow green. Seen against the sun it glows that colour; it does not turn white)
        // (that is the rule for green. Straw, petals, blossom have no chlorophyll to make them deeper: they glow in the colour they have. And a crown against an evening
        // sun is olive and old gold - most of its leaves are not young - where a pure yellow green would be a lamp)
        float fresh = (1.0 - smoothstep(0.72, 0.98, s.albedo.r / max(s.albedo.g, 1e-4)));
        vec3 pigment = pow(s.albedo / mx, vec3(mix(1.02, crownLeaf ? 1.30 : 1.10, fresh))) * vec3(1.00, 1.0, 0.86) * pow(mx, 0.62);
        // (grass is thinner than a leaf and full of straw: against a low sun a meadow is gold and olive, and only a pot plant is lime)
        if (!crownLeaf) pigment = mix(pigment, vec3(luminance(pigment)) * vec3(1.16, 0.98, 0.62), 0.30 * fresh);
        if (crownLeaf) pigment = mix(vec3(luminance(pigment)), pigment, 0.86) * vec3(1.09, 0.98, 0.94);
        bool frozen = s.material == MAT_SNOW || s.material == MAT_ICE;
        if (frozen) pigment = s.albedo * vec3(0.75, 0.9, 1.0);
        // (what comes out on the far side of a leaf is thrown mostly straight on: seen with the sun right behind it, it is a third as bright as a white wall
        // in that sun, and more yellow than the green it shows by day)
        // (a blade of grass stands upright: a low sun strikes it square on, while the ground beside it gets a quarter of that light. Against the sun a meadow
        // is therefore brighter than white paper lying in it would be)
        float ahead = sqr(forward);
        // (and what a thin leaf lets through goes on nearly straight: right beside the sun it blazes, ten degrees off half as much, thirty degrees off it is
        // a leaf in the light like any other. A lobe that narrow is what draws a seam of fire round a dark crown, where a broad one lights all of it a little)
        float off = max(1.0 - VoL, 0.0);
        float blaze = 0.95 * exp(-12.0 * off) + 1.30 * exp2(-26.0 * sqrt(off));
        // (a needle is as thick as it is wide, and next to no light comes through it: a fir against the sun is dark, with a bright rim, where a beech is a green lamp)
        float thin = crownLeaf && s.f0 < 0.025 ? NEEDLE_GLOW : 1.0;
        transmitted = lc * visT * pigment * s.sss * thin * ((crownLeaf ? 0.31 * (1.0 - 0.60 * against) : 0.40) * spread + (crownLeaf ? LEAF_GLOW * (0.42 * (1.0 - 0.60 * against) * ahead + blaze) * vec3(1.09, 1.0, 0.86)
                    : 0.46 * forward + (tuft ? BLADE_GLOW * (0.80 * ahead + 0.60 * blaze) * vec3(1.14, 1.0, 0.92) : vec3(0.0))));
        // (a lawn is many blades deep: what gets through the first is half gone before it reaches the eye. Straight against the sun it is the tips that shine)
        if (tuft && s.flatNormal.y > 0.9) transmitted *= mix(0.64, 0.92, ahead);
    }
#endif

    // ---- ambient: sky, clouds and ground bounce from the SH environment ------------------------
    float inHall = 1.0;                                  // (how much of its share of daylight a spot keeps in a hall, see below)
    // (moonless corners of the night are given more sky than they have: the eye would see it, and a film lights its nights with a big soft lamp from the side of the moon)
#ifndef NIGHT_FILL
#define NIGHT_FILL 2.3
#endif
    vec3 ambientGain = AMBIENT_STRENGTH * mix(NIGHT_FILL, mix(mix(1.00, 0.84, gGolden), 1.80, rainStrength * (1.0 - snowStorm)), gDayFactor) * gShadeTint;
    vec3 ambN = fillN * ambientGain;
    // (pink blossom in blue shade turns lilac, and a cherry tree stops being one: crowns of a colour of their own keep more of it)
    // (and most of the light in there has already been from petal to petal: it is pink itself)
    if (s.material == MAT_LEAVES && s.albedo.r > s.albedo.g * 1.08) {
        ambN = mix(ambN, luminance(ambN) * vec3(1.10, 0.96, 1.02), 0.62);
        ambN *= mix(vec3(1.0), s.albedo / max(luminance(s.albedo), 1e-3), 0.40);
    }
    if (s.sss > 0.0) ambN = mix(ambN, fillUp * ambientGain, 0.45 * s.sss);
    // (a crown of leaves is lit from all around and from within: the sky comes through its far side too)
    if (s.material == MAT_LEAVES || s.material == MAT_VINE) ambN *= 1.0 + mix(0.42, 0.18, gDayFactor) * (1.0 - smoothstep(0.10, 0.45, luminance(s.albedo)));
    ambN *= 1.0 - 0.42 * against;
    // (what gets into a crown from the sky is taken by the leaves at the top. Further down it is dim, and that is what makes it a round thing and not a
    // green board. The game counts the leaves above: a level of sky light each)
#ifndef NO_SKY_WORLD
    if (s.material == MAT_LEAVES && !s.traced) ambN *= mix(0.46, 1.10, smoothstep(0.62, 1.0, s.skyLight));
#endif
    // (white on white has no shape without its creases: snow keeps more of them than the physics says)
    bool snowy = s.material == MAT_SNOW;
    vec3 aoColor = multiBounceAO(snowy ? pow(s.ao, 1.7) : s.ao, diffAlbedo * (snowy ? 0.45 : 1.0));
#ifdef NO_SKY_WORLD
#ifdef WORLD_NETHER
    // (what does not look down on the sea, the sea does not light: under a roof of rock there is only what comes in from the side)
    ambN += lavaGlow(s.pos.y + cameraPosition.y) * sqr(0.62 - 0.38 * N.y) * mix(0.16, 1.0, lavaSight(s.pos + s.flatNormal * 0.6, 2.5));
#endif
    vec3 ambient = ambN * aoColor;
#else
    vec3 ambient = ambN * skyVis * aoColor;
    float hall = eyeIndoors() * gDayFactor * (1.0 - inCave);
    // (the rays have seen every whole block that stands in the way: what is left to the occlusion on the screen are the creases smaller than that)
    if (s.traced) {
        // (and the eye opens up in the shade of a street, more than it does for the picture as a whole)
        ambient = s.indirect * (ambientGain / gShadeTint) * mix(vec3(1.0), aoColor, 0.60) * TRACED_GAIN;
        // (In a hall the light comes from one hole, and the eye goes where it falls. Counted out, white walls hand it on into the last corner, and the whole room is as bright as
        // a studio: a camera, and a memory, keep the pool of light round the opening and lose the rest. The game knows how far in one is)
        if (hall > 0.01) {
            // (straight under the hole, in the well of light, stands what one is meant to look at. Out of doors the sky is open all round, and nothing needs that)
            float opened = luminance(s.indirect) / max(luminance(fillUp), 1e-5);
            float well = smoothstep(0.70, 1.0, s.skyLight) * (1.0 - smoothstep(0.35, 0.85, opened));
            inHall = mix(1.0, mix(0.13, 1.25, smoothstep(0.02, 0.82, s.skyLight)) * (1.0 + 0.95 * well), hall);
            // (under a roof: whoever looks out of a door sees the land as it is)
            inHall = mix(inHall, 1.0, smoothstep(0.80, 0.97, luminance(s.indirect) / max(luminance(fillN * gShadeTint), 1e-5)));
            ambient *= inHall;
        }
        // (a leaf is lit through its neighbours and from behind as well, and hands on what it does not swallow)
        if (s.material == MAT_LEAVES || s.material == MAT_VINE) ambient *= 1.38;
    }
#endif
#ifdef GRASS_3D
    // (in the shade the light comes from everywhere, and blades let it through and hand it on to each other)
    if (tuft) ambient *= 1.95;
#else
    if (tuft) ambient *= 1.0 - 0.22 * rainStrength;             // (blades shade each other; only the sun hides it)
#endif
#ifndef NO_SKY_WORLD
    // Negative fill. On a set a black cloth hangs on the side away from the sun and takes the light that comes back from the ground: only then has a face, a trunk, a wall a dark side, and before
    // bright air it becomes a shape. (Upright and solid things only: leaves and grass have a depth of their own)
    if (s.sss < 0.05 && !tuft) ambient *= 1.0 - NEG_FILL * gDayFactor * (1.0 - rainStrength) * (1.0 - inCave) * smoothstep(0.04, 0.20, gSunDir.y) * (1.0 - smoothstep(-0.50, 0.12, dot(N, gSunDir))) * (1.0 - smoothstep(0.35, 0.80, abs(N.y)));      // (the sun itself, not whatever casts the shadows: at sunset that jumps to the moon)
#endif
    // the light of the cloud overhead: from above, on whatever faces up most, and as far as the sky reaches in
    ambient += lcGlow * (max(L.y, 0.0) * (0.5 + 0.5 * N.y)) * skyVis * aoColor;
    if (underwater > 0.0) ambient *= exp(-WATER_EXT * shadow.waterDepth * max(L.y, 0.2));

    // ---- block light ----------------------------------------------------------------------------
    vec3 block = blockLightAt(s.blockLight, s.pos, s.flatNormal) * mix(vec3(1.0), aoColor, 0.75);
#ifdef HANDHELD_LIGHT
    float held = float(max(heldBlockLightValue, heldBlockLightValue2)) / 15.0;
    if (held > 0.0) {
        float dist = length(s.pos);
        float hl = saturate(held - dist / 15.0);
        float facing = saturate(dot(N, s.view) * 0.6 + 0.4);
        int item = heldBlockLightValue >= heldBlockLightValue2 ? heldItemId : heldItemId2;
#ifdef VOXEL_LIGHT
        vec3 heldHue = blockLightHued(hl, heldLightColor(item), 1.0);
#else
        vec3 heldHue = blockLightHued(hl, vec3(1.0), 0.0);                                   // (no coloured light: not in the hand either)
#endif
        block += heldHue * facing * mix(vec3(1.0), aoColor, 0.5);
    }
#endif

    // (a lamp matters more when the day is dark: nights, and the gloom of a storm)
    block *= mix(1.35, 1.0 + 5.5 * rainSeen, gDayFactor);
    // How much of the day there is here. The game lets the light of the sky run in under a roof for fourteen blocks: by its account it is as bright in a covered lane, in a porch, in a garage as in the
    // field before it. The rays know better: they have counted what really comes in
    float dayHere = s.skyLight;
#ifndef NO_SKY_WORLD
    if (s.traced) dayHere *= mix(0.40, 1.0, smoothstep(0.03, 0.50, luminance(s.indirect) / max(luminance(fillUp), 1e-5)));
#endif
    // (where no daylight comes, a lamp is worth the same at noon as at midnight; in a hall that has both it is the warm one of the two)
    // (and in a covered lane, under an awning, in a gateway: there it hangs in the shade, and the shade is what it is hung for. It counted for nothing as soon as a little of the sky looked in)
    block *= 1.0 + mix(2.4, 0.35, inCave) * gDayFactor * (1.0 - smoothstep(0.12, 0.86, dayHere));
    // (out of doors by day a lamp lights nothing: the sky does it a thousand times better. In a room it counts, by night it counts, in the street at noon
    // one only sees that it is on)
    block *= mix(1.0, 0.22, gDayFactor * smoothstep(0.02, 0.30, gSunDir.y) * (1.0 - rainStrength) * sqr(dayHere));
    // Right next to a lamp the eye adapts on the spot: without that, at night exposure, everything
    // within two blocks of a torch would be burnt to plain white.
    block /= 1.0 + maxOf(block) * stateFetch(STATE_EXPOSURE).r * mix(1.0 / 8.0, 1.0 / AMID_WALL, amidLamps());
    if (s.material == MAT_LAVA) block = vec3(0.0);
    block *= 1.0 - 0.9 * s.emission;             // (what glows by itself is not lit by its own light again)

    // ---- never fully black: the eye adapts, caves keep a breath of cool light --------------------
    vec3 minLight = vec3(0.60, 0.72, 1.0) * 0.0042 * MIN_LIGHT * aoColor;
    minLight += vec3(0.55, 0.75, 1.0) * 0.16 * nightVision;
    // lightning floods everything under the sky with cold light for an instant, from where it struck
    if (gStrike > 0.01) {
        vec3 sd = gStrikePos - s.pos;
        float sr = length(sd);
        float facing = saturate(dot(N, sd / max(sr, 1.0)) * 0.8 + 0.2);
#ifdef WORLD_NETHER
        // (it strikes in the open: a closed room of netherrack is not lit by it)
        ambient += HELL_STRIKE * gStrikeLand * aoColor * (0.05 + 1.5 * facing / (1.0 + sqr(sr / 62.0))) * mix(0.06, 1.0, lavaSight(s.pos + s.flatNormal * 0.6, 2.5));
#else
        ambient += STRIKE_COLOR * gStrikeLand * skyVis * aoColor * (0.16 + 2.4 * facing / (1.0 + sqr(sr / 330.0)));
#endif
    }

    vec3 bounced = s.traced ? vec3(0.0) : s.indirect * INDIRECT_STRENGTH * mix(1.0, s.ao, 0.5);
#ifndef NO_SKY_WORLD
    // (melt swallows what falls on it from outside, and shines by itself: in full sun it was as pale as sand)
    float lavaDay = smoothstep(0.15, 0.45, gDayFactor);
    if (s.material == MAT_LAVA) diffAlbedo *= mix(1.0, LAVA_PALE, lavaDay);
#endif
    vec3 color = diffAlbedo * (direct + ambient + block + minLight + bounced) + transmitted;
#if DEBUG_VIEW > 0
    gDbgDirect = direct + transmitted / max(diffAlbedo, vec3(0.02));
    gDbgIndirect = ambient + block + minLight + bounced;
    gDbgShadow = vec3(maxOf(vis), beam, saturate(NoL));
#endif

    gLampShare = saturate(luminance(diffAlbedo * block) / max(luminance(color), 1e-7));
    gLampShare = max(gLampShare, s.emission);

    // ---- direct specular --------------------------------------------------------------------------
    float alpha = roughnessFromSmoothness(s.smoothness);
    if (s.smoothness > 0.02) {
        float gloss = metal ? 1.0 : smoothstep(0.02, 0.35, s.smoothness);
        // (a cloud that hides the sun hides its mirror image too, however much light it lets through)
        // (a blade shines with its own face, not with the bent normal of the tuft: against the sun a few of them catch it, the
        // whole meadow does not turn into a wet mirror)
        vec3 Ns = tuft ? (dot(Nblade, s.view) < 0.0 ? -Nblade : Nblade) : N;
        // (and the wax on it is thin: its sheen takes on the green under it. White glints all over a lawn against the light are no silk, they are salt)
        // (the same goes for a leaf in a crown: a whole leaf that turns white is one cut out of paper. It is the rain that makes them shine)
        vec3 wax = tuft ? 0.42 * mix(vec3(1.0), diffAlbedo / max(maxOf(diffAlbedo), 1e-3), 0.72) : vec3(1.0);
        if (s.material == MAT_LEAVES || s.material == MAT_VINE) wax = mix(0.20 * mix(vec3(1.0), diffAlbedo / max(maxOf(diffAlbedo), 1e-3), 0.72), vec3(0.75), soak);
        color += specularHighlight(Ns, s.view, L, f0, alpha, lc * vis) * gloss * wax;
    }

#ifndef NO_SKY_WORLD
    // ---- the sky on things that are no mirrors ----------------------------------------------------
    // Everything rough is a mirror broken to splinters. Seen from the front it gives back four hundredths of the sky, seen along its face five times as much: the
    // lawn turns to silver towards the far end, the rim of a crown pales against the wood behind it, a street goes light where it runs away from the eye, and
    // shade is never dead. (what is smoother than this shows a picture of what it mirrors: composite_water.glsl)
    if (!metal && s.smoothness < 0.45 && underwater <= 0.0 && s.emission < 0.5) {
        vec3 Ns = tuft ? normalize(mix(dot(Nblade, s.view) < 0.0 ? -Nblade : Nblade, vec3(0.0, 1.0, 0.0), 0.45)) : N;
        float nv = saturate(dot(Ns, s.view));
        vec3 R = reflect(-s.view, Ns);
        vec3 seen = shRadiance(env.ambient, R) * gShadeTint;
        // (and how much of that sky is open from here: the rays that lit this spot know)
        float open = s.traced ? saturate(luminance(s.indirect) / max(luminance(fillN), 1e-6)) : skyVis;
        // (in a hall that sky is as far away as the rest of the daylight: with it the bricks of a dark ceiling shone, and the smooth slabs between them did not)
        color += seen * aoColor * (open * inHall * SKY_SHEEN * (s.sss > 0.0 ? 0.55 : 0.85) * (0.03 + 0.21 * pow5(1.0 - nv)));
    }
#endif

    // ---- snow, ice and sand glitter: here and there a crystal happens to face just the right way --
    if ((s.material == MAT_SNOW || s.material == MAT_ICE || s.material == MAT_SAND) && luminance(lc * vis) > 0.001) {
        float dist = length(s.pos);
        float near = 1.0 - smoothstep(18.0, 46.0, dist);
        if (near > 0.0) {
            // crystals live on a world-space grid that coarsens with distance so that they stay about a pixel wide
            float lod = exp2(floor(log2(max(dist, 1.5) / 3.0) + 0.5));
            vec3 cell = floor((fract(cameraPositionFract + s.pos) + vec3(((cameraPositionInt + 2048) & 4095) - 2048 + ivec3(floor(cameraPositionFract + s.pos)))) * 42.0 / max(lod, 0.5));
            vec3 hr = hash33(cell);
            vec3 cn = normalize(N + (hr - 0.5) * 1.5);
            float g = pow(saturate(dot(cn, normalize(s.view + L))), 900.0);
            float amount = s.material == MAT_SAND ? 0.09 : 1.0;            // (dry sand has a grain that flashes here and there, it is not frost)
            color += lc * vis * g * step(0.55, hr.z) * near * amount * 26.0;
        }
    }

    // ---- emission -----------------------------------------------------------------------------------
    if (s.emission > 0.0) {
        vec3 e = s.albedo * (0.6 + 0.4 * s.albedo / max(maxOf(s.albedo), 1e-3));
        // bright in whatever state the eye is in, but never a hole burnt into the picture
        float gain = min(6.5, 5.5 / max(stateFetch(STATE_EXPOSURE).r, 0.25));
        // (pale lamps reach white long before flames do: hold them back, or their texture is gone)
        gain /= 1.0 + (s.material == MAT_GLOW_FULL || s.material == MAT_GLOW_PARTIAL ? 2.6 : 0.5) * luminance(s.albedo);
        // (once the eye is used to them, lamps have a colour: a sign behind coloured glass was a white one)
        float held = mix(1.0, AMID_LAMP, amidLamps());
#ifndef NO_SKY_WORLD
        // (and lava has its own by day as well. On the edge of white it was a pale salmon, and nothing was to be seen of its streams. By night it stays as bright as it is until the eye has got
        // used to it: held back from the start it would leave the picture dark, and the eye would open until the air over it was pink milk)
        if (s.material == MAT_LAVA) held = min(held, mix(1.0, LAVA_HOLD, lavaDay));
#endif
        gain *= held;
        color += e * s.emission * gain * EMISSIVE_STRENGTH;
    }
    return color;
}

#endif // STAGE_FRAGMENT
#endif // ALV_LIGHTING

#version 460 core
#include <flutter/runtime_effect.glsl>

// Unified Glasmio iOS 27 Liquid Glass shader (Flutter GLSL).
// Calibrated to match NEORUAA/Glasmio + iOS 27 bright crystal optics:
// - Dual-ray circular lens refraction (inner inward ray + outer edge-wrap ray)
//   plus 7-band spectral chromatic dispersion strictly along the curved bevel.
// - Spatially separated face response: interior keeps Apple AIR luminance lift
//   so black text/icons stay crisp even over pitch-black thumbnails, while the
//   outer curved bevel stays high-clarity & vivid so refraction visibly bends.
// - Clean NativeGlassEdges hairline grazing contrast + delicate Gaussian inner
//   thickness ring + NativeVibrantColorMatrix diagonal specular catchlights
//   (zero muddy grey outline or milky white plastic washout).
// - Single-SDF polynomial smooth-union smin for BottomNavigationContact fusion.

// Slot 0, 1: surface logical size (width, height).
uniform vec2 uSize;
// Slot 2, 3: offset of surface top-left inside captured backdrop (logical px).
uniform vec2 uCaptureOrigin;
// Slot 4, 5: logical size of captured backdrop (width, height).
uniform vec2 uCaptureSize;
// Slot 6: continuous corner radius in logical px.
uniform float uCornerRadius;
// Slot 7: 0.0 for light mode, 1.0 for dark mode.
uniform float uDark;
// Slot 8: 0.0..1.0 press/interaction highlight boost.
uniform float uPressProgress;
// Slot 9: device pixel ratio for crisp SDF anti-aliasing.
uniform float uDpr;
// Slot 10..13: (saturation, blackPoint, whitePoint, faceFillAlpha).
uniform vec4 uMaterialParams;
// Slot 14..17: (luminanceRollOff, rimFrostMin, interiorFrostMax, refractionScale).
uniform vec4 uOpticalParams;
// Slot 18..21: prominent semantic tint (r, g, b, opacity).
uniform vec4 uTintColor;
// Slot 22..25: optional primary capsule (cx, cy, width, height) in logical px.
uniform vec4 uPrimaryCapsule;
// Slot 26..29: optional secondary capsule (cx, cy, width, height) in logical px.
uniform vec4 uSecondaryCapsule;
// Slot 30: polynomial smooth-union radius k in logical px (0.0 = separate).
uniform float uUnionSmoothness;

// Sampler 0: crisp unblurred opaque backdrop behind the glass surface.
uniform sampler2D uBackdropSharp;
// Sampler 1: preset-calibrated frosted opaque backdrop for glossy refraction.
uniform sampler2D uBackdropBlur;

out vec4 fragColor;

vec2 safeNormal(vec2 v) {
    return v / max(length(v), 0.000001);
}

// iOS 27 AIR supercircle_sdf (uniform continuous corner radius).
vec3 nativeGlassCapsuleField(vec2 p, vec2 size, float rawRadius) {
    vec2 halfExtent = size * 0.5;
    vec2 local = p - halfExtent;
    float radius = clamp(rawRadius, 0.001, min(halfExtent.x, halfExtent.y));

    float expandedRadius = radius * 1.5286649465560913;
    vec2 curvature = clamp(
        2.8915570351735034 - 1.4457785175867517 * (halfExtent * 2.0) / expandedRadius,
        0.0,
        1.0
    );
    float baseRadius = mix(expandedRadius, radius, max(curvature.x, curvature.y));
    vec2 edge = abs(local) - halfExtent;
    vec2 circle = edge + baseRadius;
    float interior = min(max(circle.x, circle.y), 0.0);

    vec2 z = max((edge + expandedRadius) / expandedRadius, 0.0);
    float largest = max(z.x, z.y);
    float t = largest > 0.0 ? clamp(min(z.x, z.y) / largest, 0.0, 1.0) : 0.0;
    float d = length(z);
    float polynomial = ((((-0.926054 * t + 3.15601) * t - 3.64122) * t +
        1.26803) * t + 0.268531) * t * t;
    float raw = d + 1.0 - 1.0 / max(1.0 - polynomial * clamp(d, 0.0, 1.0), 0.0001);
    float alternate = 0.3458344340324402 +
        0.6541655659675598 * length(max(1.5286649465560913 * z - 0.528665, 0.0));
    float weight = clamp((z.y > z.x ? 1.0 : -1.0) * (t - 1.0) + 0.5, 0.0, 1.0);
    float corrected = mix(
        mix(raw, alternate, curvature.x),
        mix(raw, alternate, curvature.y),
        weight
    );
    float dist = interior + expandedRadius * (corrected - 1.0);

    vec2 positiveNormal = safeNormal(max(circle, 0.0));
    if (positiveNormal.x + positiveNormal.y <= 0.0) {
        positiveNormal = circle.x > circle.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    }
    vec2 normal = positiveNormal * vec2(local.x < 0.0 ? -1.0 : 1.0, local.y < 0.0 ? -1.0 : 1.0);
    return vec3(dist, safeNormal(normal));
}

// Single capsule or dual-capsule smooth-union SDF + exact gradient normal.
vec4 evaluateGlassField(vec2 p) {
    bool hasPrimary = uPrimaryCapsule.z > 0.5 && uPrimaryCapsule.w > 0.5;
    vec2 cA = hasPrimary ? uPrimaryCapsule.xy : uSize * 0.5;
    vec2 sA = hasPrimary ? uPrimaryCapsule.zw : uSize;
    float rA = min(uCornerRadius, min(sA.x, sA.y) * 0.5);
    vec3 fA = nativeGlassCapsuleField(p - (cA - sA * 0.5), sA, rA);

    bool hasSecondary = uSecondaryCapsule.z > 0.5 && uSecondaryCapsule.w > 0.5;
    if (!hasSecondary) {
        return vec4(fA, 1.0);
    }

    vec2 cB = uSecondaryCapsule.xy;
    vec2 sB = uSecondaryCapsule.zw;
    float rB = min(uCornerRadius, min(sB.x, sB.y) * 0.5);
    vec3 fB = nativeGlassCapsuleField(p - (cB - sB * 0.5), sB, rB);

    float k = max(uUnionSmoothness, 0.0);
    if (k <= 0.001) {
        return fA.x <= fB.x ? vec4(fA, 1.0) : vec4(fB, 1.0);
    }

    float h = clamp(0.5 + 0.5 * (fB.x - fA.x) / k, 0.0, 1.0);
    float sd = mix(fB.x, fA.x, h) - k * h * (1.0 - h);
    vec2 rawN = mix(fB.yz, fA.yz, h);
    float nLen = length(rawN);
    vec2 n = nLen > 0.001 ? rawN / nLen : (fA.x <= fB.x ? fA.yz : fB.yz);
    float saddle = clamp(nLen / 0.25, 0.0, 1.0);
    return vec4(sd, n, saddle);
}

// Glasmio NativeGlassEdges.kt Gaussian tail approximation.
float nativeGaussianTail(float value) {
    float x = clamp(value, -2.0, 2.0);
    float q = x * x;
    return (((0.00295448 * q - 0.03445430) * q + 0.168213) * q - 0.560546) * x + 0.5;
}

float nativeHighlightStrip(float depth, float height, float curvature, float aa) {
    float u = clamp(depth / max(height, 0.000001), 0.0, 1.0);
    float profile = mix(u < 1.0 ? 1.0 : 0.0, 1.0 - u, curvature);
    return profile * clamp(depth / aa + 0.5, 0.0, 1.0)
        * clamp((height - depth) / aa + 0.5, 0.0, 1.0);
}

float nativeHighlightAngular(float alignment, float threshold) {
    return clamp((alignment - threshold) / max(1.0 - threshold, 0.000001), 0.0, 1.0);
}

float nativeHighlightBias(float coverage, float bias) {
    return coverage / max(1.0 + bias * (1.0 - coverage), 0.000001);
}

// Glasmio NativeGlassRefraction.kt circular lens displacement profile.
float nativeGlassDisplacement(float signedDistance, float inverseHeight, float signedAmount) {
    float u = clamp(-signedDistance * inverseHeight, 0.0, 1.0);
    return signedAmount * (1.0 - sqrt(clamp(u * (2.0 - u), 0.0, 1.0)));
}

vec2 toBackdropUv(vec2 logicalPos) {
    vec2 safeCap = max(uCaptureSize, vec2(1.0));
    vec2 uv = (logicalPos + uCaptureOrigin) / safeCap;
    vec2 margin = vec2(0.5) / safeCap;
    return clamp(uv, margin, vec2(1.0) - margin);
}

vec3 sampleSharp(vec2 logicalPos) {
    vec4 s = texture(uBackdropSharp, toBackdropUv(logicalPos));
    return s.rgb / max(s.a, 0.00001);
}

vec3 sampleBlur(vec2 logicalPos) {
    vec4 s = texture(uBackdropBlur, toBackdropUv(logicalPos));
    return s.rgb / max(s.a, 0.00001);
}

// Glasmio 7-band spectral chromatic aberration on the blurred optical buffer.
vec3 sampleSpectralBlur(vec2 coord, vec2 delta) {
    if (dot(delta, delta) <= 0.04) {
        return sampleBlur(coord);
    }
    vec3 result = vec3(0.0);
    for (int band = 0; band < 7; ++band) {
        float offset = (3.0 - float(band)) * (1.0 / 3.0);
        vec3 s = sampleBlur(coord + delta * offset);
        float rw = max(1.0 - float(band) * (1.0 / 3.0), 0.0) * 0.5;
        float gw = max(1.0 - abs(float(band) - 3.0) * (1.0 / 3.0), 0.0) * (1.0 / 3.0);
        float bw = max(1.0 - float(6 - band) * (1.0 / 3.0), 0.0) * 0.5;
        result += vec3(s.r * rw, s.g * gw, s.b * bw);
    }
    return result;
}

// Glasmio NativeVibrantColorMatrix.RegularHighlight.
vec3 applyVibrantHighlight(vec3 backdrop) {
    vec3 v = vec3(
        1.1202 * backdrop.r - 0.1894 * backdrop.g - 0.0190 * backdrop.b + 0.1471,
        -0.0563 * backdrop.r + 0.9871 * backdrop.g - 0.0191 * backdrop.b + 0.1471,
        -0.0563 * backdrop.r - 0.1893 * backdrop.g + 1.1574 * backdrop.b + 0.1471
    );
    return clamp(v, 0.0, 1.0);
}

void main() {
    vec2 p = FlutterFragCoord().xy;
    vec4 field = evaluateGlassField(p);
    float sd = field.x;
    vec2 n = field.yz;
    float saddle = field.w;

    float dpr = max(uDpr, 1.0);
    float aa = max((abs(n.x) + abs(n.y)) / dpr, 0.36);
    float coverage = clamp(0.5 - sd / aa, 0.0, 1.0);
    if (coverage <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float dark = clamp(uDark, 0.0, 1.0);
    float depth = max(-sd, 0.0);
    float extent = max(min(uSize.x, uSize.y), 24.0);
    float refractScale = clamp(uOpticalParams.w, 0.0, 1.0) * saddle;

    // 1. Dual-zone iOS 26/27 optical refraction:
    //    - Interior face: 100% silky Gaussian frost (zero sharp text ghosting or muddiness).
    //    - Curved outer bevel (0..11dp): crisp circular lens refraction + subtle spectral shimmer.
    float innerH = min(extent * 0.22, 13.0);
    float innerA = min(extent * 0.30, 17.0) * refractScale;
    float dIn = nativeGlassDisplacement(sd, 1.0 / innerH, innerA);
    vec2 innerPos = p - n * dIn;

    vec2 prismDelta = n * (dIn * 0.09);
    vec3 innerBlur = sampleSpectralBlur(innerPos, prismDelta);
    vec3 innerSharp = sampleSharp(innerPos);

    float rimMask = 1.0 - smoothstep(0.0, innerH * 0.78, depth);
    float frostMix = mix(uOpticalParams.z, uOpticalParams.y, rimMask);
    vec3 color = mix(innerSharp, innerBlur, frostMix);

    float outerH = max(10.0, extent * 0.16);
    float outerA = min(extent * 0.18, 10.0) * refractScale;
    float dOut = nativeGlassDisplacement(sd, 1.0 / outerH, outerA);
    if (dOut > 0.05 && depth < 4.5) {
        vec3 outerSample = sampleBlur(p + n * dOut);
        float outerWeight = (1.0 - smoothstep(0.0, 3.6, depth)) * 0.38 * refractScale;
        color = mix(color, outerSample, outerWeight);
    }

    // 2. Clean, luminous iOS 26/27 QuartzCore AIR tone mapping:
    //    - Light mode: preserves vibrant pastel translucency over colorful covers while
    //      smoothly lifting pitch-black areas into airy frosted crystal (never dirty grey).
    //    - Dark mode: applies true maxLuma ceiling compression over bright white cards
    //      and blends into sleek translucent obsidian so white/pink icons pop cleanly.
    float sat = uMaterialParams.x;
    float interiorMask = smoothstep(1.5, 10.5, depth);
    float rimScale = mix(0.45, 1.0, interiorMask);
    float blackPt = mix(uMaterialParams.y * rimScale, uMaterialParams.y, dark);
    float whitePt = uMaterialParams.z;
    float faceFillAlpha = mix(uMaterialParams.w * rimScale, uMaterialParams.w, dark);
    float lumRollOff = clamp(uOpticalParams.x, 0.0, 0.92);

    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    vec3 vivid = clamp(vec3(lum) + (color - vec3(lum)) * sat, 0.0, 1.0);
    if (dark < 0.5) {
        // Lift luminance cleanly into airy crystal range while retaining vivid hue glow.
        float mappedLum = clamp(lum * (whitePt - blackPt) + blackPt, 0.0, 1.0);
        float chromaKeep = mix(0.88, 0.64, interiorMask);
        color = clamp(vec3(mappedLum) + (vivid - vec3(lum)) * chromaKeep, 0.0, 1.0);
        float shadowKnee = pow(clamp(1.0 - lum, 0.0, 1.0), 2.0) * 0.09 * interiorMask;
        color = clamp(color + vec3(shadowKnee), 0.0, 1.0);
        color = mix(color, vec3(0.985, 0.988, 1.0), faceFillAlpha);
    } else {
        // Dark obsidian maxLuma compression: prevents white cards from glaring behind icons.
        float maxLuma = clamp(1.0 - lumRollOff, 0.18, 0.85);
        float compressedLum = (lum * maxLuma) / max(lum + maxLuma * 0.60, 0.0001);
        float lumRatio = lum > 0.001 ? compressedLum / lum : 0.0;
        color = clamp(vivid * lumRatio, 0.0, 1.0);
        float dLum = dot(color, vec3(0.2126, 0.7152, 0.0722));
        float liftedLum = clamp(dLum * (whitePt - blackPt) + blackPt, 0.0, 1.0);
        color = clamp(vec3(liftedLum) + (color - vec3(dLum)) * 0.92, 0.0, 1.0);
        color = mix(color, vec3(0.095, 0.098, 0.118), faceFillAlpha);
    }

    // Optional prominent semantic tint (Glasmio GlassEmphasis.Prominent).
    if (uTintColor.a > 0.001) {
        color = mix(color, uTintColor.rgb, clamp(uTintColor.a, 0.0, 1.0));
    }

    // 3. Whisper-clean glass thickness contour (no smoky grey smudge around light glass).
    float shiftedSd = evaluateGlassField(p - vec2(0.0, 6.0)).x;
    float ringA = shiftedSd / 5.0 * 0.70710678;
    float ringB = (shiftedSd + 3.5) / 5.0 * 0.70710678;
    float innerRing = clamp(nativeGaussianTail(ringA) - nativeGaussianTail(ringB), 0.0, 1.0)
        * mix(0.014, 0.048, dark);
    color *= (1.0 - innerRing);

    // Convex crystal caustic: luminous upper-left sheen + feather-light lower-right depth.
    vec2 keyDir = normalize(vec2(-0.52, -0.85));
    float align = dot(n, keyDir);
    float bevelCurve = rimMask * rimMask;
    float shadowSide = clamp(-align, 0.0, 1.0);
    color *= 1.0 - bevelCurve * shadowSide * mix(0.015, 0.055, dark);
    color = mix(color, vec3(1.0), bevelCurve * max(align, 0.0) * mix(0.32, 0.20, dark));

    // 4. Clean razor-fine glass edge definition (zero dark muddy cap grazing).
    float innerEdge = nativeHighlightStrip(depth, 1.05, 0.55, aa);
    color = mix(color, vec3(1.0), innerEdge * mix(0.52, 0.14, dark));

    float hairline = nativeHighlightStrip(depth, 0.55, 0.45, aa);
    vec3 hairlineColor = mix(vec3(0.18, 0.20, 0.26), vec3(1.0), dark);
    color = mix(color, hairlineColor, hairline * mix(0.035, 0.14, dark));

    // 5. Crisp NativeVibrantColorMatrix specular catchlights (top-left key + bottom-right fill).
    float specDepth = max(depth - 0.30, 0.0);
    float specStrip = nativeHighlightStrip(specDepth, 1.80, 0.62, aa);
    float specThreshold = mix(cos(1.56), cos(1.32), dark);
    float keyHi = specStrip * nativeHighlightAngular(align, specThreshold);
    float fillHi = specStrip * nativeHighlightAngular(-align, specThreshold);
    float specMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.78;
    float pressBoost = 1.0 + 0.30 * clamp(uPressProgress, 0.0, 1.0);
    vec3 vibrantSpec = mix(applyVibrantHighlight(color), vec3(1.0), mix(0.90, 0.64, dark));
    color = mix(color, vibrantSpec, clamp(specMask * mix(0.96, 0.78, dark) * pressBoost, 0.0, 0.99));

    color = clamp(color, 0.0, 1.0);
    fragColor = vec4(color * coverage, coverage);
}

#version 460 core
#include <flutter/runtime_effect.glsl>

// Authentic NEORUAA/Glasmio iOS 27 Liquid Glass shader (Flutter GLSL).
// Implements the recovered QuartzCore Metal AIR composition order from
// docs/native-materials.md, NavigationGlassFilter.kt, NavigationMaterialRenderer.kt,
// NativeGlassEdges.kt, and NativeVibrantColorMatrix.kt:
//   1. Inner circular-lens refraction on uBackdropMain (5pt Regular / 0.75pt Clear)
//      with subtle 7-band spectral dispersion along the curved bevel.
//   2. Original-coordinate blur-fill stage on uBackdropFill (8pt radius):
//      B = D*min(C,F) + L*max(C,F) + (1-D-L)*C, then mix(B,F,N).
//   3. Independent outer-refraction edge-wrap ray in the 1.5dp grazing band
//      (Regular only; Clear disables outerOpacity = 0).
//   4. Pre-face maxLuma attenuation + chroma boost -> faceMatrix -> white fill.
//   5. NativeGlassEdges inner Gaussian thickness ring (8dp Y, sigma 5, width 4,
//      0.06 opacity) + backdrop-relative grazing contour (colorBias = -0.30).
//   6. Upper CASDF NativeVibrantColorMatrix specular highlight (Regular / Clear).

// Slot 0, 1: surface logical size (width, height).
uniform vec2 uSize;
// Slot 2, 3: offset of surface top-left inside captured backdrop (logical px).
uniform vec2 uCaptureOrigin;
// Slot 4, 5: exact pixel-backed logical extent of captured backdrop (width, height).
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
// Slot 14..17: (luminanceRollOff, outerOpacity, clearFraction, refractionScale).
uniform vec4 uOpticalParams;
// Slot 18..21: (fillDarken, fillLighten, fillNormal, reserved).
uniform vec4 uFillWeights;
// Slot 22..25: prominent semantic tint (r, g, b, opacity).
uniform vec4 uTintColor;
// Slot 26..29: optional primary capsule (cx, cy, width, height) in logical px.
uniform vec4 uPrimaryCapsule;
// Slot 30..33: optional secondary capsule (cx, cy, width, height) in logical px.
uniform vec4 uSecondaryCapsule;
// Slot 34: polynomial smooth-union radius k in logical px (0.0 = separate).
uniform float uUnionSmoothness;
// Slot 35, 36: actual rendered scale of surface in backdrop coords (handles Transform.scale).
uniform vec2 uSurfaceScale;

// Sampler 0: main optical blur backdrop (5pt Regular / 0.75pt Clear).
uniform sampler2D uBackdropMain;
// Sampler 1: wider 8pt blur-fill backdrop for QuartzCore min/max fill stage.
uniform sampler2D uBackdropFill;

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

float nativeGlassRefractionWeight(float signedDistance, float threshold0, float threshold1, float opacity) {
    float width = threshold1 - threshold0;
    float progress = width != 0.0
        ? clamp((signedDistance - threshold0) / width, 0.0, 1.0)
        : step(threshold1, signedDistance);
    return opacity * progress;
}

vec2 toBackdropUv(vec2 logicalPos) {
    vec2 safeCap = max(uCaptureSize, vec2(1.0));
    vec2 uv = (logicalPos * uSurfaceScale + uCaptureOrigin) / safeCap;
    vec2 margin = vec2(0.5) / safeCap;
    return clamp(uv, margin, vec2(1.0) - margin);
}

vec3 sampleMain(vec2 logicalPos) {
    vec4 s = texture(uBackdropMain, toBackdropUv(logicalPos));
    return s.rgb / max(s.a, 0.00001);
}

vec3 sampleFill(vec2 logicalPos) {
    vec4 s = texture(uBackdropFill, toBackdropUv(logicalPos));
    return s.rgb / max(s.a, 0.00001);
}

// Glasmio 7-band spectral chromatic aberration along the refracted bevel.
vec3 sampleSpectralMain(vec2 coord, vec2 delta) {
    if (dot(delta, delta) <= 0.09) {
        return sampleMain(coord);
    }
    vec3 result = vec3(0.0);
    for (int band = 0; band < 7; ++band) {
        float offset = (3.0 - float(band)) * (1.0 / 3.0);
        vec3 s = sampleMain(coord + delta * offset);
        float rw = max(1.0 - float(band) * (1.0 / 3.0), 0.0) * 0.5;
        float gw = max(1.0 - abs(float(band) - 3.0) * (1.0 / 3.0), 0.0) * (1.0 / 3.0);
        float bw = max(1.0 - float(6 - band) * (1.0 / 3.0), 0.0) * 0.5;
        result += vec3(s.r * rw, s.g * gw, s.b * bw);
    }
    return result;
}

// Glasmio NativeVibrantColorMatrix.RegularHighlight & ClearHighlight.
vec3 applyVibrantHighlight(vec3 backdrop, float clearFrac) {
    vec3 reg = vec3(
        1.1202 * backdrop.r - 0.1894 * backdrop.g - 0.0190 * backdrop.b + 0.1471,
        -0.0563 * backdrop.r + 0.9871 * backdrop.g - 0.0191 * backdrop.b + 0.1471,
        -0.0563 * backdrop.r - 0.1893 * backdrop.g + 1.1574 * backdrop.b + 0.1471
    );
    vec3 clr = vec3(
        1.3192 * backdrop.r - 0.0478 * backdrop.g - 0.0047 * backdrop.b + 0.2000,
        -0.0142 * backdrop.r + 1.2856 * backdrop.g - 0.0048 * backdrop.b + 0.2000,
        -0.0142 * backdrop.r - 0.0476 * backdrop.g + 1.3285 * backdrop.b + 0.2000
    );
    return clamp(mix(reg, clr, clearFrac), 0.0, 1.0);
}

void main() {
    vec2 p = FlutterFragCoord().xy;
    vec4 field = evaluateGlassField(p);
    float sd = field.x;
    vec2 n = field.yz;
    float saddle = field.w;

    float dpr = max(uDpr, 1.0);
    float aa = max((abs(n.x) + abs(n.y)) / dpr, 0.35);
    float coverage = clamp(0.5 - sd / aa, 0.0, 1.0);
    if (coverage <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float dark = clamp(uDark, 0.0, 1.0);
    float clearFrac = clamp(uOpticalParams.z, 0.0, 1.0);
    float depth = max(-sd, 0.0);

    // Optical size comes from the first logical member (docs/native-materials.md).
    bool hasPrimary = uPrimaryCapsule.z > 0.5 && uPrimaryCapsule.w > 0.5;
    vec2 opticalSize = hasPrimary ? uPrimaryCapsule.zw : uSize;
    float extent = max(min(opticalSize.x, opticalSize.y), 24.0);
    float refractScale = clamp(uOpticalParams.w, 0.0, 1.0) * saddle;

    // 1. Inner circular-lens refraction on main optical buffer:
    //    smooth, tight crystal meniscus along bevel without over-stretched rim smears.
    float innerH = mix(min(extent * 0.26, 15.5), min(extent * 0.30, 18.0), clearFrac);
    float innerA = mix(min(extent * 0.36, 21.0), min(extent * 0.44, 26.0), clearFrac) * refractScale;
    float dIn = nativeGlassDisplacement(sd, 1.0 / max(innerH, 1.0), innerA);
    vec2 innerPos = p - n * dIn;
    vec2 prismDelta = n * (dIn * mix(0.045, 0.070, clearFrac));
    vec3 color = sampleSpectralMain(innerPos, prismDelta);

    // 2. Original-coordinate blur-fill stage (docs/native-materials.md & NavigationGlassFilter.kt):
    //    weighted stronger in the interior behind icons, lighter along the outer bevel so
    //    the curved glass rim keeps crisp liquid refraction while the body stays silky calm.
    float fillD = clamp(uFillWeights.x, 0.0, 1.0);
    float fillL = clamp(uFillWeights.y, 0.0, 1.0);
    float fillN = clamp(uFillWeights.z, 0.0, 1.0);
    if (fillD > 0.001 || fillL > 0.001 || fillN > 0.001) {
        float interiorMask = smoothstep(1.5, 11.0, depth);
        float effD = fillD * mix(0.45, 1.0, interiorMask);
        float effL = fillL * mix(0.45, 1.0, interiorMask);
        float effN = fillN * mix(0.35, 1.0, interiorMask);
        vec3 fillColor = sampleFill(p);
        vec3 combined = effD * min(color, fillColor)
            + effL * max(color, fillColor)
            + (1.0 - effD - effL) * color;
        color = mix(combined, fillColor, effN);
    }

    // 3. Independent outer-refraction edge-wrap ray in the grazing band (Regular only).
    float outerOpacity = clamp(uOpticalParams.y, 0.0, 1.0) * (1.0 - clearFrac) * refractScale;
    if (outerOpacity > 0.001 && sd > -2.2) {
        float outerWeight = nativeGlassRefractionWeight(sd, -1.6, 0.0, outerOpacity);
        if (outerWeight > 0.001) {
            float outerH = max(12.0, extent * 0.20);
            float outerA = min(max(12.0, extent * 0.24), 18.0) * refractScale;
            float dOut = nativeGlassDisplacement(sd, 1.0 / outerH, outerA);
            vec3 outerSample = sampleMain(p + n * dOut);
            color = mix(color, outerSample, outerWeight);
        }
    }

    // 4. Exact QuartzCore AIR pre-face maxLuma attenuation + faceMatrix + white fill
    //    (NavigationMaterialRenderer.kt lines 356..363).
    float sat = uMaterialParams.x;
    float blackPt = uMaterialParams.y;
    float whitePt = uMaterialParams.z;
    float faceFillAlpha = clamp(uMaterialParams.w, 0.0, 1.0);
    float lumRollOff = clamp(uOpticalParams.x, 0.0, 0.90);

    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    if (lumRollOff > 0.0) {
        float gain = clamp(1.0 - lum * lumRollOff, 0.0, 1.0);
        color = mix(vec3(lum * gain), color * gain, 1.0 + 0.30 * (1.0 - gain));
        lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    }

    float mappedLum = lum * (whitePt - blackPt) + blackPt;
    color = vec3(mappedLum) + (color - vec3(lum)) * sat;
    if (faceFillAlpha > 0.001) {
        color = mix(color, vec3(1.0), faceFillAlpha);
    }
    color = clamp(color, 0.0, 1.0);

    // Optional prominent semantic tint (Glasmio GlassEmphasis.Prominent).
    if (uTintColor.a > 0.001) {
        color = mix(color, uTintColor.rgb, clamp(uTintColor.a, 0.0, 1.0));
    }

    // 5. NativeGlassEdges.kt inner Gaussian ring (Y offset 8dp, sigma 5dp, width 4dp, 0.06 opacity).
    if (clearFrac < 0.999) {
        float shiftedSd = evaluateGlassField(p - vec2(0.0, 8.0)).x;
        float ringA = shiftedSd / 5.0 * 0.70710678;
        float ringB = (shiftedSd + 4.0) / 5.0 * 0.70710678;
        float innerRing = clamp(nativeGaussianTail(ringA) - nativeGaussianTail(ringB), 0.0, 1.0)
            * 0.06 * (1.0 - clearFrac);
        color *= (1.0 - innerRing);
    }

    // 6. NativeGlassEdges.kt backdrop-relative grazing edge contour (colorBias = -0.30).
    //    Adapts cleanly on pure #F2F2F6 light canvas AND dark backgrounds without flat grey paint.
    float grazingStrip = nativeHighlightStrip(depth, 0.70, 0.75, aa);
    float grazingThreshold = mix(
        mix(cos(1.850049), cos(1.308997), dark),
        cos(1.308997),
        clearFrac
    );
    float grazingKey = grazingStrip * nativeHighlightAngular(n.x, grazingThreshold);
    float grazingFill = grazingStrip * nativeHighlightAngular(-n.x, grazingThreshold);
    float grazingMask = nativeHighlightBias(grazingKey, 0.5) + nativeHighlightBias(grazingFill, 0.5);
    float grazingBias = mix(-0.14, -0.30, dark);
    color *= 1.0 + (grazingBias * grazingMask) * (3.0 - 2.0 * color);

    // Subtle full-perimeter Fresnel hair-contour in light mode so glass pills
    // stay razor-sharp even over uniform #F2F2F6 / white surfaces.
    if (dark < 0.5) {
        float rimContour = nativeHighlightStrip(depth, 0.72, 0.50, aa);
        color *= 1.0 - rimContour * 0.095 * (1.0 - dark);
    }

    // 7. Upper CASDF NativeVibrantColorMatrix specular highlight (top-left key + bottom-right fill).
    //    Processes actual completed glass color rather than painting flat opaque white.
    vec2 keyDir = normalize(vec2(-0.55, -0.835));
    float align = dot(n, keyDir);
    float specDepth = max(depth - 0.25, 0.0);
    float specStrip = nativeHighlightStrip(specDepth, 1.35, 0.65, aa);
    float specThreshold = mix(
        mix(cos(1.42), cos(1.308997), dark),
        cos(1.308997),
        clearFrac
    );
    float keyHi = specStrip * nativeHighlightAngular(align, specThreshold);
    float fillHi = specStrip * nativeHighlightAngular(-align, specThreshold);
    float specMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.72;

    float press = clamp(uPressProgress, 0.0, 1.0);
    vec3 vibrantSpec = applyVibrantHighlight(color, clearFrac);
    // Lift curved rim specular into a crisp luminous Fresnel gleam even over dark thumbnails.
    vec3 rimSpec = mix(vibrantSpec, vec3(1.0), mix(0.46, 0.24, dark));
    float specAlpha = clamp(specMask * mix(0.94, 0.96, clearFrac) * (1.0 + 0.22 * press), 0.0, 1.0);
    color = mix(color, rimSpec, specAlpha);

    // Subtle press surface lift (Glasmio touch vibrant boost).
    if (press > 0.001) {
        vec3 pressColor = applyVibrantHighlight(color, 0.0);
        color = mix(color, pressColor, press * 0.28);
    }

    color = clamp(color, 0.0, 1.0);
    fragColor = vec4(color * coverage, coverage);
}

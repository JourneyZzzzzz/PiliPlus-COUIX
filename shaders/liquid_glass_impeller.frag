#version 460 core
#include <flutter/runtime_effect.glsl>

// Real-time Impeller BackdropFilter Liquid Glass shader (Flutter 3.50+ ImageFilter.shader).
// Runs directly on the live GPU framebuffer in a single pass with zero toImage()
// screenshots and zero frame lag (144Hz lockstep).
//
// Engine-injected uniforms (STRICT ORDER required by ui.ImageFilter.shader):
//   Slot 0, 1: uTextureSize (physical px size of live backdrop texture).
//   Sampler 0: uBackdrop    (live GPU framebuffer snapshot).

uniform vec2 uTextureSize;
// Slot 2, 3: surface global top-left in physical px.
uniform vec2 uSurfaceOriginPx;
// Slot 4, 5: physical px per logical dp (handles DPR + Transform.scale).
uniform vec2 uSurfaceScalePx;
// Slot 6, 7: surface logical size (width, height) in logical dp.
uniform vec2 uLogicalSize;
// Slot 8: continuous corner radius in logical dp.
uniform float uCornerRadius;
// Slot 9: 0.0 for light mode, 1.0 for dark mode.
uniform float uDark;
// Slot 10: 0.0..1.0 press/interaction highlight boost.
uniform float uPressProgress;
// Slot 11: device pixel ratio for crisp SDF anti-aliasing.
uniform float uDpr;
// Slot 12..15: (saturation, blackPoint, whitePoint, faceFillAlpha).
uniform vec4 uMaterialParams;
// Slot 16..19: (luminanceRollOff, outerOpacity, clearFraction, refractionScale).
uniform vec4 uOpticalParams;
// Slot 20..23: (fillDarken, surfaceOpacity, fillLighten, fillNormal).
uniform vec4 uBlurAndOpacity;
// Slot 24..27: prominent semantic tint (r, g, b, opacity).
uniform vec4 uTintColor;
// Slot 28..31: optional primary capsule (cx, cy, width, height) in logical dp.
uniform vec4 uPrimaryCapsule;
// Slot 32..35: optional secondary capsule (cx, cy, width, height) in logical dp.
uniform vec4 uSecondaryCapsule;
// Slot 36: polynomial smooth-union radius k in logical dp (0.0 = separate).
uniform float uUnionSmoothness;

uniform sampler2D uBackdrop;

out vec4 fragColor;

vec2 safeNormal(vec2 v) {
    return v / max(length(v), 0.000001);
}

// iOS 26/27 AIR supercircle_sdf (uniform continuous corner radius).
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
    vec2 cA = hasPrimary ? uPrimaryCapsule.xy : uLogicalSize * 0.5;
    vec2 sA = hasPrimary ? uPrimaryCapsule.zw : uLogicalSize;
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

vec2 pxToUv(vec2 px) {
    vec2 safeSize = max(uTextureSize, vec2(1.0));
    vec2 uv = px / safeSize;
    vec2 margin = vec2(0.5) / safeSize;
    uv = clamp(uv, margin, vec2(1.0) - margin);
#ifdef IMPELLER_TARGET_OPENGLES
    uv.y = 1.0 - uv.y;
#endif
    return uv;
}

// Exact NEORUAA/Glasmio 4-tap manual bilinear sampler over the Pass-1 hardware
// Gaussian-blurred framebuffer (zero Vogel-disk dots, zero nearest-neighbor aliasing).
vec3 sampleBilinearLogical(vec2 logicalPos) {
    vec2 px = uSurfaceOriginPx + logicalPos * uSurfaceScalePx;
    vec2 base = floor(px - 0.5) + 0.5;
    vec2 f = clamp(px - base, 0.0, 1.0);
    vec4 s00 = texture(uBackdrop, pxToUv(base));
    vec4 s10 = texture(uBackdrop, pxToUv(base + vec2(1.0, 0.0)));
    vec4 s01 = texture(uBackdrop, pxToUv(base + vec2(0.0, 1.0)));
    vec4 s11 = texture(uBackdrop, pxToUv(base + vec2(1.0, 1.0)));
    vec3 c00 = s00.rgb / max(s00.a, 0.00001);
    vec3 c10 = s10.rgb / max(s10.a, 0.00001);
    vec3 c01 = s01.rgb / max(s01.a, 0.00001);
    vec3 c11 = s11.rgb / max(s11.a, 0.00001);
    return mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
}

// Recovered QuartzCore vibrant_color_matrix_sover (docs/native-materials.md).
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
    return clamp(mix(reg, clr, clearFrac), 0.0, 1.2);
}

void main() {
    float surfaceOpacity = clamp(uBlurAndOpacity.y, 0.0, 1.0);
    if (surfaceOpacity <= 0.002) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 safeScale = max(uSurfaceScalePx, vec2(0.01));
    vec2 p = (FlutterFragCoord().xy - uSurfaceOriginPx) / safeScale;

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

    bool hasPrimary = uPrimaryCapsule.z > 0.5 && uPrimaryCapsule.w > 0.5;
    vec2 opticalSize = hasPrimary ? uPrimaryCapsule.zw : uLogicalSize;
    float extent = max(min(opticalSize.x, opticalSize.y), 24.0);
    float refractScale = clamp(uOpticalParams.w, 0.0, 1.0) * saddle;

    // 1. Inner circular-lens refraction matching NEORUAA/Glasmio NavigationGlassGeometry.kt:
    //    Regular: innerHeight = min(extent * 0.25, 20), innerAmount = min(extent * 0.50, 60)
    //    Clear:   innerHeight = 18, innerAmount = min(32.5, extent * 0.50)
    float regInnerH = min(extent * 0.25, 20.0);
    float regInnerA = min(extent * 0.50, 60.0);
    float clrInnerH = 18.0;
    float clrInnerA = min(32.5, extent * 0.50);
    float innerH = mix(regInnerH, clrInnerH, clearFrac);
    float innerA = mix(regInnerA, clrInnerA, clearFrac) * refractScale;
    float dIn = nativeGlassDisplacement(sd, 1.0 / max(innerH, 1.0), innerA);
    vec3 color = sampleBilinearLogical(p - n * dIn);

    // 2. Glasmio blur-fill stage from original coordinate (docs/native-materials.md & GlassDiffusion.kt):
    //    B = D*min(C, F) + L*max(C, F) + (1 - D - L)*C; color = mix(B, F, N)
    float fillD = clamp(uBlurAndOpacity.x, 0.0, 1.0);
    float fillL = clamp(uBlurAndOpacity.z, 0.0, 1.0);
    float fillN = clamp(uBlurAndOpacity.w, 0.0, 1.0);
    if (fillD > 0.001 || fillL > 0.001 || fillN > 0.001) {
        vec3 fillColor = sampleBilinearLogical(p);
        vec3 minMax = fillD * min(color, fillColor)
            + fillL * max(color, fillColor)
            + max(1.0 - fillD - fillL, 0.0) * color;
        color = mix(minMax, fillColor, fillN);
    }

    // 3. Independent outer-refraction edge-wrap ray (NavigationGlassFilter.kt):
    //    Regular outerOpacity = 0.60, outerH = max(16, extent * 0.20), outerA = max(16, extent * 0.25).
    //    Clear disables outer ray (outerOpacity = 0.0).
    float outerOpacity = clamp(uOpticalParams.y, 0.0, 1.0) * (1.0 - clearFrac) * refractScale;
    if (outerOpacity > 0.001 && sd > -2.0) {
        float outerWeight = nativeGlassRefractionWeight(sd, -1.6, 0.0, outerOpacity);
        if (outerWeight > 0.001) {
            float outerH = max(16.0, extent * 0.20);
            float outerA = max(16.0, extent * 0.25) * refractScale;
            float dOut = nativeGlassDisplacement(sd, 1.0 / outerH, outerA);
            vec3 outerSample = sampleBilinearLogical(p + n * dOut);
            color = mix(color, outerSample, outerWeight);
        }
    }

    // 4. QuartzCore AIR maxLuma attenuation + faceMatrix + faceFill (NavigationMaterialRenderer.kt).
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

    if (uTintColor.a > 0.001) {
        color = mix(color, uTintColor.rgb, clamp(uTintColor.a, 0.0, 1.0));
    }

    // 5. InnerShadow.Default Gaussian thickness ring (sigma 5pt, Y offset 8pt, width 4pt, opacity 0.06).
    if (clearFrac < 0.999) {
        float shiftedSd = sd - n.y * 8.0;
        float ringA = shiftedSd / 5.0 * 0.70710678;
        float ringB = (shiftedSd + 4.0) / 5.0 * 0.70710678;
        float innerRing = clamp(nativeGaussianTail(ringA) - nativeGaussianTail(ringB), 0.0, 1.0)
            * 0.06 * (1.0 - clearFrac);
        color *= (1.0 - innerRing);
    }

    // 6. Native grazing edge contour + subtle light-mode exterior edge separation.
    float grazingStrip = nativeHighlightStrip(depth, 0.72, 0.75, aa);
    float grazingThreshold = mix(
        mix(cos(1.850049), cos(1.308997), dark),
        cos(1.308997),
        clearFrac
    );
    float grazingKey = grazingStrip * nativeHighlightAngular(n.x, grazingThreshold);
    float grazingFill = grazingStrip * nativeHighlightAngular(-n.x, grazingThreshold);
    float grazingMask = nativeHighlightBias(grazingKey, 0.5) + nativeHighlightBias(grazingFill, 0.5);
    float grazingBias = mix(-0.10, -0.24, dark);
    color *= 1.0 + (grazingBias * grazingMask) * (3.0 - 2.0 * clamp(color, 0.0, 1.0));

    if (dark < 0.5) {
        float rimContour = nativeHighlightStrip(depth, 0.75, 0.50, aa);
        color *= 1.0 - rimContour * 0.065 * (1.0 - dark);
    }

    // 7. Upper CASDF vibrant_color_matrix_sover double-arc Fresnel highlight.
    vec2 keyDir = normalize(vec2(-0.55, -0.835));
    float align = dot(n, keyDir);
    float specDepth = max(depth - 0.25, 0.0);
    float specStrip = nativeHighlightStrip(specDepth, 1.35, 0.70, aa);
    float specThreshold = mix(
        mix(cos(1.42), cos(1.308997), dark),
        cos(1.308997),
        clearFrac
    );
    float keyHi = specStrip * nativeHighlightAngular(align, specThreshold);
    float fillHi = specStrip * nativeHighlightAngular(-align, specThreshold);
    float specMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.65;

    float press = clamp(uPressProgress, 0.0, 1.0);
    vec3 vibrantSpec = applyVibrantHighlight(clamp(color, 0.0, 1.0), clearFrac);
    float specAlpha = clamp(specMask * mix(0.68, 0.85, clearFrac) * (1.0 + 0.22 * press), 0.0, 1.0);
    color = mix(color, vibrantSpec, specAlpha);

    // Interactive touch vibrant lift (docs/native-materials.md: post-material touch matrix).
    if (press > 0.001) {
        vec3 pressColor = applyVibrantHighlight(clamp(color, 0.0, 1.0), clearFrac);
        color = mix(color, pressColor, press * 0.20);
    }

    color = clamp(color, 0.0, 1.0);
    float alpha = coverage * surfaceOpacity;
    fragColor = vec4(color * alpha, alpha);
}

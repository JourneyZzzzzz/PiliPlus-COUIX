#version 460 core
#include <flutter/runtime_effect.glsl>

// Glasmio iOS 27 RegularSmall Liquid Glass material shader ported to Flutter GLSL.
// Sources in NEORUAA/Glasmio:
// - GlassSdf.kt (QuartzCore AIR supercircle_sdf polynomial)
// - NativeGlassRefraction.kt (dual-ray displacement profile)
// - NavigationGlassGeometry.kt (60pt RegularSmall inner/outer ray extents)
// - NavigationMaterialRenderer.kt (QuartzCore AIR maxLuma + chroma + faceMatrix + faceFill)
// - NativeGlassEdges.kt (specular rim strip + Gaussian depth ring)

// Slot 0, 1: capsule logical size (width, height) in logical pixels.
uniform vec2 uSize;
// Slot 2, 3: offset of capsule top-left inside captured backdrop image (logical px).
uniform vec2 uCaptureOrigin;
// Slot 4, 5: logical size of captured backdrop image (width, height).
uniform vec2 uCaptureSize;
// Slot 6: capsule corner radius in logical pixels.
uniform float uCornerRadius;
// Slot 7: 0.0 for light mode, 1.0 for dark mode.
uniform float uDark;
// Slot 8: 0.0..1.0 interactive press/drag energy for subtle rim luminance lift.
uniform float uPressProgress;
// Slot 9: device pixel ratio for crisp SDF anti-aliasing.
uniform float uDpr;

// Sampler 0: pre-blurred (5dp sigma) opaque backdrop snapshot behind the bar.
uniform sampler2D uBackdrop;

out vec4 fragColor;

vec2 safeNormal(vec2 v) {
    return v / max(length(v), 0.000001);
}

// iOS 27 AIR supercircle_sdf (uniform capsule radius) returning vec3(signedDist, normal.xy).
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

// QuartzCore glass_background_sdf_r scalar displacement transfer.
float nativeGlassDisplacement(float sd, float inverseHeight, float signedAmount) {
    float u = clamp(-sd * inverseHeight, 0.0, 1.0);
    return signedAmount * (1.0 - clamp(sqrt(u * (2.0 - u)), 0.0, 1.0));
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

vec3 sampleBackdropRgb(vec2 logicalPos) {
    vec2 safeCap = max(uCaptureSize, vec2(1.0));
    vec2 uv = (logicalPos + uCaptureOrigin) / safeCap;
    vec2 margin = vec2(0.5) / safeCap;
    uv = clamp(uv, margin, vec2(1.0) - margin);
    vec4 s = texture(uBackdrop, uv);
    return s.rgb / max(s.a, 0.00001);
}

void main() {
    vec2 p = FlutterFragCoord().xy;
    vec3 field = nativeGlassCapsuleField(p, uSize, uCornerRadius);
    float sd = field.x;
    vec2 n = field.yz;

    float dpr = max(uDpr, 1.0);
    float aa = max((abs(n.x) + abs(n.y)) / dpr, 0.4);
    float coverage = clamp(0.5 - sd / aa, 0.0, 1.0);
    if (coverage <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    // 1. Dual-ray optical refraction (NavigationGlassGeometry.kt, RegularSmall ~60dp).
    float extent = max(min(uSize.x, uSize.y), 24.0);
    float innerHeight = min(extent * 0.25, 20.0);
    float innerAmount = -min(extent * 0.5, 60.0);
    float outerHeight = max(16.0, extent * 0.2);
    float outerAmount = max(16.0, extent * 0.25);

    float innerDisp = nativeGlassDisplacement(sd, 1.0 / innerHeight, innerAmount);
    vec3 innerRgb = sampleBackdropRgb(p + n * innerDisp);

    // 2. Blur-fill stage (8dp effective diffusion from original coordinate + combined min/max).
    // Four diagonal taps at 4.5dp expand the 5dp pre-blur to ~8dp blur-fill cheaply.
    vec3 fillRgb = (
        sampleBackdropRgb(p + vec2(-4.5, -4.5)) +
        sampleBackdropRgb(p + vec2( 4.5, -4.5)) +
        sampleBackdropRgb(p + vec2(-4.5,  4.5)) +
        sampleBackdropRgb(p + vec2( 4.5,  4.5))
    ) * 0.25;

    // Glasmio regularGlassDiffusionFillWeights (default diffusion = 0.5):
    // minMax = 0.9, darken = 0.9 * dark, lighten = 0.9 * (1 - dark), normal = 0.5.
    float dark = clamp(uDark, 0.0, 1.0);
    float wDarken = 0.9 * dark;
    float wLighten = 0.9 * (1.0 - dark);
    vec3 minMaxRgb = wDarken * min(innerRgb, fillRgb)
        + wLighten * max(innerRgb, fillRgb)
        + (1.0 - wDarken - wLighten) * innerRgb;
    vec3 baseRgb = mix(minMaxRgb, fillRgb, 0.5);

    // 3. Independent outer-refraction rim ray (outerOpacity = 0.6).
    float uOuter = clamp(-sd / outerHeight, 0.0, 1.0);
    float outerFalloff = 1.0 - clamp(sqrt(uOuter * (2.0 - uOuter)), 0.0, 1.0);
    float outerDisp = outerAmount * outerFalloff;
    vec3 outerRgb = sampleBackdropRgb(p + n * outerDisp);
    float outerWeight = 0.6 * outerFalloff * (1.0 - smoothstep(0.0, outerHeight * 0.85, -sd));
    vec3 color = mix(baseRgb, outerRgb, outerWeight);

    // 4. QuartzCore AIR maxLuma attenuation + chroma compensation + faceMatrix + faceFill.
    // Light RegularSmall: sat=1.2, black=0.4,   white=1.03,  faceFill=white@0.20, rollOff=0.0
    // Dark  RegularSmall: sat=1.3, black=0.125, white=1.125, faceFill=0.0,        rollOff=0.4 (maxLuma=0.6)
    float sat = mix(1.2, 1.3, dark);
    float blackPt = mix(0.4, 0.125, dark);
    float whitePt = mix(1.03, 1.125, dark);
    float faceFillAlpha = mix(0.2, 0.0, dark);
    float lumRollOff = mix(0.0, 0.4, dark);

    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    if (lumRollOff > 0.0) {
        float gain = clamp(1.0 - lum * lumRollOff, 0.0, 1.0);
        color = mix(vec3(lum * gain), color * gain, 1.0 + 0.3 * (1.0 - gain));
        lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    }
    color = (lum * (whitePt - blackPt) + blackPt) + (color - lum) * sat;
    color = mix(color, vec3(1.0), faceFillAlpha);

    // 5. NativeGlassEdges: subtle bottom Gaussian ring + directional specular rim stroke.
    float shiftedSd = nativeGlassCapsuleField(p - vec2(0.0, 6.0), uSize, uCornerRadius).x;
    float ringA = shiftedSd / 5.0 * 0.70710678;
    float ringB = (shiftedSd + 4.0) / 5.0 * 0.70710678;
    float ring = clamp(nativeGaussianTail(ringA) - nativeGaussianTail(ringB), 0.0, 1.0) * 0.06;
    color = mix(color, vec3(0.0), ring * (1.0 - dark * 0.5));

    // Specular diagonal key/fill bevel highlight (top-left primary, bottom-right fill).
    float rimHeight = 1.35;
    float rimStrip = nativeHighlightStrip(-sd, rimHeight, 0.65, aa);
    vec2 lightDir = normalize(vec2(-0.62, -0.78));
    float align = dot(n, lightDir);
    float keyThreshold = mix(cos(1.850049), cos(1.308997), dark);
    float keyHi = rimStrip * nativeHighlightAngular(align, keyThreshold);
    float fillHi = rimStrip * nativeHighlightAngular(-align, keyThreshold);
    float rimMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.65;
    float pressBoost = 1.0 + 0.25 * clamp(uPressProgress, 0.0, 1.0);
    float rimIntensity = mix(0.68, 0.42, dark) * pressBoost;
    color = mix(color, vec3(1.0), clamp(rimMask * rimIntensity, 0.0, 0.92));

    // Hairline ambient edge definition so light glass separates cleanly on white feeds.
    float outerHairline = nativeHighlightStrip(-sd, 0.85, 0.5, aa);
    color = mix(color, mix(vec3(0.0), vec3(1.0), dark), outerHairline * mix(0.07, 0.14, dark));

    color = clamp(color, 0.0, 1.0);
    fragColor = vec4(color * coverage, coverage);
}

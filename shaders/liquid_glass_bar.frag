#version 460 core
#include <flutter/runtime_effect.glsl>

// Glasmio iOS 27 Liquid Glass dual-sampler shader (fold-free monotonic convex optics).
// - Curved rim: strictly monotonic convex refraction (dy/dd > 0 everywhere, never
//   inverts or mirrors text upside-down) sampling crisp uBackdropSharp with subtle
//   prism chromatic dispersion.
// - Interior: silky ~3.6dp frost from uBackdropBlur + calibrated AIR maxLuma/faceMatrix
//   so icons and labels remain calm and legible over busy video feeds.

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

// Sampler 0: crisp unblurred opaque backdrop behind the glass surface.
uniform sampler2D uBackdropSharp;
// Sampler 1: silky frosted (~3.6dp sigma) opaque backdrop for interior legibility.
uniform sampler2D uBackdropBlur;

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

void main() {
    vec2 p = FlutterFragCoord().xy;
    vec3 field = nativeGlassCapsuleField(p, uSize, uCornerRadius);
    float sd = field.x;
    vec2 n = field.yz;

    float dpr = max(uDpr, 1.0);
    float aa = max((abs(n.x) + abs(n.y)) / dpr, 0.38);
    float coverage = clamp(0.5 - sd / aa, 0.0, 1.0);
    if (coverage <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float dark = clamp(uDark, 0.0, 1.0);
    float depth = max(-sd, 0.0);
    float extent = max(min(uSize.x, uSize.y), 24.0);

    // 1. Fold-free monotonic convex bevel refraction:
    // y(d) = d + A * (1 - d/H)^2 with A = 0.44 * H => dy/dd >= 0.12 > 0 everywhere!
    // Smoothly stretches & curves covers around the glass bevel with ZERO upside-down mirroring.
    float rimWidth = min(extent * 0.34, 18.0);
    float u = clamp(depth / rimWidth, 0.0, 1.0);
    float bevel = (1.0 - u) * (1.0 - u);
    float innerAmount = rimWidth * 0.44;
    vec2 refractedPos = p - n * (innerAmount * bevel);

    // Subtle 3-channel prism dispersion confined strictly to the outermost curved lip.
    vec2 prismDelta = n * (1.6 * bevel * bevel);
    vec3 sharpRim = vec3(
        sampleSharp(refractedPos + prismDelta).r,
        sampleSharp(refractedPos).g,
        sampleSharp(refractedPos - prismDelta).b
    );

    // 2. Silky variable-clarity blend:
    // Outer 0..4dp curved bezel preserves crisp bent optics; interior smoothly
    // blends to 3.6dp frost so background text softens cleanly under icons/labels.
    vec3 blurBody = sampleBlur(refractedPos);
    float interiorFrost = smoothstep(1.5, 11.5, depth);
    float rimClarity = mix(0.30, 0.88, interiorFrost);
    vec3 color = mix(sharpRim, blurBody, rimClarity);

    // 3. Calibrated QuartzCore AIR maxLuma + chroma compensation + faceMatrix.
    // Light mode: airy translucent crystal (calm over white feeds, vivid over covers).
    // Dark mode: Glasmio RegularDark Small maxLuma=0.58 roll-off so covers never glare.
    float sat = mix(1.22, 1.32, dark);
    float blackPt = mix(0.24, 0.11, dark);
    float whitePt = mix(1.03, 1.12, dark);
    float faceFillAlpha = mix(0.16, 0.0, dark);
    float lumRollOff = mix(0.0, 0.42, dark);

    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    if (lumRollOff > 0.0) {
        float gain = clamp(1.0 - lum * lumRollOff, 0.0, 1.0);
        color = mix(vec3(lum * gain), color * gain, 1.0 + 0.3 * (1.0 - gain));
        lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    }
    color = (lum * (whitePt - blackPt) + blackPt) + (color - lum) * sat;
    color = mix(color, vec3(1.0), faceFillAlpha);

    // 4. Curved 3D glass bevel caustic glow (concentrated on top-left & bottom-right arcs).
    vec2 lightDir = normalize(vec2(-0.55, -0.84));
    float align = dot(n, lightDir);
    float domeCaustic = bevel * mix(0.22, 0.15, dark) * (0.40 + 0.60 * max(align, 0.0));
    color = mix(color, vec3(1.0), domeCaustic);

    // 5. Crisp iOS 27 specular rim bevel (diagonal top-left key + bottom-right fill).
    float rimStrip = nativeHighlightStrip(depth, 1.5, 0.65, aa);
    float keyThreshold = mix(cos(1.65), cos(1.31), dark);
    float keyHi = rimStrip * nativeHighlightAngular(align, keyThreshold);
    float fillHi = rimStrip * nativeHighlightAngular(-align, keyThreshold);
    float rimMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.72;
    float pressBoost = 1.0 + 0.25 * clamp(uPressProgress, 0.0, 1.0);
    color = mix(color, vec3(1.0), clamp(rimMask * mix(0.92, 0.62, dark) * pressBoost, 0.0, 0.96));

    // Clean 0.8dp crystal glass outline (sharp separation even on pure white feeds).
    float outerEdge = nativeHighlightStrip(depth, 0.8, 0.45, aa);
    vec3 edgeColor = mix(vec3(0.0), vec3(1.0), dark);
    color = mix(color, edgeColor, outerEdge * mix(0.10, 0.22, dark));

    color = clamp(color, 0.0, 1.0);
    fragColor = vec4(color * coverage, coverage);
}

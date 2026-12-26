#version 460 core
#include <flutter/runtime_effect.glsl>

// Unified Glasmio iOS 27 Liquid Glass shader (Flutter GLSL).
// Follows docs/interaction-performance.md: dimensions, material presets
// (RegularSmall / RegularMedium / RegularLarge / Clear) and prominent tints
// are uniforms on one shared program rather than separate shader variants.
// Uses strictly monotonic convex bevel refraction (dy/dd >= 0.12 > 0) so
// curved edges bend smoothly without upside-down text mirroring.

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
// When width or height <= 0.0, defaults to full surface bounds (uSize).
uniform vec4 uPrimaryCapsule;
// Slot 26..29: optional secondary capsule (cx, cy, width, height) in logical px
// for single-SDF liquid neck fusion (e.g. BottomNavigationContact + Search orb).
uniform vec4 uSecondaryCapsule;
// Slot 30: polynomial smooth-union radius k in logical px (0.0 = separate).
uniform float uUnionSmoothness;

// Sampler 0: crisp unblurred opaque backdrop behind the glass surface.
uniform sampler2D uBackdropSharp;
// Sampler 1: preset-calibrated frosted opaque backdrop for interior clarity.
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

// Evaluates either a single full-bounds capsule or a dual-capsule smooth union
// (polynomial smin with exact analytic gradient normal) in one pass.
// Returns vec4(signedDistance, normal.x, normal.y, saddleAttenuation).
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

    // Exact Inigo Quilez polynomial smooth-union and exact gradient blend:
    // d(smin)/dp = h * grad(d1) + (1 - h) * grad(d2).
    float h = clamp(0.5 + 0.5 * (fB.x - fA.x) / k, 0.0, 1.0);
    float sd = mix(fB.x, fA.x, h) - k * h * (1.0 - h);
    vec2 rawN = mix(fB.yz, fA.yz, h);
    float nLen = length(rawN);
    vec2 n = nLen > 0.001 ? rawN / nLen : (fA.x <= fB.x ? fA.yz : fB.yz);
    float saddle = clamp(nLen / 0.25, 0.0, 1.0);
    return vec4(sd, n, saddle);
}

void main() {
    vec2 p = FlutterFragCoord().xy;
    vec4 field = evaluateGlassField(p);
    float sd = field.x;
    vec2 n = field.yz;
    float saddle = field.w;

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

    // 1. Fold-free monotonic convex bevel refraction (dy/dd >= 0.12 > 0 everywhere).
    float refractScale = clamp(uOpticalParams.w, 0.0, 1.0) * saddle;
    float rimWidth = min(extent * 0.34, 18.0);
    float u = clamp(depth / rimWidth, 0.0, 1.0);
    float bevel = (1.0 - u) * (1.0 - u);
    float innerAmount = rimWidth * 0.44 * refractScale;
    vec2 refractedPos = p - n * (innerAmount * bevel);

    // Subtle 3-channel prism dispersion confined strictly to the outermost curved lip.
    vec2 prismDelta = n * (1.6 * bevel * bevel * refractScale);
    vec3 sharpRim = vec3(
        sampleSharp(refractedPos + prismDelta).r,
        sampleSharp(refractedPos).g,
        sampleSharp(refractedPos - prismDelta).b
    );

    // 2. Variable-clarity blend: crisp curved rim -> preset frosted interior.
    vec3 blurBody = sampleBlur(refractedPos);
    float interiorFrost = smoothstep(1.5, 11.5, depth);
    float frostMix = mix(uOpticalParams.y, uOpticalParams.z, interiorFrost);
    vec3 color = mix(sharpRim, blurBody, frostMix);

    // 3. QuartzCore AIR maxLuma attenuation + chroma compensation + faceMatrix + faceFill.
    float sat = uMaterialParams.x;
    float blackPt = uMaterialParams.y;
    float whitePt = uMaterialParams.z;
    float faceFillAlpha = uMaterialParams.w;
    float lumRollOff = max(uOpticalParams.x, 0.0);

    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    if (lumRollOff > 0.0) {
        float gain = clamp(1.0 - lum * lumRollOff, 0.0, 1.0);
        color = mix(vec3(lum * gain), color * gain, 1.0 + 0.3 * (1.0 - gain));
        lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    }
    color = (lum * (whitePt - blackPt) + blackPt) + (color - lum) * sat;
    color = mix(color, vec3(1.0), faceFillAlpha);

    // Optional prominent semantic tint (Glasmio GlassEmphasis.Prominent).
    if (uTintColor.a > 0.001) {
        color = mix(color, uTintColor.rgb, clamp(uTintColor.a, 0.0, 1.0));
    }

    // 4. Curved 3D glass bevel caustic glow.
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

    // Clean 0.8dp crystal outline so light glass separates crisply over white feeds.
    float outerEdge = nativeHighlightStrip(depth, 0.8, 0.45, aa);
    vec3 edgeColor = mix(vec3(0.0), vec3(1.0), dark);
    color = mix(color, edgeColor, outerEdge * mix(0.10, 0.22, dark));

    color = clamp(color, 0.0, 1.0);
    fragColor = vec4(color * coverage, coverage);
}

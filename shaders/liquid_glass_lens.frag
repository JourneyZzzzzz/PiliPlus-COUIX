#version 460 core
#include <flutter/runtime_effect.glsl>

// Glasmio iOS 27 TabBarIndicator Active Magnifying Lens shader.
// Crystal-clear 3D water droplet calibrated against navigation-drag.gif:
// - 1.16x crisp optical magnification in the center (zero milky fog)
// - Fold-free monotonic convex droplet bevel (pow(1-u, 1.65), A=9.2dp on H=14dp)
//   so bar borders curve cleanly WITHOUT doubled dark arcs inside the bubble
// - Vivid 7-band chromatic rainbow edge dispersion + luminous upper-left caustic
// - Clean airy Fresnel contour + blazing ClearHighlight double specular arc

// Slot 0, 1: bar content snapshot origin offset inside lens canvas (logical px).
uniform vec2 uSnapshotOrigin;
// Slot 2, 3: bar content snapshot logical size (width, height).
uniform vec2 uSnapshotSize;
// Slot 4, 5: active lens center (cx, cy) in canvas logical px.
uniform vec2 uLensCenter;
// Slot 6, 7: active lens deformed size (width, height) in logical px.
uniform vec2 uLensSize;
// Slot 8: 0.0..1.0 spring lift progress (0 = resting, 1 = lifted magnifying droplet).
uniform float uLift;
// Slot 9: 0.0 for light mode, 1.0 for dark mode.
uniform float uDark;
// Slot 10: device pixel ratio for crisp SDF anti-aliasing.
uniform float uDpr;
// Slot 11: normalized horizontal drag velocity (-1..1) for directional dispersion.
uniform float uVelocity;

// Sampler 0: crisp snapshot of the rendered navigation bar (feed + glass bar + icons).
uniform sampler2D uBarContent;

out vec4 fragColor;

vec2 safeNormal(vec2 v) {
    return v / max(length(v), 0.000001);
}

vec3 nativeGlassCapsuleField(vec2 p, vec2 center, vec2 size) {
    vec2 halfExtent = max(size * 0.5, vec2(1.0));
    vec2 local = p - center;
    float radius = max(min(halfExtent.x, halfExtent.y), 0.001);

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

vec4 sampleBar(vec2 logicalPos) {
    vec2 safeSnap = max(uSnapshotSize, vec2(1.0));
    vec2 uv = (logicalPos - uSnapshotOrigin) / safeSnap;
    vec2 margin = vec2(0.5) / safeSnap;
    uv = clamp(uv, margin, vec2(1.0) - margin);
    return texture(uBarContent, uv);
}

// Glasmio 7-band spectral chromatic aberration.
vec4 sampleSpectral(vec2 coord, vec2 delta) {
    if (dot(delta, delta) <= 0.0004) {
        vec4 s = sampleBar(coord);
        return vec4(s.rgb / max(s.a, 0.00001), s.a);
    }
    vec3 result = vec3(0.0);
    float alpha = 0.0;
    for (int band = 0; band < 7; ++band) {
        float offset = (3.0 - float(band)) * (1.0 / 3.0);
        vec4 sampleColor = sampleBar(coord + delta * offset);
        vec3 s = sampleColor.rgb / max(sampleColor.a, 0.00001);
        float rw = max(1.0 - float(band) * (1.0 / 3.0), 0.0) * 0.5;
        float gw = max(1.0 - abs(float(band) - 3.0) * (1.0 / 3.0), 0.0) * (1.0 / 3.0);
        float bw = max(1.0 - float(6 - band) * (1.0 / 3.0), 0.0) * 0.5;
        result += vec3(s.r * rw, s.g * gw, s.b * bw);
        alpha += sampleColor.a;
    }
    alpha /= 7.0;
    return vec4(result, alpha);
}

vec3 applyClearHighlight(vec3 backdrop) {
    vec3 v = vec3(
        1.3192 * backdrop.r - 0.0478 * backdrop.g - 0.0047 * backdrop.b + 0.2000,
        -0.0142 * backdrop.r + 1.2856 * backdrop.g - 0.0048 * backdrop.b + 0.2000,
        -0.0142 * backdrop.r - 0.0476 * backdrop.g + 1.3285 * backdrop.b + 0.2000
    );
    return clamp(v, 0.0, 1.0);
}

void main() {
    float lift = clamp(uLift, 0.0, 1.0);
    if (lift <= 0.002) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 p = FlutterFragCoord().xy;
    vec3 field = nativeGlassCapsuleField(p, uLensCenter, uLensSize);
    float sd = field.x;
    vec2 n = field.yz;

    if (sd > 22.0) {
        fragColor = vec4(0.0);
        return;
    }

    float dark = clamp(uDark, 0.0, 1.0);
    float dpr = max(uDpr, 1.0);
    float aa = max((abs(n.x) + abs(n.y)) / dpr, 0.35);
    float coverage = clamp(0.5 - sd / aa, 0.0, 1.0);

    // Clean airy drop shadow under the floating crystal droplet.
    vec2 shadowPos = p - vec2(0.0, 3.5 * lift);
    float shadowSd = nativeGlassCapsuleField(shadowPos, uLensCenter, uLensSize).x;
    float shadowSigma = 8.0;
    float shadowAlpha = exp(-max(shadowSd, 0.0) * max(shadowSd, 0.0) / (2.0 * shadowSigma * shadowSigma))
        * (1.0 - coverage)
        * mix(0.16, 0.38, dark)
        * lift;
    vec4 outPremul = vec4(0.0, 0.0, 0.0, shadowAlpha);

    if (coverage <= 0.001) {
        fragColor = outPremul;
        return;
    }

    float depth = max(-sd, 0.0);

    // 1. Crystal-clear center optical magnification (16% zoom).
    float magnify = 1.0 + 0.16 * lift;
    vec2 magnifiedPos = uLensCenter + (p - uLensCenter) / magnify;

    // 2. Fold-free monotonic convex water-droplet bevel:
    //    H=14dp, p=1.65, A=7.8dp -> max slope 1.65*7.8/14 = 0.92 < 1.0 (zero double-rim folding!).
    float innerH = 14.0;
    float u = clamp(depth / innerH, 0.0, 1.0);
    float bevel = pow(1.0 - u, 1.65);
    float dIn = 7.8 * bevel * lift;
    vec2 refractedPos = magnifiedPos - n * dIn;

    // 3. Delicate 7-band chromatic rainbow shimmer strictly along the curved bubble lip.
    vec2 aberDelta = n * ((2.6 + abs(uVelocity) * 1.6) * bevel * bevel * lift);
    vec4 sampled = sampleSpectral(refractedPos, aberDelta);
    vec3 color = sampled.rgb;

    // Clean luminous crystal clarity inside the droplet (no double-saturated mud!).
    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = clamp(vec3(lum) + (color - vec3(lum)) * (1.0 + 0.06 * lift), 0.0, 1.0);
    color = mix(color, vec3(1.0), mix(0.06, 0.02, dark) * lift);

    // 4. Clean luminous crystal caustic on upper-left bevel + subtle airy depth on lower-right.
    float innerRingBand = smoothstep(0.6, 2.2, depth) * (1.0 - smoothstep(2.6, 6.2, depth));
    vec2 topLight = normalize(vec2(-0.42, -0.91));
    float align = dot(n, topLight);
    float shadowSide = clamp(-align, 0.0, 1.0);
    color *= 1.0 - innerRingBand * mix(0.05, 0.10, dark) * shadowSide * lift;
    color = mix(color, vec3(1.0), innerRingBand * max(align, 0.0) * mix(0.32, 0.24, dark) * lift);

    // Crisp hairline exterior glass edge (visible on light & dark backgrounds).
    float outerEdge = nativeHighlightStrip(depth, 0.80, 0.45, aa);
    vec3 edgeColor = mix(vec3(0.52, 0.54, 0.60), vec3(1.0), dark);
    color = mix(color, edgeColor, outerEdge * mix(0.24, 0.26, dark) * lift);

    // 5. Blazing Glasmio ClearHighlight double specular arc (top-left + bottom-right).
    float specDepth = max(depth - 0.40, 0.0);
    float specStrip = nativeHighlightStrip(specDepth, 1.9, 0.60, aa);
    float clearThreshold = cos(1.308997);
    float keyHi = specStrip * nativeHighlightAngular(align, clearThreshold);
    float fillHi = specStrip * nativeHighlightAngular(-align, clearThreshold);
    float specMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.80;
    vec3 clearSpec = mix(applyClearHighlight(color), vec3(1.0), mix(0.86, 0.68, dark));
    color = mix(color, clearSpec, clamp(specMask * mix(0.97, 0.90, dark) * lift, 0.0, 0.99));

    color = clamp(color, 0.0, 1.0);
    float lensAlpha = coverage * lift;
    vec4 lensPremul = vec4(color * lensAlpha, lensAlpha);

    fragColor = lensPremul + outPremul * (1.0 - lensPremul.a);
}

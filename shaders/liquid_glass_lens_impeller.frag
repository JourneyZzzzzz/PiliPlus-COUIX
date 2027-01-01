#version 460 core
#include <flutter/runtime_effect.glsl>

// Real-time Impeller BackdropFilter Active Magnifying Droplet Lens shader.
// Runs directly on the live GPU framebuffer AFTER the glass bar + crisp icons
// have rendered — zero toImageSync() stalls, 144Hz butter-smooth dragging!
//
// Engine-injected uniforms (STRICT ORDER required by ui.ImageFilter.shader):
//   Slot 0, 1: uTextureSize (physical px size of live framebuffer).
//   Sampler 0: uBackdrop    (live GPU framebuffer containing bar + icons + feed).

uniform vec2 uTextureSize;
// Slot 2, 3: parent bar surface top-left in physical px.
uniform vec2 uSurfaceOriginPx;
// Slot 4, 5: physical px per logical dp of parent bar surface.
uniform vec2 uSurfaceScalePx;
// Slot 6, 7: active lens center (cx, cy) in bar-local logical dp.
uniform vec2 uLensCenter;
// Slot 8, 9: active lens size (width, height) in logical dp.
uniform vec2 uLensSize;
// Slot 10: 0.0..1.0 spring lift progress.
uniform float uLift;
// Slot 11: 0.0 for light mode, 1.0 for dark mode.
uniform float uDark;
// Slot 12: device pixel ratio.
uniform float uDpr;
// Slot 13: normalized horizontal drag velocity (-1..1).
uniform float uVelocity;

uniform sampler2D uBackdrop;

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

// 4-tap manual bilinear sample so Impeller's nearest-neighbor backdrop sampler
// never shows stair-stepping on magnified icons or curved refracted edges.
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

// Subtle 3-band RGB chromatic dispersion strictly on the curved droplet rim.
vec3 sampleSpectralLogical(vec2 coord, vec2 delta) {
    if (dot(delta, delta) <= 0.01) {
        return sampleBilinearLogical(coord);
    }
    vec3 rS = sampleBilinearLogical(coord + delta);
    vec3 gS = sampleBilinearLogical(coord);
    vec3 bS = sampleBilinearLogical(coord - delta);
    return vec3(rS.r, gS.g, bS.b);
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

    vec2 safeScale = max(uSurfaceScalePx, vec2(0.01));
    vec2 p = (FlutterFragCoord().xy - uSurfaceOriginPx) / safeScale;

    vec3 field = nativeGlassCapsuleField(p, uLensCenter, uLensSize);
    float sd = field.x;
    vec2 n = field.yz;

    if (sd > 20.0) {
        fragColor = vec4(0.0);
        return;
    }

    float dark = clamp(uDark, 0.0, 1.0);
    float dpr = max(uDpr, 1.0);
    float aa = max(1.0 / dpr, 0.25);
    float coverage = clamp(0.5 - sd / aa, 0.0, 1.0);

    // Soft airy drop shadow under the floating crystal droplet.
    float shadowSd = sd - n.y * (3.5 * lift);
    float shadowSigma = 7.5;
    float shadowAlpha = exp(-max(shadowSd, 0.0) * max(shadowSd, 0.0) / (2.0 * shadowSigma * shadowSigma))
        * (1.0 - coverage)
        * mix(0.15, 0.34, dark)
        * lift;
    vec4 outPremul = vec4(0.0, 0.0, 0.0, shadowAlpha);

    if (coverage <= 0.001) {
        fragColor = outPremul;
        return;
    }

    float depth = max(-sd, 0.0);

    // 1. Center optical magnification (16% zoom).
    float magnify = 1.0 + 0.16 * lift;
    vec2 magnifiedPos = uLensCenter + (p - uLensCenter) / magnify;

    // 2. Fold-free convex water-droplet bevel.
    float innerH = 15.0;
    float u = clamp(depth / innerH, 0.0, 1.0);
    float bevel = pow(1.0 - u, 1.55);
    float dIn = 8.8 * bevel * lift;
    vec2 refractedPos = magnifiedPos - n * dIn;

    // 3. Subtle chromatic dispersion on the curved lip.
    vec2 aberDelta = n * ((1.6 + abs(uVelocity) * 1.0) * bevel * bevel * lift);
    vec3 color = sampleSpectralLogical(refractedPos, aberDelta);

    // Gentle optical clarity sheen.
    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = clamp(vec3(lum) + (color - vec3(lum)) * (1.0 + 0.08 * lift), 0.0, 1.0);
    color = mix(color, vec3(1.0), mix(0.03, 0.015, dark) * lift);

    // 4. Upper-left bevel caustic + soft depth on lower-right.
    float innerRingBand = smoothstep(0.5, 2.0, depth) * (1.0 - smoothstep(2.4, 6.0, depth));
    vec2 topLight = normalize(vec2(-0.42, -0.91));
    float align = dot(n, topLight);
    float shadowSide = clamp(-align, 0.0, 1.0);
    color *= 1.0 - innerRingBand * mix(0.06, 0.10, dark) * shadowSide * lift;
    color = mix(color, vec3(1.0), innerRingBand * max(align, 0.0) * mix(0.22, 0.16, dark) * lift);

    // Hairline exterior glass contour.
    float outerEdge = nativeHighlightStrip(depth, 0.85, 0.40, aa);
    vec3 edgeColor = mix(vec3(0.46, 0.48, 0.54), vec3(1.0), dark);
    color = mix(color, edgeColor, outerEdge * mix(0.20, 0.24, dark) * lift);

    // 5. Soft iOS 26 ClearHighlight double specular arc.
    float specDepth = max(depth - 0.30, 0.0);
    float specStrip = nativeHighlightStrip(specDepth, 1.40, 0.68, aa);
    float clearThreshold = cos(1.308997);
    float keyHi = specStrip * nativeHighlightAngular(align, clearThreshold);
    float fillHi = specStrip * nativeHighlightAngular(-align, clearThreshold);
    float specMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.65;
    vec3 clearSpec = applyClearHighlight(color);
    color = mix(color, clearSpec, clamp(specMask * 0.52 * lift, 0.0, 1.0));

    color = clamp(color, 0.0, 1.0);
    float lensAlpha = coverage * lift;
    vec4 lensPremul = vec4(color * lensAlpha, lensAlpha);

    fragColor = lensPremul + outPremul * (1.0 - lensPremul.a);
}

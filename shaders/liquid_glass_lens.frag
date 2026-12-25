#version 460 core
#include <flutter/runtime_effect.glsl>

// Glasmio iOS 27 TabBarIndicator Active Magnifying Lens shader ported to Flutter GLSL.
// Sources in NEORUAA/Glasmio:
// - GlassSdf.kt (uniform capsule supercircle_sdf)
// - NavigationIndicatorGeometry.kt (RefractionHeight=10dp, RefractionAmount=14dp)
// - NativeGlassRefraction.kt (7-band spectral chromatic aberration)
// - NavigationMaterialRenderer.kt (Clear glass recipe: sat=1.06, black=0.125, white=1.08)
// - NativeGlassEdges.kt (Clear specular rim angle cos(1.309) + soft lifted drop shadow)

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
// Slot 11: normalized horizontal drag velocity (-1..1) for subtle optical shear.
uniform float uVelocity;

// Sampler 0: crisp snapshot of the rendered navigation bar (glass bar + icons + labels).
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

float nativeGlassDisplacement(float sd, float inverseHeight, float signedAmount) {
    float u = clamp(-sd * inverseHeight, 0.0, 1.0);
    return signedAmount * (1.0 - clamp(sqrt(u * (2.0 - u)), 0.0, 1.0));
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

// Glasmio NativeGlassRefraction.kt 7-band spectral chromatic aberration.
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

    // Early out outside shadow halo.
    if (sd > 14.0) {
        fragColor = vec4(0.0);
        return;
    }

    float dark = clamp(uDark, 0.0, 1.0);
    float dpr = max(uDpr, 1.0);
    float aa = max((abs(n.x) + abs(n.y)) / dpr, 0.4);
    float coverage = clamp(0.5 - sd / aa, 0.0, 1.0);

    // Soft lifted drop shadow under the glass droplet.
    vec2 shadowPos = p - vec2(0.0, 2.5 * lift);
    float shadowSd = nativeGlassCapsuleField(shadowPos, uLensCenter, uLensSize).x;
    float shadowSigma = 7.5;
    float shadowAlpha = exp(-max(shadowSd, 0.0) * max(shadowSd, 0.0) / (2.0 * shadowSigma * shadowSigma))
        * (1.0 - coverage)
        * mix(0.14, 0.34, dark)
        * lift;
    vec4 outPremul = vec4(0.0, 0.0, 0.0, shadowAlpha);

    if (coverage <= 0.001) {
        fragColor = outPremul;
        return;
    }

    // 1. Center dome optical magnification (subtle 10% zoom under the glass lens).
    float magnify = 1.0 + 0.10 * lift;
    vec2 magnifiedPos = uLensCenter + (p - uLensCenter) / magnify;

    // 2. Glasmio TabBarIndicator refraction (Height = 10dp, Amount = 14dp).
    float refractDisp = nativeGlassDisplacement(sd, 1.0 / 10.0, -14.0 * lift);
    vec2 refractedPos = magnifiedPos + n * refractDisp;

    // 3. 7-band spectral chromatic aberration concentrated along the curved glass rim.
    float aberMag = nativeGlassDisplacement(sd, 1.0 / 9.5, (2.6 + abs(uVelocity) * 1.1) * lift);
    vec2 aberDelta = n * aberMag;
    vec4 sampled = sampleSpectral(refractedPos, aberDelta);
    vec3 color = sampled.rgb;

    // 4. Glasmio Clear Glass material response (sat=1.06, black=0.125, white=1.08),
    // blended gently so icons/labels remain crystal-sharp with clear optical depth.
    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    vec3 clearFace = (lum * (1.08 - 0.125) + 0.125) + (color - lum) * 1.06;
    color = mix(color, clearFace, mix(0.24, 0.32, dark) * lift);

    // Subtle glass dome fresnel sheen near rim + slight top caustic brighten.
    float rimDepth = clamp(-sd / 8.0, 0.0, 1.0);
    float fresnel = (1.0 - rimDepth) * (1.0 - rimDepth);
    vec2 topLight = normalize(vec2(-0.45, -0.89));
    float domeSheen = fresnel * mix(0.18, 0.14, dark) * (0.65 + 0.35 * max(dot(n, topLight), 0.0));
    color = mix(color, vec3(1.0), domeSheen * lift);

    // 5. Crisp Clear specular rim highlight (Glasmio Clear angle cos(1.308997)).
    float rimStrip = nativeHighlightStrip(-sd, 1.45, 0.65, aa);
    float clearThreshold = cos(1.308997);
    float keyHi = rimStrip * nativeHighlightAngular(dot(n, topLight), clearThreshold);
    float fillHi = rimStrip * nativeHighlightAngular(dot(n, -topLight), clearThreshold);
    float specMask = nativeHighlightBias(keyHi, 0.5) + nativeHighlightBias(fillHi, 0.5) * 0.75;
    color = mix(color, vec3(1.0), clamp(specMask * mix(0.92, 0.78, dark) * lift, 0.0, 0.96));

    // Subtle crisp border to separate the crystal lens from light surfaces.
    float edgeStroke = nativeHighlightStrip(-sd, 0.75, 0.5, aa);
    color = mix(color, mix(vec3(0.0), vec3(1.0), dark), edgeStroke * mix(0.08, 0.18, dark) * lift);

    color = clamp(color, 0.0, 1.0);
    float lensAlpha = coverage * lift;
    vec4 lensPremul = vec4(color * lensAlpha, lensAlpha);

    // Source-over composite lens on top of its own lifted drop shadow.
    fragColor = lensPremul + outPremul * (1.0 - lensPremul.a);
}

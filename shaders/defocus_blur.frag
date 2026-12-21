#version 460 core
#include <flutter/runtime_effect.glsl>

// Slot 0, 1: automatically populated by Flutter engine for ImageFilter.shader.
uniform vec2 uSize;
// Slot 2: maximum optical defocus radius in physical pixels.
uniform float uMaxRadius;
// Slot 3: header height in physical pixels (top of screen to bottom of tab bar).
uniform float uHeaderHeight;
// Sampler 0: automatically bound to the BackdropFilter background snapshot.
uniform sampler2D uTexture;

out vec4 fragColor;

const float GOLDEN_ANGLE = 2.39996323;
const int SAMPLES = 24;

// Interleaved Gradient Noise (Jimenez 2014) produces blue-noise-like rotation
// that removes concentric bokeh ring artifacts without visible low-freq grain.
float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 safeSize = max(uSize, vec2(1.0));
    vec2 uv = fragCoord / safeSize;

    // Continuous vertical defocus profile: full bokeh behind status bar and
    // upper header, easing smoothly to 0.0 across the lower tab feather zone.
    float yNorm = clamp(fragCoord.y / max(uHeaderHeight, 1.0), 0.0, 1.0);
    float strength = 1.0 - smoothstep(0.28, 1.0, yNorm);
    strength = strength * strength;

    vec2 sampleUv = uv;
#ifdef IMPELLER_TARGET_OPENGLES
    sampleUv.y = 1.0 - sampleUv.y;
#endif

    vec2 minUv = vec2(0.5) / safeSize;
    vec2 maxUv = vec2(1.0) - minUv;
    vec2 centerUv = clamp(sampleUv, minUv, maxUv);

    if (strength <= 0.002 || uMaxRadius <= 0.5) {
        fragColor = texture(uTexture, centerUv);
        return;
    }

    float radius = uMaxRadius * strength;
    vec2 texel = 1.0 / safeSize;
    float angleOffset = ign(fragCoord) * 6.2831853;

    vec4 acc = texture(uTexture, centerUv);
    float totalWeight = 1.0;

    for (int i = 0; i < SAMPLES; i++) {
        float fi = float(i) + 0.5;
        float rNorm = sqrt(fi / float(SAMPLES));
        float theta = fi * GOLDEN_ANGLE + angleOffset;
        vec2 offset = vec2(cos(theta), sin(theta)) * (rNorm * radius) * texel;
        float w = 1.0 - 0.25 * rNorm;
        vec2 tapUv = clamp(sampleUv + offset, minUv, maxUv);
        acc += texture(uTexture, tapUv) * w;
        totalWeight += w;
    }

    fragColor = acc / totalWeight;
}

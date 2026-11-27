#version 460 core

#include <flutter/runtime_effect.glsl>

// Home background, Liquid: pastel colours that swirl like marbled liquid or
// smoke over a near-white base. Domain-warped noise (a noise field bent by
// two more noise fields) gives the slow, folding swirl.
uniform vec2 uSize;
uniform float uTime;
uniform float uStrength; // 0 = only the base, 1 = full colour
uniform vec4 uBase;
uniform vec4 uC1;
uniform vec4 uC2;
uniform vec4 uC3;
uniform vec4 uC4;

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Three octaves: the shapes are soft, so finer detail would be wasted work.
float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 3; i++) {
    v += a * noise(p);
    p = m * p;
    a *= 0.5;
  }
  return v / 0.875;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  // Scale by the short side so the swirls keep their size on any screen.
  vec2 p = frag / min(uSize.x, uSize.y) * 1.25;
  float t = uTime * 0.045;

  vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3) - t));
  vec2 r = vec2(fbm(p + 2.6 * q + vec2(1.7, 9.2) + 0.6 * t),
                fbm(p + 2.6 * q + vec2(8.3, 2.8) - 0.4 * t));
  float f = fbm(p + 2.6 * r);

  vec3 col = uBase.rgb;
  col = mix(col, uC1.rgb, smoothstep(0.30, 0.68, f) * uC1.a);
  col = mix(col, uC2.rgb, smoothstep(0.50, 0.90, length(q)) * uC2.a);
  col = mix(col, uC3.rgb, smoothstep(0.48, 0.74, r.x) * uC3.a);
  col = mix(col, uC4.rgb, smoothstep(0.50, 0.78, r.y * f * 1.7) * uC4.a);
  col = mix(uBase.rgb, col, uStrength);

  // A still, fine grain: keeps the soft gradients from banding.
  col += (hash(frag) - 0.5) * 0.022;
  fragColor = vec4(col, 1.0);
}

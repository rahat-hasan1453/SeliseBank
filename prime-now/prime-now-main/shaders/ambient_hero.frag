#version 460 core

#include <flutter/runtime_effect.glsl>

// Home hero (dark Home, Figma "Homepage" 270:28718): broad beams of blue
// light drifting slowly across deep navy. In Figma this is a video under a
// σ25 blur and a 50% grey plate; here the beams are drawn already soft, so
// no blur pass is needed on top.
uniform vec2 uSize;
uniform float uTime;
uniform float uStrength; // 0 = only the base, 1 = full colour
uniform vec4 uBase;      // navy
uniform vec4 uC1;        // beam light
uniform vec4 uC2;        // beam deep
uniform vec4 uC3;        // glow at the top
uniform vec4 uC4;        // shade at the bottom

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float beam(float x, float center, float width) {
  float d = (x - center) / width;
  return exp(-d * d);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize.x; // width-normalised, so beams keep their slant
  float v = frag.y / uSize.y;
  float t = uTime * 0.06;

  // Beams run from lower left to upper right.
  float a = radians(-32.0);
  vec2 r = vec2(cos(a) * uv.x - sin(a) * uv.y, sin(a) * uv.x + cos(a) * uv.y);
  float x = r.x + 0.05 * sin(r.y * 2.6 + t * 2.0);

  float b1 = beam(x, 0.18 + 0.10 * sin(t * 1.3), 0.10);
  float b2 = beam(x, 0.58 + 0.12 * sin(t * 0.9 + 1.7), 0.14);
  float b3 = beam(x, 0.95 + 0.10 * sin(t * 1.1 + 3.1), 0.09);

  // Each beam brightens and dims along its length.
  float along = 0.55 + 0.45 * sin(r.y * 2.2 - t * 1.6);

  vec3 col = uBase.rgb;
  col = mix(col, uC2.rgb, clamp((b1 * 0.8 + b2) * along * uC2.a, 0.0, 1.0));
  col = mix(col, uC1.rgb, clamp((b1 * 0.8 + b2 * 0.45 + b3 * 1.0) * along * uC1.a, 0.0, 1.0));
  col = mix(col, uC3.rgb, uC3.a * (1.0 - smoothstep(0.0, 0.6, v)) * 0.5);
  col = mix(col, uC4.rgb, uC4.a * smoothstep(0.45, 1.0, v));
  col = mix(uBase.rgb, col, uStrength);

  col += (hash(frag) - 0.5) * 0.015;
  fragColor = vec4(col, 1.0);
}

#version 460 core

#include <flutter/runtime_effect.glsl>

// Home background, Silk: one ribbon of colour folds slowly across the top
// of a near-white, grainy screen. Each fold has one crisp edge and a soft
// fall-off on the other side, like light on a bent sheet of silk.
uniform vec2 uSize;
uniform float uTime;
uniform float uStrength; // 0 = only the base, 1 = full colour
uniform vec4 uBase;
uniform vec4 uC1; // ribbon, light
uniform vec4 uC2; // ribbon, deep (next to the crisp edge)
uniform vec4 uC3; // the bloom beside the ribbon
uniform vec2 uCenter; // where the ribbon sits, 0..1 of the screen

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

// A smooth S: -1 .. 1.
float s(float x) { return x / sqrt(1.0 + x * x); }

// One fold. Returns its intensity and, in [deep], how close to the edge.
float fold(vec2 p, float amp, float k, float angle, float shift, out float deep) {
  float ca = cos(angle);
  float sa = sin(angle);
  vec2 r = vec2(ca * p.x - sa * p.y, sa * p.x + ca * p.y);
  float d = r.y - amp * s(k * (r.x - shift));
  float env = exp(-r.x * r.x * 1.4);              // fades out at the ends
  float edge = smoothstep(-0.0025, 0.0025, d);    // the crisp side
  float body = exp(-max(d, 0.0) * 4.5);           // fall-off on the far side
  float halo = exp(min(d, 0.0) * 40.0) * 0.28;    // faint glow past the edge
  deep = exp(-max(d, 0.0) * 12.0) * edge;
  return (edge * body + (1.0 - edge) * halo) * env;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag - uCenter * uSize) / uSize.x;
  float t = uTime * 0.22;

  float d1;
  float d2;
  float f1 = fold(p, 0.28 + 0.07 * sin(t * 0.7), 4.5 + 1.5 * sin(t * 0.5),
                  -0.55 + 0.22 * sin(t * 0.31), 0.05 * sin(t * 0.43), d1);
  float f2 = fold(p + vec2(0.10, -0.12), 0.22 + 0.06 * cos(t * 0.6), 4.0 + 1.2 * cos(t * 0.37),
                  -0.35 + 0.25 * cos(t * 0.27), 0.08 * cos(t * 0.5), d2);

  vec3 ribbon1 = mix(uC1.rgb, uC2.rgb, d1);
  vec3 ribbon2 = mix(uC1.rgb, uC2.rgb, d2 * 0.7);

  // A soft bloom that drifts around the ribbon.
  vec2 bc = vec2(-0.12 + 0.10 * sin(t * 0.41), 0.04 + 0.06 * cos(t * 0.33));
  float bloom = exp(-dot(p - bc, p - bc) * 7.0) * 0.55 * uC3.a;

  vec3 col = uBase.rgb;
  col = mix(col, uC3.rgb, bloom);
  col = mix(col, ribbon2, clamp(f2 * 0.6 * uC1.a, 0.0, 1.0));
  col = mix(col, ribbon1, clamp(f1 * uC1.a, 0.0, 1.0));
  col = mix(uBase.rgb, col, uStrength);

  col += (hash(frag) - 0.5) * 0.03;
  fragColor = vec4(col, 1.0);
}

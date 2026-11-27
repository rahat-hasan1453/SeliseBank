#version 460 core

#include <flutter/runtime_effect.glsl>

// Home background, Mesh: four soft colour points drift on slow, looping
// paths and melt into each other (a moving mesh gradient), over a
// near-white base that keeps its own share of the screen.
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

// Where colour point [i] is at time [t], in 0..1 screen space.
vec2 point(float i, float t) {
  return vec2(0.5 + 0.46 * sin(t * (0.61 + 0.13 * i) + i * 2.1),
              0.5 + 0.44 * cos(t * (0.47 + 0.11 * i) + i * 1.37));
}

float weight(vec2 uv, vec2 c, float aspect) {
  vec2 d = uv - c;
  d.x *= aspect;
  return 1.0 / (pow(dot(d, d), 1.7) + 0.004);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  float aspect = uSize.x / uSize.y;
  float t = uTime * 0.11;

  // A gentle bend so the borders between colours aren't round.
  uv += 0.05 * vec2(sin(uv.y * 3.1 + t * 1.3), cos(uv.x * 2.7 - t * 1.1));

  float w1 = weight(uv, point(0.0, t), aspect) * uC1.a;
  float w2 = weight(uv, point(1.0, t), aspect) * uC2.a;
  float w3 = weight(uv, point(2.0, t), aspect) * uC3.a;
  float w4 = weight(uv, point(3.0, t), aspect) * uC4.a;
  float wb = 14.0; // the base's own pull: white space between the colours

  vec3 col = (uC1.rgb * w1 + uC2.rgb * w2 + uC3.rgb * w3 + uC4.rgb * w4 + uBase.rgb * wb) /
             (w1 + w2 + w3 + w4 + wb);
  col = mix(uBase.rgb, col, uStrength);

  col += (hash(frag) - 0.5) * 0.022;
  fragColor = vec4(col, 1.0);
}

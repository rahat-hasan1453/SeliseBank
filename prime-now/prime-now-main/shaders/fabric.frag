#version 460 core

#include <flutter/runtime_effect.glsl>

// Primary button surface: the button's two-colour gradient carried by soft,
// slowly moving folds, like satin. Crests catch a faint sheen.
uniform vec2 uSize;
uniform float uTime;
uniform vec4 uColorA; // gradient start (deep violet)
uniform vec4 uColorB; // gradient end (soft violet)

out vec4 fragColor;

void main() {
  vec2 p = FlutterFragCoord().xy / uSize;
  // Aspect-correct x so folds keep their shape on wide buttons.
  vec2 q = vec2(p.x * uSize.x / uSize.y, p.y);
  float t = uTime;

  // Domain-warped coordinate: two slow waves bend the folds.
  float warp = 0.55 * sin(q.y * 1.8 + t * 0.8) + 0.35 * sin(q.x * 0.4 - t * 0.5);
  float w = q.x * 0.38 + warp;
  float fold = 0.5 + 0.5 * sin(w * 1.5 - t * 1.05 + 0.9 * sin(q.y * 2.4 + t * 0.6));

  // The original diagonal gradient (deep at bottom-left, soft at top-right).
  float base = clamp(p.x * 0.75 + (1.0 - p.y) * 0.25, 0.0, 1.0);
  float m = clamp(base * 0.7 + fold * 0.45 - 0.12, 0.0, 1.0);
  vec3 col = mix(uColorA.rgb, uColorB.rgb, smoothstep(0.0, 1.0, m));

  // Light on the crests, a touch of shade in the troughs.
  col += smoothstep(0.75, 1.0, fold) * 0.10;
  col *= 0.93 + 0.07 * fold;

  fragColor = vec4(col, 1.0);
}

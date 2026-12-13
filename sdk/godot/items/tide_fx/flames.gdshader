// SPDX-License-Identifier: MIT
// Godot port of Small Magic 2.2.1, src/flames.js. Copyright (c) 2026 Patch.
// See SMALL_MAGIC_LICENSE.txt in this directory.
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled, fog_disabled;

#include "noise.gdshaderinc"
uniform float heat=1.;
uniform float fade=1.;
uniform float lean=0.;
varying vec3 vQ;
vec3 fireCol(float hot) {
  vec3 c = mix(vec3(0.6, 0.03, 0.0), vec3(1.0, 0.24, 0.02), smoothstep(0.0, 0.32, hot));
  c = mix(c, vec3(1.0, 0.6, 0.1), smoothstep(0.28, 0.62, hot));
  c = mix(c, vec3(1.0, 0.92, 0.6), smoothstep(0.62, 0.98, hot));
  // (its heart is brighter than a screen can show: the page lets that glow)
  return c * (1.0 + 1.6 * hot * hot);
}
void vertex() {
 // Multiple upright cards in one mesh, with a different foot for each.
 vec3 eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
 vec2 f=normalize(eye.xz-VERTEX.xz+vec2(.0001,0.));
 vec2 side=vec2(-f.y,f.x);
 VERTEX.xz+=side*(UV.x*2.-1.)*UV2.x;
 VERTEX.y+=UV.y*UV2.y;
 vQ=VERTEX*1.6;
 VERTEX.xz+=side*lean*UV.y*UV.y;
}
void fragment() {
 float y=UV.y,across=UV.x*2.-1.;
 float rise = pow(clamp(heat, 0.0, 1.0), 0.6);
        // Everything below is a matter of where the point is in the world (as it stood before the wind leaned it).
        // tongues: each sways more the higher it goes
        vec2 p = vQ.xz + (vec2(aNoise(vec2(vQ.x * 0.7 + vQ.z * 0.5, vQ.y * 0.8 - TIME * 1.6)), aNoise(vec2(vQ.z * 0.7 - vQ.x * 0.5 + 9.0, vQ.y * 0.8 - TIME * 1.6))) - 0.5) * 0.8 * y;
        // the fire stands higher here and lower there, and that wanders (mostly low, and here and there one that stands tall)
        float tn = aNoise3(vec3(p * 2.2, TIME * 0.9)) * 0.6 + aNoise3(vec3(p * 5.5 + 7.0, TIME * 1.8)) * 0.4;
        float top = min(0.14 + 1.5 * tn * tn, 1.0);
        // the air eats at it, upward and fast
        float lick = aNoise3(vec3(p.x * 2.6, vQ.y * 2.3 - TIME * 3.6, p.y * 2.6)) * 0.6 + aNoise3(vec3(p.x * 6.5, vQ.y * 5.2 - TIME * 6.0, p.y * 6.5)) * 0.4;
        float d = (top * rise - y) + (lick - 0.5) * 0.6 * (0.35 + y) * min(1.0, rise * 1.6 + 0.08);
        float side = 1.0 - smoothstep(0.5, 1.0, abs(across));
        d = d * side - (1.0 - side) * 0.35;
        float a = smoothstep(0.0, 0.05, d);
        // scraps of flame come away above it
        float scrap = smoothstep(0.74, 0.82, lick) * step(0.0, -d) * (1.0 - smoothstep(0.0, 0.3, -d)) * side;
        // hot at its heart and low down, redder at its edge and its top, and streaked upward as fire is
        float streak = aNoise3(vec3(p.x * 8.0, vQ.y * 1.4 - TIME * 4.5, p.y * 8.0));
        float hot = clamp(smoothstep(0.0, 0.5, d) * (1.0 - 0.5 * y) + (streak - 0.5) * 0.3, 0.0, 1.0) * a + scrap * 0.3;

 a=max(a,scrap*rise)*smoothstep(0.,.14,y+(lick-.5)*.09);
 ALBEDO=fireCol(hot);
 ALPHA=a*fade;
}

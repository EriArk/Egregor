// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;

// Each light has a small box in fixture space (-1..1). Evaluate the smooth
// density along the ray analytically, without a depth copy or screen march.
uniform vec3 radiance;
uniform float gain=1.;
uniform float baffles = 0.0;
varying vec3 point;
varying flat vec3 eye;
void vertex() {
    point = VERTEX;
    eye = inverse(MODELVIEW_MATRIX)[3].xyz;
}
void fragment() {
    vec3 ray = normalize(point-eye);
    vec3 nearest = point - ray*dot(point,ray);
    float chord2 = max(0.,1.-dot(nearest,nearest));
    // Integral of (1-r²)² on this chord, with a tighter core at the lamp.
    float integral = chord2*chord2*sqrt(chord2);
    float down = clamp(.5-.5*nearest.y,0.,1.);
    float aperture = mix(.18,.78,down);
    float width = dot(nearest.xz,nearest.xz)/aperture;
    float strength = integral*exp2(-3.*width)*(1.35-down);
    float slot = sin(nearest.x*17.+nearest.y*1.6);
    strength *= 1.-baffles*smoothstep(.09,.67,abs(slot));
    // Fade before the near plane can cut a hard edge across the camera.
    float outside = max(max(abs(eye.x),abs(eye.y)),abs(eye.z));
    ALBEDO = radiance*gain;
    ALPHA = min(1.,strength)*smoothstep(1.17,1.85,outside);
}

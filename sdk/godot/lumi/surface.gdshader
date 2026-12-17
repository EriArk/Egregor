// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
instance uniform float pulse : instance_index(0) = 1.0;
void fragment() {
 vec3 dye = COLOR.rgb;
 float m = UV2.y;
 float rim = pow(1. - clamp(dot(NORMAL,VIEW),0.,1.),3.);
 ALBEDO = dye;
 ROUGHNESS = mix(0.79, 0.27, m);
 METALLIC = m * .68;
 SPECULAR = .33;
 EMISSION = dye * (.065 + rim * .23 + UV2.x * pulse);
 // Both the painted face and the vertex palette are authored in linear light.
 // Compatibility shades in sRGB and sums reflected and emitted light there.
 if (OUTPUT_IS_SRGB) {
  ALBEDO=sqrt(max(dye,vec3(0.)));
  EMISSION=.73*sqrt(max(EMISSION,vec3(0.)));
 }
}

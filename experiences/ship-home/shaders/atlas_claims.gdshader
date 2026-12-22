// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float opacity=1.;
void fragment(){
 // UV.x is zero at the exterior edge of each triangle in the cell fan.
 float pixels=UV.x/max(.000001,fwidth(UV.x));
 float rim=1.-smoothstep(.25,1.18,pixels);
 ALBEDO=OUTPUT_IS_SRGB?sqrt(COLOR.rgb):COLOR.rgb;
 ALPHA=opacity*(.084+.036*(1.-UV.x)+.48*rim);
}

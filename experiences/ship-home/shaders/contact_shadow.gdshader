// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
 vec2 p=UV*2.-1.;
 float heel=1.-smoothstep(.045,.36,dot(p,p));
 vec2 skew=p-vec2(.24,.20);
 float penumbra=1.-smoothstep(.06,.52,dot(skew,skew));
 ALBEDO=vec3(.008,.019,.037);
 ALPHA=.37*heel+.22*penumbra;
}

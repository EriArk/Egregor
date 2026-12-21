// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform float signal_pulse = 0.;
varying vec3 tint;
varying vec2 corner;
varying float facing;

void vertex() {
	vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 n=mat3(MODELVIEW_MATRIX)*NORMAL;
	float seen=dot(n,normalize(-p.xyz));
	facing=smoothstep(-.26,.46,seen);
	p.xy+=UV;
	// Bring the scatter just ahead of the lens, keeping the supporting
	// armour, cabin frames and pressure doors in front of lights they hide.
	p.z+=min(.026,abs(UV.x)*.115);
	POSITION=PROJECTION_MATRIX*p;
	corner=sign(UV);
	tint=pow(max(COLOR.rgb,vec3(.001)),vec3(2.36));
}
void fragment() {
	float d=length(corner);
	float core=max(0.,1.-d);
	float halo=core*core*core*(.286+.59*core*core);
	float response=max(0., signal_pulse);
	ALBEDO=tint*(1.+response*6.4);
	ALPHA=halo*facing;
}

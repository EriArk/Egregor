// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;

uniform float cycle = 0.;
uniform float travel = 3.75;
varying float pulse;

void vertex() {
	float t=fract(cycle+INSTANCE_CUSTOM.r);
	vec2 axis=normalize(VERTEX.xz);
	float width=length(VERTEX.xz)-.5;
	// Same four pulses and travel as the stock drive. The thin filament
	// and its surrounding halo fan out beneath the active ceramic lens.
	float rim=mix(.214,.518,t);
	VERTEX.xz=axis*(rim+width*.793);
	VERTEX.y=VERTEX.y*.56-t*travel;
	pulse=smoothstep(.0,.085,t)*(1.-smoothstep(.701,1.,t));
}
void fragment() {
	float edge=clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.);
	float core=pow(edge,12.);
	ALBEDO=mix(vec3(.018,.79,.615),vec3(.349,1.,.854),core*.93);
	ALPHA=pulse*(.078+.16*edge+1.03*core);
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Outside faces only. No screen read or additional pass through the
// rear wall. The trees, gilt tie bars and lanterns behind them are solid.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
uniform vec3 bloom : source_color;
uniform float phase;
varying vec3 dye;
varying vec3 sheet;

void vertex() {
	dye = mix(pow(COLOR.rgb,vec3(2.2)),bloom,.2);
	sheet = VERTEX;
}

void fragment() {
	float slope = clamp(dot(VIEW,NORMAL), 0., 1.);
	float lip = pow(1. - slope, 2.);
	vec3 vista = reflect(-VIEW,NORMAL);
	float beam = vista.y + vista.x*.28 + .062*sin(phase+TIME*PI/10.);
	float pearl = pow(max(0., 1. - abs(beam-.16)), 17.);
	float band = dot(sheet,vec3(.096,.068,.032)) + .065*sin(phase+TIME*PI/9.);
	float shine = 1. - smoothstep(.008,.043,abs(fract(band)-.5));
	shine *= 1. - smoothstep(.035,.22,fwidth(band));
	vec3 pigment = dye*(.75 + lip*.68) + vec3(.47,.71,.86)*(pearl + shine*.52);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(pigment,vec3(0.))) : pigment;
	ALPHA = .18 + lip*.31 + .13*pearl + .12*shine;
}

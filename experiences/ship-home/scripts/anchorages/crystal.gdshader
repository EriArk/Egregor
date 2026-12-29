// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 signal_colour : source_color;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 pane;
varying vec3 tint;

void vertex(){
	pane=VERTEX;
	tint=COLOR.rgb;
}

void fragment(){
	float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	float film=texture(grain,pane.xz*.301+pane.y*.409).b;
	bool vault=pane.y>3.21;
	vec3 ink=vault ? mix(signal_colour,tint,.634):vec3(.21,.39,.526);
	float distance_fade=smoothstep(3.,14.,length(VERTEX));
	ALBEDO=ink*(.57+.46*film)+vec3(1.,.41,.08)*distance_fade*.615;
	ALPHA=(vault?.143:.041)+.219*edge+.076*distance_fade;
}

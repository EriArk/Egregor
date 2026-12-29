// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_add, depth_draw_never;
#include "res://shaders/geode_life/contact.gdshaderinc"
varying vec4 glow;

void vertex() {
	vec4 g = INSTANCE_CUSTOM;
	vec3 p = (local_from_world*MODEL_MATRIX)[3].xyz;
	vec3 response = arrival(p);
	float t = clock.x;
	float a = t*(.69+.38*g.y)+6.283185*g.x;
	float open = max(response.x,response.y);
	float burst = response.z;
	float lift = 1. - smoothstep(.0, .77, abs((g.z<.5 ? clock.y : clock.z)-.58));
	bool group = g.z<.2 || g.z>.8;
	if (group) {
		open = max(open, open_at(g.z<.5 ? clock.y : clock.z));
		burst += .53*lift;
	}
	vec3 offset = vec3(.0);
	float radius = group ? 1.32 : .72;
	float amount = group ? .13+.42*open : .165+.18*open;
	if (g.w>.88) {
		float circle = .087+.17*g.y+.076*burst;
		offset = vec3(cos(a)*circle,.153+.247*sin(a*1.32)+.34*open+.44*burst,sin(a)*circle);
		radius = (.071+.084*g.y)*(1.+.53*open);
		amount = (.33+.72*open)*(.68+.32*sin(3.1*a));
	}
	vec3 tint = mix(crest,pool,g.z);
	float energy = amount+.67*burst;
	vec4 anchor = MODELVIEW_MATRIX*vec4(offset,1.);
	anchor.xy += VERTEX.xy*radius;
	glow = vec4(mix(tint,vec3(1.),.15*open),energy*smoothstep(.28,1.25,-anchor.z));
	POSITION = PROJECTION_MATRIX*anchor;
}

void fragment() {
	vec2 v = UV*2.-1.;
	float r = dot(v,v);
	float fringe = max(.0,1.-r);
	fringe *= fringe;
	fringe *= fringe;
	ALBEDO = light_space(glow.rgb);
	ALPHA = clamp(glow.a*fringe*(.37+.63*fringe),.0,1.);
}

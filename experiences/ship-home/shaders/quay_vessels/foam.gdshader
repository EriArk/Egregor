// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_lambert, specular_disabled;

// Flow is bounded local seconds, metres travelled, way on, distance fade.
// A pair of broken bow crests hugs the hull. The aft patches fan out
// from the drives. Both terminate inside the berth, even in a sharp turn.
uniform sampler2D field : filter_linear, repeat_enable;
uniform vec4 flow;
varying vec2 water;

void vertex() {
	water = VERTEX.xz;
	float lift = UV.y<0. ? .006 : .019;
	VERTEX.y += lift*flow.z*sin(6.283185*(flow.x*.4375+water.x*.25+water.y*.36));
}

void fragment() {
	float running = flow.z;
	vec2 uv = water+vec2(flow.y,0.);
	vec2 swell = texture(field,uv*vec2(.0625,.13)+flow.x*vec2(.0234375,.0078125)).rg;
	float foam = texture(field,uv*vec2(.15625,.24)+.023*swell-flow.x*.03125).r;
	float chop = .45*swell.g+.55*foam;
	float front = smoothstep(1.5,5.76,water.x);
	float crest;
	float dark;
	float edge;
	if (UV.y<0.) {
		float reach = UV.x+.046*(swell.r-.5);
		float peak = .034+.121*running*front;
		float lip = 1.-smoothstep(.012,.066+.039*running,abs(reach-peak));
		float second = 1.-smoothstep(.004,.053,abs(reach-peak*2.-.047));
		crest = lip*(.24+.62*running*front+.19*running)+second*running*.399;
		dark = .47*(1.-smoothstep(.005,.14,reach));
		edge = smoothstep(.0,.39,-UV.y);
	} else {
		float spread = .234+.642*UV.y;
		float r = abs(UV.x+.117*(swell.r-.5));
		crest = running*(1.-smoothstep(spread*.57,spread,r))*(1.12-.54*UV.y);
		dark = .17*running*(1.-smoothstep(.47,.95,r));
		edge = (1.-smoothstep(.48,1.,UV.y))*smoothstep(0.,.119,UV.y);
	}
	edge *= (1.-smoothstep(1.635,1.769,abs(water.y)))*(1.-smoothstep(5.923,6.256,water.x));
	float bubbles = crest*smoothstep(.215,.736,chop);
	float alpha = bubbles+dark*(1.-bubbles);
	vec3 tint = mix(vec3(.008,.058,.071),vec3(.69,.945,.862),bubbles/max(alpha,.001));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	EMISSION = tint*.087;
	ALPHA = min(.91,alpha)*edge*flow.w;
}

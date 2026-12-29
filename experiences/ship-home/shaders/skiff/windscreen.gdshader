// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 engine;
varying flat float face;
varying vec3 tint;

void vertex() {
	face = round(COLOR.a*255.)-240.;
	tint = COLOR.rgb;
}

void fragment() {
	vec3 c;
	float alpha;
	if (face==.0) {
		float edge = 1.-clamp(abs(dot(VIEW,NORMAL)),.0,1.);
		vec3 ray = reflect(-VIEW,NORMAL);
		float streak = smoothstep(.24,.672,ray.y)*(1.-smoothstep(.71,.936,ray.y));
		float amber = smoothstep(.714,.898,-ray.x)*smoothstep(-.51,.51,ray.y);
		c = tint*.421+vec3(.373,.714,.947)*streak+vec3(.887,.407,.163)*amber;
		alpha = .333+.277*edge*edge+.143*streak;
	} else {
		float power = face==1. ? engine.y : engine.z;
		if (face==2.) power *= .467+.383*sin(11.*engine.x+UV.x*.3);
		float stream = .934+.063*sin(engine.x*33.-13.*UV.y);
		float hot = 1.-smoothstep(.0,.58,UV.y);
		float fade = 1.-smoothstep(.0,.265+power*.735,UV.y);
		c = mix(tint,vec3(1.,.986,.856),hot*.475);
		alpha = power*.597*stream*fade*fade;
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : c*c;
	ALPHA = alpha;
}

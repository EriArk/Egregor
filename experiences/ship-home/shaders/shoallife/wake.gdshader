// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec4 accent : source_color;
uniform vec3 light_filter = vec3(1.);
uniform int family;
uniform vec3 flow;
uniform float reach;
varying vec2 point;
varying vec2 water_uv;
varying vec4 motion;
varying float visibility;

void vertex() {
	point = VERTEX.xz;
	water_uv = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	motion = INSTANCE_CUSTOM;
	float d = length(MODELVIEW_MATRIX[3].xyz);
	visibility = (1.-smoothstep(.73*reach,reach,d))*smoothstep(.38,1.14,d);
}

void fragment() {
	vec4 wave = texture(ripples,water_uv*.61+flow.x*vec2(-.037,.014));
	float speed = motion.x;
	float sink = motion.y;
	float bend = 4.*(motion.z-.5);
	float follow = max(0.,point.y);
	// The trailing wake curves through the animal's recent turn.
	vec2 p = point+.021*(wave.rg-.5);
	p.x -= .45*bend*follow*follow;
	float width = family<2 ? .093 : .157;
	float hull = length(p*vec2(1./width,4.2));
	float dark = 1.-smoothstep(.62,1.72+.43*sink,hull);
	float run = clamp((p.y+.223)*1.06,0.,1.);
	float side = abs(p.x)-width*sqrt(run*3.1)-run*(.142+.069*speed);
	float aa = clamp(fwidth(side),.005,.051);
	float front = 1.-smoothstep(.001,.014+aa,abs(side));
	float echo = 1.-smoothstep(.0,.009+aa,abs(side-.066-.044*run));
	float rim = (front+.34*echo)*smoothstep(.0,.19,run)*(1.-smoothstep(.42,.98,run));
	float flick = .48+.52*sin(13.*run-6.283185*motion.w+wave.b*3.);
	float wake = rim*(.24+.67*speed)*(.45+.39*wave.r+.18*flick);
	// A short capillary ring expands at the mouth as it surfaces.
	float r = length(p+vec2(.0,.18));
	float circle = abs(r-.038-.264*motion.w);
	float ring = (1.-smoothstep(.0,.014+aa,circle))*sin(3.141593*motion.w);
	// Taper the outer bow of a tight turn inside the local water patch.
	float edge = 1.-smoothstep(.45,.565,abs(point.x));
	float wet = (1.-smoothstep(.19,.84,sink))*edge;
	float white = wet*(wake+.32*ring*(1.-speed))*(1.-.36*flow.y);
	float shade = dark*(.33+.13*speed)*(1.-smoothstep(.24,1.,sink));
	float alpha = shade+white*(1.-shade);
	vec3 foam = mix(vec3(.69,.94,.96),accent.rgb*accent.rgb,.13+.12*flow.z);
	ALBEDO = mix(vec3(.016,.058,.077),foam,white/max(.001,alpha))*light_filter;
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(ALBEDO);
	ALPHA = clamp(alpha,0.,1.)*visibility;
}

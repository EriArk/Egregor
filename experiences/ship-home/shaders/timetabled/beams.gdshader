// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, blend_add, depth_draw_never;
#include "res://shaders/timetabled/motion.gdshaderinc"

varying flat float kind;
varying flat float strength;

void vertex() {
	kind = round(UV2.y);
	vec3 p = VERTEX;
	if (kind == 1. || kind == 3.) {
		p.xy = roll_pair(p.xy, swing());
		p += tender;
	}
	vec3 eye = (MODELVIEW_MATRIX * vec4(p,1.)).xyz;
	vec3 back = MODELVIEW_MATRIX[2].xyz;
	float forward = max(.01,-eye.z);
	float px = VIEWPORT_SIZE.y * .5 * PROJECTION_MATRIX[1][1] / forward;
	float resolved = smoothstep(.133,1.26,px);
	float width = UV2.x;
	if (kind == 4.) {
		// Optical image of unresolved lamps. Leave the centre at its
		// true depth so the coast and station can occult the whole train.
		vec2 tangent = back.xy + eye.xy * (back.z/forward);
		float length_on_sky = min(1.,length(tangent));
		vec2 axis = length_on_sky < .001 ? vec2(1.,0.) : normalize(tangent);
		float flare = max(1.,VIEWPORT_SIZE.y/850.);
		float trail = max(.0,UV.x) * length_on_sky * (6. + 10.*run.y);
		vec2 offset = axis * (UV.x*6.4 + trail) + vec2(-axis.y,axis.x) * UV.y * 5.5;
		POSITION = PROJECTION_MATRIX * vec4(eye,1.);
		POSITION.xy += offset * 2. * flare * POSITION.w / VIEWPORT_SIZE;
		strength = (1. - resolved) * (.88 + .12*cos(3.*run.x));
	} else {
		if (kind > 1.5) {
			float u = UV.x * .5 + .5;
			vec3 cross_view = cross(eye,back);
			vec3 normal = cross_view/max(.001,length(cross_view));
			float reach = (kind == 3. ? .52 : 1.) * (2.13 + run.y*17.2);
			eye += back*reach*u;
			eye += normal*width*(UV.y*(1. - .35*u) + u*.19*sin(u*8. - run.x*5.));
			strength = resolved * (.32 + run.y*.68);
		} else {
			eye.xy += UV * max(width,1.73/px);
			strength = resolved;
		}
		POSITION = PROJECTION_MATRIX * vec4(eye,1.);
	}
}

void fragment() {
	float r = dot(UV,UV);
	vec3 c;
	if (kind == 4.) {
		float core = exp2(-56.*r);
		float fan = exp2(-6.*r);
		float band = exp2(-95.*UV.y*UV.y-2.1*abs(UV.x)) * smoothstep(-.21,.035,UV.x);
		c = vec3(1.,.744,.37)*(core*1.8 + .246*fan);
		c += vec3(.215,.957,1.) * band * (.79 + .21*sin(15.*UV.x-7.*run.x));
	} else if (kind > 1.5) {
		float u = .5 + UV.x*.5;
		float ridge = exp2(-61.*UV.y*UV.y);
		float pulses = .72 + .28*sin(26.*u-11.*run.x);
		float heat = (1.-u)*(1.-u);
		c = (COLOR.rgb * (.51*exp2(-5.3*UV.y*UV.y) + .47*ridge) + .45*ridge*pulses)*heat;
	} else {
		float spark = max(.0,1.-abs(UV.y)*31.) * max(.0,1.-abs(UV.x));
		c = COLOR.rgb * (.347*exp2(-6.6*r) + .814*exp2(-64.*r) + .19*spark);
	}
	ALBEDO = c;
	ALPHA = run.z * strength;
}

// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

// Local occlusion where the foot presses into the water. The host supplies
// the water surface itself. Leave the centre of the bay clear of scenery.
uniform vec4 heel; // displacement of paddles, daylight, fallen grain
uniform vec3 left;
uniform vec3 right;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

float pressure(vec2 p) {
	return 1.-smoothstep(.24,1.,dot(p,p));
}

void fragment() {
	vec2 p = point;
	vec2 toe = vec2(abs(p.x)-.087,p.y-.214+sign(p.x)*heel.x);
	float sole = pressure((p-vec2(.0,.013))*vec2(4.55,3.80));
	float pad = pressure(toe*vec2(17.,13.5));
	float shade = .39*sole+.22*pad;
	shade += .29*pressure((p-left.xy)*vec2(18.,15.))*left.z;
	shade += .29*pressure((p-right.xy)*vec2(15.,13.))*right.z;
	shade += .23*pressure((p-vec2(.198,.17))*vec2(21.,24.))*heel.w;
	// A hairline of reflected sky breaks around each moving paddle.
	vec2 curl = toe*vec2(23.,18.);
	float lip = 1.-smoothstep(.025,.23,abs(dot(curl,curl)-.87));
	float glint = .35*lip*smoothstep(.1,.74,curl.y)*(.6+sign(p.x)*heel.y);
	ALBEDO = mix(vec3(.012,.041,.084),vec3(.76,.98,1.)*(.43+.57*heel.z),
		glint/max(.001,shade+glint));
	ALPHA = min(.52,shade+glint);
}

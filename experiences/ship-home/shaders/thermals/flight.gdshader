// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 light_filter = vec3(1.);
uniform vec3 sunward = vec3(-.5,.8,-.3);
uniform vec3 air = vec3(0.,1.,.6);
uniform vec4 joints;
varying flat float coverage;
varying flat float small;
varying vec3 paint;
varying float silk;
varying float fire;
varying vec2 emblem;

vec2 rotate2(vec2 p, float a) {
	float s = sin(a), c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c))*p;
}

void vertex() {
	float part = mod(round(UV.x),8.);
	small = step(7.5,UV.x);
	coverage = INSTANCE_CUSTOM.a;
	float t = INSTANCE_CUSTOM.x*6.283185;
	float power = INSTANCE_CUSTOM.y;
	float tone = INSTANCE_CUSTOM.z*2.-1.;
	float hand = sign(VERTEX.x);
	float drift = air.x*2.1+tone*4.;
	silk = 0.;
	if (part == 1. || part == 2.) {
		// Shoulder carries the whole wing. The folding wrist hinges
		// about that moving bone. Load the trailing hem a beat later.
		float u = max(.0,abs(VERTEX.x)-.064);
		float aft = UV.y;
		float beat = t-step(1.5,part)*joints.w;
		float a = joints.x+power*joints.y*sin(beat-.29*aft);
		a += .05*sin(drift+2.*u)+.044*air.z;
		float b = a+power*joints.z*(-cos(beat-.65*aft)-.19);
		b -= .14+.08*cos(drift+u*3.);
		float joint = min(.40,u);
		vec2 inner = rotate2(vec2(joint,0.),a);
		float elbow = smoothstep(.37,.50,u);
		float hinge = mix(a,b,elbow);
		vec2 tip = inner+rotate2(vec2(u-joint,VERTEX.y),hinge);
		tip.y -= .065*aft*cos(beat-u)*power;
		VERTEX.xy = vec2(hand*(.064+tip.x),tip.y);
		NORMAL.xy = rotate2(NORMAL.xy,hand*hinge);
		VERTEX.z += u*u*(.032+.098*power*cos(beat-.7*u));
		silk = .77;
	} else if (part == 3.) {
		// Tapered tails, trailing fins and tentacles. The wave travels
		// from the root to the tip without moving the root attachment.
		float u = UV.y;
		float wave = drift*1.27-u*4.6+VERTEX.x*1.3;
		VERTEX.x += u*(.094*sin(wave)+.039*cos(t-u*2.)*power);
		VERTEX.y += u*(.066*cos(wave)+.085*sin(t-u*3.2)*power);
		NORMAL.xy = rotate2(NORMAL.xy,.23*u*sin(wave));
	} else if (part == 4.) {
		VERTEX.y += UV.y*.026*sin(drift+hand+UV.y);
		VERTEX.x += hand*UV.y*.018*cos(drift);
	} else if (part == 5.) {
		float jet = sin(t+VERTEX.y*4.);
		VERTEX.xz *= 1.+.097*jet;
		VERTEX.y *= 1.-.084*jet;
	}
	VERTEX.y -= .026*power*sin(t-.43);
	// Vertex RGB is the illustrator's sRGB palette. Alpha marks the
	// luminous parts of the pattern, never a transparent wing surface.
	emblem = UV2;
	paint = COLOR.rgb*vec3(1.+.14*tone,1.+.043*tone,1.-.19*tone);
	fire = COLOR.a*(.92+.08*cos(t+VERTEX.z*6.));
}

void fragment() {
	// Opposite halves of the same pixel mask. Both levels write depth
	// normally and the smaller silhouette can still pass behind foliage.
	if (coverage < .99999) {
		float mask = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))));
		if ((small < .5 && mask >= coverage) || (small > .5 && mask < 1.-coverage)) discard;
	}
	vec3 n = normalize(NORMAL);
	if (dot(n,VIEW) < 0.) n = -n;
	vec3 key = (VIEW_MATRIX*vec4(sunward,0.)).xyz;
	float direct = clamp(.48+.52*dot(n,key),0.,1.);
	float rim = 1.-clamp(dot(n,VIEW),0.,1.);
	float lit = mix(direct,.62+.38*abs(dot(n,key)),silk);
	vec3 ground = paint;
	float dot_size = dot(emblem,emblem);
	if (dot_size < 1.) {
		ground = vec3(.138,.075,.161);
		if (dot_size < .76) ground = vec3(1.,.816,.443);
		if (dot_size < .49) ground = vec3(.09,.08,.15);
		if (dot_size < .21) ground = vec3(.18,.78,.82);
		if (length(emblem+vec2(.16,.29)) < .19) ground = vec3(1.,.98,.85);
	}
	vec3 colour = ground*mix(vec3(.55,.59,.75),vec3(1.13,1.06,.96),lit);
	colour *= sqrt(max(light_filter,vec3(.04)));
	colour += vec3(.14,.17,.24)*rim*rim*(.35+silk)*(.44+.56*air.y);
	colour += fire*paint*(.25+.97*(1.-air.y));
	ALBEDO = OUTPUT_IS_SRGB ? colour : colour*colour;
}

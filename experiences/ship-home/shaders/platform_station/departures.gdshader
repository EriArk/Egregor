// SPDX-License-Identifier: GPL-3.0-or-later
// All positions are in the pad frame. The face of the instrument looks -X.
// UV.x selects a drive. UV2 carries the actual bearing in the Z,Y plane.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 accent : source_color;
uniform vec3 abc = vec3(8.);
uniform vec3 def = vec3(8.);
uniform float width = 1.;
uniform float span;
uniform float angle;
varying vec3 face;
varying vec3 to_eye;
varying vec3 colour;
varying flat int finish;
varying float signal_level;

vec2 revolve(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}

void vertex() {
	int drive = int(round(UV.x));
	finish = int(round(COLOR.a*255.));
	colour = COLOR.rgb*COLOR.rgb;
	signal_level = 1.;
	float carriage = span*cos(angle*5.);
	if (drive >= 1 && drive <= 3) {
		float phase = drive == 1 ? -angle*3. : angle*6.;
		if (drive == 3) phase = .483*sin(9.*angle);
		VERTEX.zy = UV2+revolve(VERTEX.zy-UV2,phase);
		NORMAL.zy = revolve(NORMAL.zy,phase);
	} else if (drive == 4) {
		VERTEX.z += carriage;
	} else if (drive >= 6) {
		int slot = (drive-6)%6;
		float track = slot < 3 ? abc[slot%3] : def[slot%3];
		if (track > 1.) {
			// Fully collapse unused cards inside the opaque casing. No
			// placeholder stops, no transparent layer and no spare lettering.
			VERTEX = vec3(18.65,1.81,.323);
		} else {
			VERTEX.z = UV2.x+(VERTEX.z-UV2.x)*width+track;
			float selected = 1.-smoothstep(.018,.21,abs(track-carriage));
			if (drive >= 12) {
				// Only the brass annunciator above the printed ticket moves.
				// Both halves of the engraved letter remain legible.
				float tilt = (.07+.91*selected)*(.84+.16*cos(angle*15.));
				vec2 hinge = vec2(UV2.y,UV.y);
				VERTEX.yx = hinge+revolve(VERTEX.yx-hinge,tilt);
				NORMAL.yx = revolve(NORMAL.yx,tilt);
				signal_level = .36+selected;
			} else {
				signal_level = .94+.29*selected;
			}
		}
	}
	face = NORMAL;
	to_eye = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz - VERTEX;
}

void fragment() {
	vec3 n = normalize(face);
	vec3 v = normalize(to_eye);
	vec3 out_colour;
	if (finish == 4 || finish == 11) {
		out_colour = colour*(finish == 4 ? 1.42 : 1.11)*signal_level;
	} else {
		vec3 ray = reflect(-v,n);
		float key = max(0.,dot(n,vec3(-.741,.639,-.20)));
		float soft = .36+.57*key+.14*n.y;
		float edge = 1.-clamp(abs(dot(n,v)),0.,1.);
		float lamp = pow(max(0.,1.-abs(ray.y-.4)*.83),9.);
		float metal = finish == 1 ? 1. : .12;
		vec3 rim = mix(vec3(1.,.56,.25),accent,smoothstep(-.12,.43,ray.z));
		out_colour = colour*vec3(1.,.904,.869)*soft;
		out_colour += rim*metal*(lamp*.39+.235*edge*edge);
		out_colour += vec3(.018,.023,.04)*(.35+max(n.y,0.));
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(vec3(0.),out_colour)) : out_colour;
}

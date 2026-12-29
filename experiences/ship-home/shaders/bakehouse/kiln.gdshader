// SPDX-License-Identifier: GPL-3.0-or-later
// Pier contact bake with a window key, cool wall fill and a moving fire bank.
// No blended surfaces, extra lights, screen reads or self-running clock.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform vec3 glaze;
uniform vec3 apron;
uniform vec3 eye;
uniform mat4 stall;
uniform vec4 fire;   // day, bank, host work turn, pan extension
uniform vec3 hatch;  // flour shutter, kiln door, service attention

varying vec3 point;
varying vec3 facing;
varying vec3 ink;
varying flat int finish;

void vertex() {
	int code = int(round(COLOR.a * 255.0));
	int drive = code / 16;
	finish = code % 16;
	if (drive == 1 || drive == 2) {
		// Spoked transfer gear and bimetal thermometer.
		float a = drive == 1 ? -3.68 * fire.w : 1.31 - 2.62 * fire.y;
		vec2 centre = drive == 1 ? vec2(2.21, 1.137) : vec2(1.31, 2.281);
		mat2 swing = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xy = centre + swing * (VERTEX.xy - centre);
		NORMAL.xy = swing * NORMAL.xy;
	} else if (drive >= 3) {
		// Each slat runs up the guides, over a 134 mm drum, then back
		// horizontally into the housing. The handle follows the same curve.
		bool flour = drive == 3;
		float top = flour ? 2.393 : 2.175;
		float z = flour ? -.567 : -.854;
		VERTEX.y += flour ? 1.382*hatch.x : 1.111*hatch.y;
		float path = VERTEX.y - top;
		if (path > 0.) {
			float a = min(path / .134, PI*.5);
			vec2 radial = vec2(sin(a),cos(a));
			VERTEX.yz = vec2(top,z-.134-max(0.,path-PI*.067))
				+ radial * (.134+VERTEX.z-z);
			NORMAL.yz = mat2(vec2(radial.y,-radial.x),radial) * NORMAL.yz;
		}
	} else if (finish == 13) {
		// The tips lean, anchored at the bank. Banked coals subside under
		// the grate. Integer harmonics keep the four-second wrap continuous.
		float phase = TAU * fire.z;
		float curl = sin(phase*9. + UV.y*23. + UV.x*3.);
		float lick = cos(phase*6. + UV.y*17.);
		float strength = smoothstep(.25,.94,fire.y);
		VERTEX.x += .041 * curl * UV.x * strength;
		VERTEX.y = 1.297 + strength * (VERTEX.y - 1.297 + UV.x*(.057*lick + .038*curl));
	}
	mat4 local = stall * MODEL_MATRIX;
	point = (local * vec4(VERTEX,1.)).xyz;
	facing = normalize(mat3(local)*NORMAL);
	ink = COLOR.rgb;
	if (finish == 8) ink *= glaze;
	if (finish == 5) ink *= apron;
	if (finish == 14) ink *= mix(vec3(1.,.94,.94),vec3(.98,.79,.60),fire.w);
	ink *= ink;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 view_ray = normalize(eye - point);
	float day = fire.x;
	float hot = fire.y;
	float flicker = 1.+.065*sin(7.*TAU*fire.z)+.032*cos(11.*TAU*fire.z);
	vec3 flame = vec3(1.,.296,.046);
	vec3 warm = vec3(.99,.581,.274);
	vec3 sky = vec3(.311,.652,.959);
	vec3 lit;
	if (finish == 4 || finish == 11) {
		lit = ink * (1.21-.26*day) + warm*.066;
	} else if (finish == 12 || finish == 13) {
		float pulse = .94+.092*sin(13.*point.x+TAU*fire.z*8.);
		lit = ink * (.038+hot*(finish == 13 ? 1.41 : .99)*pulse);
	} else {
		vec2 brushwork = texture(brush,UV).rg-.5;
		vec3 base = ink;
		float metal = float(finish==1);
		float satin = float(finish==2 || finish==5 || finish==8);
		float facing_eye = clamp(abs(dot(n,view_ray)),0.,1.);
		float edge = (1.-facing_eye)*(1.-facing_eye);
		if (finish==0) {
			base *= 1. + .47*brushwork.r + .39*brushwork.g;
		} else if (finish==3 || finish>=14) {
			base *= 1. + .27*brushwork.r + .36*brushwork.g;
		} else {
			base *= 1. + .21*brushwork.g;
		}
		// Shaded workshop with a diffuse opening into the gallery, even in
		// the absence of dynamic shadows on Portable Medium.
		float window = max(0.,dot(n,vec3(-.525,.649,.55)));
		float bounce = max(0.,dot(n,vec3(.78,.593,-.18)));
		vec3 fill = mix(vec3(.162,.159,.231),vec3(.39,.356,.383),day);
		fill += sky * (.075+.143*bounce);
		fill += vec3(1.,.851,.64) * window * (.354+.467*day);
		fill *= .65+.35*smoothstep(-2.31,-.34,point.z);
		fill *= .58+.42*smoothstep(.0,.69,point.y);
		fill += warm * (.092+UV2.y*2.03);
		// Two lobes. Firebrick within the chamber, then an amber fan
		// reaching the extending pan and the nearest glazed plates.
		vec3 q = (point - vec3(1.31,1.517,-1.448))*vec3(.906,1.49,1.16);
		vec3 lip = (point - vec3(1.31,1.46,-.59))*vec3(.816,1.15,1.21);
		float inside = max(0.,1. - .72*dot(q,q));
		float spill = max(0.,1. - .61*dot(lip,lip));
		float bank = hot * flicker * (2.29*inside*inside + .683*spill*spill);
		fill += flame * bank * (.82-.409*dot(n,q));
		vec3 ray = reflect(-view_ray,n);
		float streak = smoothstep(.869,.985,abs(ray.x)-.23*abs(ray.z));
		float strip = smoothstep(.77,.979,1.-abs(ray.y-.53+.19*ray.x));
		vec3 gloss = sky*(.061+.37*streak) + warm*(.072+.72*strip);
		gloss += flame*bank*(.163+.54*smoothstep(.66,.982,-ray.z));
		lit = base * fill + gloss * mix(vec3(1.),base,.6*metal)
			* (.022+.086*satin+.398*metal + edge*(.045+.154*satin+.243*metal));
		float occlusion = clamp(UV2.x,0.,1.);
		lit *= .236+.764*occlusion*occlusion;
		lit += flame*bank*(.014+.039*inside);
		if (finish==15) lit += warm * hatch.z*.055;
		lit /= 1.+.69*max(vec3(0.),lit-.548);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(lit,vec3(0.))) : lit;
}

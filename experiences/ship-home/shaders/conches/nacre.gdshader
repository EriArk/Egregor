// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// One opaque surface. Pigments are painted in display space. The final
// channel of each stroke selects its finish, never surface opacity.
uniform vec4 weather; // beat, daylight, answer, listening
uniform vec3 markings; // seed, warmth, density
varying vec3 local;
varying flat float finish;

void vertex() {
	local = VERTEX;
	finish = round(COLOR.a * 16.);
}

void fragment() {
	vec3 n = NORMAL;
	if (!FRONT_FACING) {
		n = -n;
	}
	float edge = 1.-clamp(dot(n, VIEW), 0., 1.);
	float rim = edge*edge;
	float light = weather.y;
	float listen = weather.w;
	float answer = weather.z;
	// The answering band reaches the tips last. It is driven entirely
	// by the shore clock so it freezes with the rest of the scene.
	float wave = .5+.5*sin(weather.x*3.1-13.*local.y+7.*local.x);
	float pulse = answer*(.28+.72*wave) + listen*(.4+.24*wave);
	float stroke = smoothstep(.3,.95,sin(UV.y*48.+UV.x*4.+markings.x));
	vec3 pigment = COLOR.rgb;
	float rough = .57;
	float sheen = .025;
	float glow = .08 + .075*(1.-light);
	vec3 accent = vec3(.0);
	if (finish == 0. || finish == 7.) {
		// Small freckles appear in a band over the mantle and on the fins.
		vec2 tile = vec2(UV.x*6.3,UV.y*9.)*markings.z;
		tile.x += floor(tile.y)*.5+markings.x;
		float specks = 1.-smoothstep(.06,.18,length(fract(tile)-.5));
		float spots = smoothstep(.36,.63,UV.y) * specks;
		pigment += vec3(.035,-.017,-.067)*markings.y;
		pigment = mix(pigment, vec3(1.,.95,.76),.45*spots);
		if (finish == 7.) {
			pigment *= .91+.09*stroke;
			glow += .21*pulse+.12*rim;
			sheen = .13;
		}
	} else if (finish == 1. || finish == 8. || finish == 9.) {
		// Fluting, thin mother-of-pearl layers, polished quartz facets.
		float shift = .5+.5*sin(12.*UV.y+markings.x+edge*5.);
		vec3 nacre = mix(vec3(.44,.97,1.),vec3(1.,.55,.78),shift);
		pigment *= 1.+vec3(.044,-.019,-.123)*markings.y;
		rough = .36;
		sheen = .19;
		if (finish == 1.) {
			pigment *= .94+.055*stroke;
			accent = nacre*(.125*rim+.055*pulse);
		} else if (finish == 8.) {
			glow += .12+.36*pulse;
			accent = .15*rim*nacre;
		} else {
			sheen = .34;
			rough = .26;
			float glint = smoothstep(.73,.99,reflect(-VIEW,n).y);
			accent = nacre*(rim*.27+.16*glint+.34*pulse);
		}
	} else if (finish == 2. || finish == 10.) {
		sheen = .21;
		rough = .34;
		glow += .09+.29*pulse;
	} else if (finish == 3. || finish == 5.) {
		// Luminescent gland or reflection in an eye. Keep the warm
		// outline of the light at noon and its interior colour at dusk.
		glow = finish == 5. ? .87 : .48+.23*(1.-light)+.36*pulse+.045*wave;
		glow *= 1.-.19*rim;
		pigment *= .88;
		rough = .32;
	} else if (finish == 4.) {
		float sky = smoothstep(.32,.93,reflect(-VIEW,n).y);
		accent = vec3(.065,.083,.132)*(sky+.52*rim);
		rough = .265;
		sheen = .085;
	}
	float under = smoothstep(.0,.10,local.y);
	pigment *= mix(vec3(.71,.78,.87),vec3(1.),under);
	accent += vec3(.046,.063,.09)*rim*under;
	vec3 bounce = pigment*glow+accent;
	ALBEDO = OUTPUT_IS_SRGB ? pigment : pigment*pigment;
	EMISSION = OUTPUT_IS_SRGB ? bounce : bounce*bounce;
	ROUGHNESS = rough;
	SPECULAR = sheen;
}

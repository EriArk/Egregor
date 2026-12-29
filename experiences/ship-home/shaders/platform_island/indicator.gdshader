// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Six physical cards share one mesh. -1 means absent, 6 means the
// current stop. Only actual destinations have a place on the bottom rail.
uniform vec3 first;
uniform vec3 last;
uniform vec3 across;
uniform float calls;
uniform float daylight = 1.;
uniform float age;
uniform vec3 braid;
varying vec3 pigment;
varying vec3 wood;
varying flat int finish;
varying flat float place;

void vertex() {
	finish = int(round(UV.x));
	place = UV.y;
	wood = VERTEX;
	pigment = COLOR.rgb;
	if (finish == 7) {
		float t = UV.y;
		float wind = sin(age*3.31 - t*8.24 + VERTEX.y*3.);
		VERTEX += t * (vec3(-.072,.014,.12) * wind + vec3(.0,.032,.019)*sin(age*1.46));
	} else if (finish >= 8 && finish <= 10) {
		int slot = int(round(UV.y));
		place = slot < 3 ? first[slot] : last[slot-3];
		if (place < -.5) {
			VERTEX = vec3(.0);
		} else {
			bool home = place > 5.;
			float x = home ? -.352 : (place - .5*(calls-1.)) * .204;
			VERTEX += across*x;
			VERTEX.y += home ? .159 : -.149;
		}
	}
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float lip = pow(1.-clamp(dot(n,VIEW),.0,1.), 3.);
	float dusk = 1. - daylight;
	vec3 base = pigment;
	vec3 glow = vec3(.0);
	float rough = .63;
	float metal = .0;
	if (finish == 1) {
		metal = .39;
		rough = .32;
		base += vec3(.32,.24,.14)*lip;
	} else if (finish == 2) {
		float fibre = wood.x*222. + wood.z*79. + 1.72*sin(wood.y*6.3 + 13.3*wood.x);
		base *= .94 + .073*sin(fibre) + .037*cos(1.54*fibre+1.);
	} else if (finish == 3 || finish == 7) {
		float stitch = .036*cos(wood.x*158.+wood.z*77.);
		base *= .98 + stitch;
		glow = base*(.07 + .16*lip);
	} else if (finish == 4) {
		rough = .17;
		glow = base*(.41 + .51*dusk);
	} else if (finish == 5) {
		glow = base*(.48 + .51*dusk);
	} else if (finish == 6) {
		base = mix(base, braid, .43);
		rough = .36;
		glow = base*.22;
	} else if (finish >= 8 && finish <= 10) {
		bool home = place > 5.;
		float offset = abs(mod(age*.51, calls)-place);
		float lit = 1. - smoothstep(.06,.52,min(offset,calls-offset));
		if (finish == 8) {
			base = home ? vec3(.53,.204,.092) : mix(vec3(.074,.196,.231), braid, .19);
			glow = base*(.28 + .31*dusk);
		} else if (finish == 9) {
			glow = base*(.78 + .13*dusk);
		} else {
			base = home ? vec3(1.,.59,.18) : mix(base,vec3(1.,.94,.62),lit);
			glow = base*(.73 + .55*lit);
		}
	} else if (finish == 11) {
		float pulse = .5 + .5*cos(TAU*(age*.51-place));
		glow = base*(.31 + .65*pulse*pulse);
	}
	ALBEDO = OUTPUT_IS_SRGB ? base*.93 : pow(base,vec3(2.2));
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = OUTPUT_IS_SRGB ? glow : glow*glow;
}

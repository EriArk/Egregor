// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float age;
uniform float day = 1.;
uniform float pulse;
uniform vec3 contact;
uniform vec3 lake;
uniform vec3 mineral;
varying vec2 travel;
varying float kind;
varying float tint;

void vertex() {
	kind = UV.x;
	travel = UV2;
	tint = 1.;
	float supply = .25 + .27 * contact.y + .48 * contact.z;
	if (UV.x > 3.5) {
		float t = fract(UV2.x + age*(.41 + UV2.y*.57));
		VERTEX.y -= t*t * 1.95;
		VERTEX.x += .062 * t;
		if (t > .92 || UV2.y > supply) VERTEX.y -= 4.;
	} else if (UV.x > 2.5) {
		// Petals turn slowly in the rising current above the rock.
		float t = fract(UV2.x + age*(.18 + .19*UV2.y));
		float a = TAU*UV2.y + 3.7*t;
		VERTEX.y += 1.87*t + .085*sin(age*2.7+a);
		VERTEX.xz += vec2(cos(a),sin(a))*(.31+.56*t);
		tint = .56 + .42*sin(a+age*2.);
		if (UV2.y > contact.z || t > .986) VERTEX.y -= 9.;
	} else if (UV.x > 1.5) {
		float t = fract(UV2.x + age*(1.2 + .87*UV2.y));
		float a = TAU*UV2.x;
		VERTEX.y += 4.*t*(1.-t)*(.12+.37*UV2.y)*supply;
		VERTEX.xz += vec2(cos(a),sin(a))*.34*t;
		if (UV2.y > supply) VERTEX.y -= 3.;
	} else if (UV.x > .5) {
		float t = UV.y;
		float width = mix(.087,.18,supply)*(1.-.45*t);
		VERTEX.x += UV2.x*width + .012*sin(7.*t - age*3.8 + UV2.y*21.);
		VERTEX.z += .018*cos(24.*t - age*11.);
		if (UV2.y > .1 && contact.y < .1) VERTEX.y -= 3.;
		travel = vec2(UV2.x,t);
	}
}

void fragment() {
	vec3 c;
	float surge = .15*contact.y + .41*contact.z + .38*pulse;
	if (kind > 2.5 && kind < 3.5) {
		c = mix(mineral,vec3(.98,1.,.91),tint*.79);
	} else if (kind > 1.5) {
		c = mix(lake,vec3(.89,1.,1.),.67+.21*contact.z);
	} else if (kind > .5) {
		float streak = .5+.5*sin(travel.x*17. + travel.y*2.4 - age*1.62);
		float fall = .5+.5*sin(travel.y*32. - age*15. + streak*1.3);
		float rim = smoothstep(.63,.96,abs(travel.x));
		c = mix(lake,vec3(.87,.99,1.),.20+.29*streak+.16*fall+.29*rim);
		c *= .57 + .26*day + surge;
	} else {
		float r = length(travel-vec2(-.06,.08));
		float rings = .5+.5*sin(59.*r-age*9.4);
		float flare = smoothstep(.82,1.,rings);
		float rim = smoothstep(.76,.99,UV.y);
		c = lake*(.72 - .41*rim + surge);
		c += vec3(.47,.68,.83)*(.58*flare + .52*(1.-smoothstep(.0,.17,r)));
	}
	c = max(c, vec3(0.));
	ALBEDO = OUTPUT_IS_SRGB ? c : c*c;
}

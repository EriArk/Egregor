// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_schlick_ggx;
uniform float tide;
uniform float night;
varying vec3 mantle;

void vertex() {
	mantle = VERTEX;
	float s = abs(VERTEX.x);
	// A wave of lift propagates from the shoulders to the trailing tips.
	float phase = tide - 3.74*s - 1.62*VERTEX.z;
	float reach = max(0., s-.13);
	float lift = .56 * reach*reach;
	float bend = 1.12*reach*sin(phase) - 3.74*lift*cos(phase);
	VERTEX.y += lift * sin(phase);
	VERTEX.x *= 1. - .13*reach*reach*sin(phase)*sin(phase);
	NORMAL = normalize(NORMAL + NORMAL.y*vec3(-sign(VERTEX.x)*bend, 0., 1.62*lift*cos(phase)));
	float tail = smoothstep(.35, 1.56, VERTEX.z);
	VERTEX.x += .205*tail*sin(tide - 4.2*VERTEX.z);
	VERTEX.y += .137*tail*cos(tide - 3.4*VERTEX.z);
}

void fragment() {
	float s = abs(mantle.x);
	float chord = UV2.x;
	float edge = smoothstep(.82, .99, abs(2.*chord-1.));
	vec2 path = vec2(12.*s, 4.*chord + sin(s*5.3)*.66);
	float dots = 1. - smoothstep(.055, .16, length(fract(path) - .5));
	float rib = pow(.5 + .5*cos(26.*chord - 9.*s), 11.) * smoothstep(.17, .66, s);
	float pulse = .5 + .5*sin(9.*chord + 6.*s - tide*1.8);
	float line = max(UV2.y, .26*edge + (.28 + .72*pulse)*(.69*rib + 1.4*dots));
	// The ventral markings are painted into the moving skin.
	float bar = 13.5*(mantle.z + .292 - .24*s*s);
	float slits = (1.-smoothstep(.043,.118,abs(fract(bar)-.5))) * step(0.,bar) * step(bar,4.);
	float gills = slits*smoothstep(.032,.074,s)*(1.-smoothstep(.18,.24,s));
	line += .86*gills*(1.-smoothstep(-.034,-.02,mantle.y));
	vec3 opal = mix(vec3(.10, .98, .89), vec3(.68, .38, 1.), s*s);
	vec3 pigment = COLOR.rgb + vec3(.011, .043, .058)*pulse;
	float rim = pow(1. - clamp(dot(NORMAL, VIEW),0.,1.), 2.);
	ALBEDO = pigment;
	EMISSION = .17*pigment + opal*(line+.19*rim)*(.73+.47*night);
	ROUGHNESS = .41;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(pigment);
		EMISSION = .75 * sqrt(EMISSION);
	}
}

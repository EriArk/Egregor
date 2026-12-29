// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
#include "res://shaders/timetabled/motion.gdshaderinc"

uniform vec3 enamel;
varying flat float finish;
varying flat float small;
varying vec3 pigment;
varying vec3 point;
varying vec3 outward;

void vertex() {
	finish = mod(round(UV.x), 8.);
	small = step(7.5, UV.x);
	pigment = COLOR.rgb;
	point = VERTEX;
	if (UV.y > 1.5) {
		VERTEX.xy = roll_pair(VERTEX.xy, swing());
		NORMAL.xy = roll_pair(NORMAL.xy, swing());
		VERTEX += tender;
	} else if (UV.y > .5) {
		// Five vanes and their illuminated induction slots turn around
		// fixed, counter-rotating bearings. No per-node animation.
		float hand = sign(VERTEX.x);
		vec2 axle = vec2(2.565 * hand, -.191);
		float spin = hand * (run.x * 3. + .38 * run.y);
		VERTEX.xy = axle + roll_pair(VERTEX.xy - axle, spin);
		NORMAL.xy = roll_pair(NORMAL.xy, spin);
	}
	outward = NORMAL;
}

vec3 cabin(vec3 ray, float edge) {
	// The amber blind, low seat backs and reflections sit behind
	// arched brass surrounds. Only the exterior skin is carried in flight.
	float bay = fract((point.z + .081 * ray.x) * .625) - .5;
	float y = point.y;
	float lamp = exp2(-17. * (bay*bay + (y-.74)*(y-.74)));
	float seat = smoothstep(.119, .185, .241 + .043*cos(14.*bay) - y);
	vec3 light = mix(vec3(.671,.187,.054), vec3(1.,.788,.368), smoothstep(.0,.806,y));
	light += vec3(.16,.239,.38) * lamp;
	light *= 1. - .61 * seat;
	light *= 1. - .14 * smoothstep(.33,.46,abs(bay));
	float sky = .25 * smoothstep(.4,.9,ray.y) + .31 * edge;
	return mix(light,vec3(.68,.91,1.),sky);
}

void fragment() {
	// Complementary coverage only in the short transition. The main
	// surfaces write depth, including when viewed against a bright island.
	if (run.z < 1. || (run.w > 0. && run.w < 1.)) {
		vec2 px = floor(FRAGCOORD.xy);
		float mask = fract(52.982 * fract(dot(px,vec2(.06711,.005837))));
		if (mask >= run.z || (small > .5) == (mask < run.w * run.z)) {
			discard;
		}
	}
	vec3 n = normalize(outward);
	vec3 v = VIEW * mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	vec3 ray = reflect(-v,n);
	float rim = 1. - max(.0, dot(v,n));
	rim = rim*rim*rim;
	float key = max(.0,dot(n,vec3(.495,.755,-.43)));
	float fill = max(.0,dot(n,vec3(-.617,.381,.679)));
	vec3 light = vec3(.49,.54,.69) + vec3(.59,.51,.393)*key + vec3(.23,.339,.39)*fill;
	float line = ray.y + .187*ray.z - .21*ray.x;
	float gold = smoothstep(.17,.34,line) * (1.-smoothstep(.35,.64,line));
	float glint = max(.0,1.-12.*abs(line-.399));
	float blue = max(.0,1.-5.*abs(line+.24));
	vec3 coat = (finish == 4.) ? enamel : pigment;
	vec3 c = coat*light;
	c += vec3(.156,.254,.341) * (rim + .43*blue);
	c += (vec3(.275,.222,.151)*gold + vec3(.55,.579,.57)*glint) * (finish == 1. ? .88 : .29);
	if (finish == 2.) {
		c = cabin(ray,rim);
	} else if (finish == 3.) {
		float pulse = .91 + .053 * sin(run.x * 4. + point.z);
		c = pigment * (pulse + .16 * run.y) + vec3(.129,.114,.076);
	} else if (finish == 5.) {
		// Cool smoked pilot bubble, a warm line at instrument height.
		c = mix(vec3(.059,.159,.233), vec3(.329,.675,.781), smoothstep(-.31,.41,line));
		c += vec3(.524,.726,.829)*(glint*.66 + rim*.61 + .23*gold);
		c += vec3(.516,.241,.052)*(1.-smoothstep(.043,.346,point.y));
	}
	c += vec3(.103,.165,.209)*small;
	ALBEDO = OUTPUT_IS_SRGB ? c : c*c;
}

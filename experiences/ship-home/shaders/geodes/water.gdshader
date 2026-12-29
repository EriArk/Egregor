// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/geodes/daylight.gdshaderinc"

uniform vec3 footing_0 = vec3(0.);
uniform vec3 footing_1 = vec3(0.);
uniform vec3 footing_2 = vec3(0.);

void vertex() {
	point = VERTEX;
	eye = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
}

vec3 pour(vec2 uv) {
	// Streaks move uniformly in flight time, accelerating down the fall.
	float u = uv.x;
	float t = uv.y;
	vec4 flow = texture(pigment, vec2(u*.29, t*.62-age*.34));
	float d = texture(pigment, vec2(u*.51, t*.34-age*.27)).g;
	float ice = smoothstep(.19,.84,flow.r + .17*d);
	float streak = smoothstep(.62,.81,flow.a) * (.41 + .59*d);
	float white = .09 + .43*ice + .39*streak + .105*abs(u);
	white += .36*smoothstep(.78,.99,t) + .12*(1.-smoothstep(.0,.22,abs(t)));
	vec3 c = mix(lake*.82, vec3(.85,.99,.985), white);
	c = mix(stone_ink*.58, c, smoothstep(-.093,.018,t));
	return c * mix(vec3(.62,.72,.99), vec3(1.), day);
}

// Mirror only the submerged pillars. The broken dark contact keeps the
// bright surface attached to the stone, including on compatibility GL.
float reflection_of(vec3 foot, vec2 s, vec2 ray, vec2 ripple) {
	if (foot.y <= 0.) return .0;
	vec2 v = (s - foot.xz + ripple*4.) / foot.y;
	float side = abs(dot(v,vec2(ray.y,-ray.x)));
	float along = dot(v,ray);
	float shaft = (1.-smoothstep(.63,1.24,side))*smoothstep(.0,.9,along);
	return max(.36*(1.-smoothstep(.67,2.11,length(v))), .42*shaft*(1.-smoothstep(.5,5.,along)));
}

vec3 pool(vec3 p, vec3 view, float depth) {
	vec2 s = p.xz;
	float r = length(s - fall.xz);
	float tide = sin(r * 8.6 - age * 4.3);
	vec4 paint = texture(pigment, s*.116 + vec2(.014,-.021)*age);
	vec2 ripple = (paint.rg-.5) * vec2(.092,.047);
	ripple.y += .018*tide/(1.+r*.22);
	vec4 stripes = texture(pigment, s*vec2(.133,.32)+ripple+vec2(-.017,.064)*age);
	float flicker = smoothstep(.58,.8,stripes.g+.18*(paint.r-.5));
	float shine = pow(1.-clamp(view.y,.0,1.), 3.);
	float cast = well(p, crown, paint.g-.5) + well(p, chimney, paint.g-.5);
	vec3 c = mix(lake,shadow_ink,smoothstep(.07,.66,depth)*.67);
	c *= .73 + .26*paint.r + .12*flicker;
	c += lake * (.24 * cast + .14 * tide/(1.+r));
	c = mix(c, haze, shine*.61);
	// Broken luminous streaks point back to the feeder rather than the
	// camera. Narrow white contour lines round the shallows and the spray.
	vec2 ray = normalize(view.xz + .0001);
	float lee = max(reflection_of(footing_0,s,ray,ripple),reflection_of(footing_1,s,ray,ripple));
	lee = max(lee, reflection_of(footing_2,s,ray,ripple));
	c = mix(c, shadow_ink, lee);
	vec2 from_fall = s - fall.xz;
	float side = abs(dot(from_fall,vec2(ray.y,-ray.x))+ripple.y*11.);
	float reflection = (1.-smoothstep(.14,1.38,side))*step(.0,dot(from_fall,ray));
	c += vec3(.53,.76,.84)*reflection*(.14+.51*flicker);
	float ring = 1.-smoothstep(.56,2.05,r + .72*(paint.r-.5) + .22*tide);
	// A shallow mineral shelf with irregular, moving lace. Let the
	// underlying shallows show through between short luminous crests.
	float drift = .025*sin(age*1.36 + r*2.17) + .095*(stripes.r-.5);
	float shelf = 1.-smoothstep(.0,.19,depth+drift);
	c = mix(c, lake*.55+stone_ink*.18, .58*shelf);
	float crest = 1.-smoothstep(.004,.052,abs(depth-.032+drift));
	float foam = crest * (.052 + .57*smoothstep(.39,.7,paint.r+.38*(stripes.g-.5)));
	foam += .88*ring + .22*flicker*smoothstep(.68,1.,tide);
	float near = length(s-feet.xz);
	foam += .33 * (1.-smoothstep(.11,.67,near)) * smoothstep(.35,1.,sin(near*29.-age*4.));
	foam += .38 * smoothstep(.74,.86,stripes.g)*paint.a;
	c = mix(c,vec3(.82,1.,.97),min(.98,foam));
	return c * mix(vec3(.62,.72,.98),vec3(1.),day);
}

void fragment() {
	vec3 v = normalize(eye-point);
	vec3 c;
	if (UV.x > .5) {
		c = pour(UV2);
	} else {
		c = pool(point,v,UV.y)*UV2.x;
	}
	ALBEDO = print_colour(airlight(c,point,length(eye-point)));
}

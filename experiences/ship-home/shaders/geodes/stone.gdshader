// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/geodes/daylight.gdshaderinc"

uniform float rear_wall;

void vertex() {
	point = VERTEX;
	eye = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
}

vec3 beyond(vec3 v) {
	// A distant, bright sky always remains behind the lip of each shaft.
	vec2 p = v.xz / max(.24, v.y + .78);
	float n = texture(pigment, p*.28).r;
	float curl = texture(pigment, p*.62+vec2(n*.14)).r;
	float glow = max(.0, dot(v, normalize(vec3(-lean.x, 1., -lean.y))));
	vec3 sky = mix(vec3(.49,.79,.98), vec3(1.,.99,.83), .25 + .75*pow(glow, 3.));
	sky += .24 * smoothstep(.39,.61,n*.63+curl*.37);
	vec3 stars = vec3(.15,.31,.57) + vec3(.31,.36,.39)*smoothstep(.8,.91,curl);
	return mix(stars,sky,day);
}

vec3 crystal(vec3 n, vec3 v, float h, vec2 grain) {
	float edge = pow(1. - max(.0,dot(n,v)), 3.);
	float facet = dot(n,vec3(.39,.51,.73));
	float wash = smoothstep(.15,.82,h + .089*grain.x);
	vec3 c = mix(shadow_ink, mineral, .33 + .73*wash);
	c *= .84 + .31*facet + .12*grain.y + .043*sin(age*1.3+point.y*7.);
	c += vec3(.82,1.,1.) * (.27*edge + .38*smoothstep(.79,.93,h));
	// A few broken internal reflections, offset between adjacent prisms.
	float plane = point.y * 7. + point.z * 4.3 + 5.8*grain.x + 1.7*facet;
	float band = smoothstep(.89,.995,cos(plane)) * smoothstep(-.19,.18,grain.y);
	c += mineral * .16 * band;
	c += vec3(.12,.15,.19) * smoothstep(.735,.8,h) * (1.-smoothstep(.8,.831,h));
	return c;
}

void fragment() {
	vec3 p = point;
	vec3 v = normalize(eye-p);
	float dist = length(eye-p);
	vec3 n = normalize(cross(dFdx(p),dFdy(p)));
	n *= sign(dot(n,v));
	vec2 s = p.xz + p.y*vec2(.54,-.33);
	vec4 rock = texture(pigment, s*.089);
	vec3 c;
	if (UV.x > 2.5) {
		c = beyond(-v);
	} else if (UV.x > 1.5) {
		c = crystal(n,v,UV.y,rock.rg-.5);
	} else {
		bool earth = UV.x > .5;
		// Round off the back of the hollow without flattening the side ribs.
		if (!earth && p.z < rear_wall + .95) {
			float end = 1. - smoothstep(rear_wall-.22, rear_wall+.95, p.z);
			n = normalize(mix(n,vec3(.18*(rock.r-.5), .23*(rock.g-.5), 1.), .89*end));
		}
		float warp = rock.r - .5;
		float bed = p.y*pitch + .16*p.x - .097*p.z + .61*warp;
		bed += .29*sin(.42*p.x + .21*p.z);
		// Brush-strokes follow dipping beds on each cliff, then turn into
		// broken mineral fines on the dry trail.
		vec2 cliff = vec2(abs(n.x) > .68 ? p.z : p.x, bed);
		vec2 map = earth || abs(n.y) > .78 ? p.xz : cliff;
		vec4 chip = texture(pigment, map*vec2(.31,.24) + .024*warp);
		vec4 detail = texture(pigment, map*vec2(1.24,.83) + .02*chip.r);
		float layer = fract(bed*.72 + .052*(chip.g-.5));
		float line = smoothstep(.042,.145,layer) * (1.-smoothstep(.78,.99,layer));
		float grit = chip.g*.58 + detail.g*.42 - .5;
		float stain = warp + .44*(chip.r-.5) + .21*(detail.r-.5);
		float joint = 1. - smoothstep(.011,.054,chip.b);
		float rake = smoothstep(.034,.057,chip.b) * (1. - smoothstep(.072,.12,chip.b));
		float dry = .0;
		vec3 paint;
		if (earth) {
			dry = 1. - smoothstep(.58,1.61,abs(UV.y) + .76*stain);
			float green = smoothstep(.02,.31,stain+.15) * (1.-dry);
			paint = mix(stone_ink*.83, moss, .87*green);
			paint = mix(paint, sand_ink, dry * .91);
			float flake = smoothstep(.12,.27,detail.b) * smoothstep(.58,.76,detail.a);
			paint *= .97 + .26*grit + .19*stain + .27*flake - .11*joint;
			paint += vec3(.13,.11,.077)*smoothstep(.68,.85,chip.a)*smoothstep(.29,.39,chip.b);
		} else {
			float seam = smoothstep(.69,.78,layer) * (1.-smoothstep(.81,.9,layer));
			float vein = seam * smoothstep(.27,.65,rock.r);
			paint = mix(stone_ink, sand_ink, .1 + .4*vein + .23*stain);
			paint *= .73 + .21*line + .24*grit + .31*stain + UV.y;
			paint *= .92 + .16*chip.a + .078*rake - .17*joint;
			paint += .077 * moss * smoothstep(.24,.44,stain) * (1.+n.y);
		}
		float edge = .49*stain + .12*grit;
		float aperture = well(p,crown,edge) + well(p,chimney,edge);
		float direct = max(.0, dot(n, normalize(vec3(-lean.x,1.,-lean.y))));
		float bounce = .5 + .5*dot(n,vec3(.49,.67,-.52));
		float seam_light = 1. / (1. + .36*dot(p-ore-vec3(0.,1.27,0.),p-ore-vec3(0.,1.27,0.)));
		float entry = 1. - smoothstep(.0,8.9,length(p-mouth));
		float skylight = (.21+.79*day) * (.21+.79*direct);
		float moisture = 1. - smoothstep(-.18,1.64,p.y+.09*grit);
		float wet = 1. - smoothstep(.02,.24,p.y+.08*warp);
		float occlusion = UV2.x;
		if (earth) {
			vec3 gap = (feet-p)*vec3(1.,1.45,1.);
			occlusion *= .44+.56*smoothstep(.01,.24,dot(gap,gap));
			occlusion *= .33+.67*smoothstep(.13,2.38,length(p-ore));
		}
		vec3 fill = mix(vec3(.21,.26,.39), vec3(.31,.38,.51), day);
		fill += vec3(.24,.19,.14) * bounce + dry*.112;
		c = mix(shadow_ink,paint*fill,.57+.38*bounce);
		float dapple = (earth ? .53 : .76) * (.89 + .23*chip.r + .13*warp);
		c += paint * daylight() * (aperture * dapple * skylight + .77*UV2.y);
		c += entry * daylight() * (vec3(.11) + .61*paint);
		c += .55*seam_light*mineral;
		c += lake * (.13 + .13*(1.-n.y)) * moisture;
		c *= 1.-.19*wet;
		c += lake * .15 * moisture * smoothstep(.71,.93,chip.r + .14*sin(age*1.72+p.z*2.17));
		c *= occlusion;
	}
	ALBEDO = print_colour(airlight(c,p,dist));
}

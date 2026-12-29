// SPDX-License-Identifier: GPL-3.0-or-later
// One draw per rigid assembly. The bake supplies short-range visibility,
// radiance and spill. Room lighting stays with the room, even at orbital noon.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear;
uniform sampler2D radiance : repeat_enable, filter_linear_mipmap;
uniform vec3 enamel;
uniform vec3 trim;
uniform vec3 sky;
uniform bool anchored = true;
uniform vec2 cart;
varying vec3 paint;
varying vec3 point;
varying vec3 normal_local;
varying vec3 eye;
varying flat int finish;

void vertex() {
	finish = int(round(COLOR.a * 255.));
	point = VERTEX;
	normal_local = NORMAL;
	eye = (inverse(MODELVIEW_MATRIX) * vec4(0.,0.,0.,1.)).xyz - VERTEX;
	paint = COLOR.rgb;
	if (finish == 8) paint *= enamel;
	if (finish == 6) paint *= trim;
	paint *= paint;
}

// Reflect from the wall intersected by the ray rather than an infinite dome.
// This keeps the rib, pendant and canopy reflections in the same room.
vec3 polish(vec3 ray, float level) {
	vec3 bounds = vec3(6.54, 2.59, 7.12);
	vec3 origin = anchored ? point - vec3(0., 2.59, 0.) : vec3(0.);
	vec3 p = clamp(origin, -bounds + .01, bounds - .01);
	vec3 t = (bounds - sign(ray)*p) / max(abs(ray), vec3(.0001));
	vec3 r = normalize(p + ray * min(t.x,min(t.y,t.z)) + vec3(0.,1.28,0.));
	vec2 st = vec2(.5 + atan(r.z,r.x+.00001)/TAU, .5 + asin(clamp(r.y,-1.,1.))/PI);
	vec3 reflection = textureLod(radiance,st,level).rgb;
	return reflection*reflection*6.;
}

float footprint(vec2 gap) {
	return .44 + .56 * smoothstep(.07,.59,dot(gap,gap));
}

void fragment() {
	vec3 n = normalize(normal_local);
	vec3 v = normalize(eye);
	vec3 base = paint;
	vec2 patch = vec2(point.x+.56*point.y,point.z+.72*point.y);
	vec4 brush = texture(grain, patch*.68);
	vec2 scratch = brush.ba - .5;
	vec3 grit = texture(grain, patch*3.76).bga - .5;
	float edge = smoothstep(3.4,46.,length(fwidth(n))/max(.0003,length(fwidth(VERTEX))));
	vec2 energy = UV2;
	vec2 exposure = vec2(.0);
	float metal = .0;
	float gloss = .049;
	float frost = 2.43;
	bool deck = anchored && abs(point.y) < .032 && n.y > .77 && point.z > -7.67;
	if (deck) {
		vec4 lightmap = textureLod(contacts, (point.xz + 8.) / 16., 0.);
		energy = lightmap.rg;
		exposure = lightmap.ba;
		energy.y *= energy.y;
		energy.x *= footprint(vec2(abs(point.x)-2.575,point.z-4.077));
		energy.x *= footprint((point.xz-cart)*vec2(.87,1.39));
		energy.x *= footprint((point.xz-vec2(5.46,-3.75))*.76);
	}
	if (finish == 0) {
		vec2 rings = texture(grain, UV*vec2(.69,.566)).rg;
		float wood = (rings.x-.54)*1.63 + (texture(grain, UV).r-.53)*1.14;
		base *= clamp(1. + wood + .133*grit.y, .38, 1.54);
		gloss = .066;
		frost = 2.56 + rings.y*.51;
	} else if (finish == 1) {
		base *= .96 + .47*scratch.x + .174*grit.x + .14*edge;
		metal = .82;
		gloss = .358;
		frost = 1.88 + .74*scratch.y + .52*grit.x;
	} else if (finish == 3 || finish == 6) {
		vec2 thread = patch * 370.;
		float weave = sin(thread.x)*cos(thread.y);
		base *= 1. + .143*weave*(1.-smoothstep(1.2,3.41,length(fwidth(thread)))) + .34*grit.y;
		gloss = .009;
	} else if (finish == 5) {
		base *= 1. + .49*scratch.x + .32*grit.y;
		gloss = .011;
	} else if (finish == 10) {
		base *= .957 + .146*scratch.x + .093*scratch.y + .11*grit.x;
		metal = .204;
		gloss = .192;
		frost = 1.68 + .51*scratch.x + .36*grit.y;
	} else {
		base *= .987 + .25*scratch.x + .129*grit.y;
		float chips = edge * smoothstep(.24,.416,scratch.x+.43*scratch.y+.18*grit.x);
		base = mix(base,vec3(.327,.173,.081),chips*.38);
		gloss = .063 + .11*chips;
		metal = .074 + .41*chips;
		frost = 2.25 + scratch.y*.87;
	}

	vec3 ray = reflect(-v,n);
	ray.xz += .019*scratch + .026*grit.xy;
	float grazing = pow(1. - clamp(abs(dot(n,v)),0.,1.),4.);
	vec3 warm = vec3(1.,.535,.205);
	vec3 cool = mix(vec3(.46,.73,1.),sky,.34);
	float front = max(.0,dot(n,vec3(.353,.702,.618)));
	float window = max(.0,dot(n,vec3(-.352,.367,-.856)));
	vec3 bounce = vec3(.203,.225,.297) + warm*.112;
	bounce += vec3(1.,.829,.622)*(.49*front);
	bounce += cool*(.35*window + .147*max(n.y,0.));
	if (anchored) {
		// Daylight across the sill and pools beneath the awning and aisle pendants.
		float bank = 1. - smoothstep(-7.4,-.59,point.z);
		bounce += cool*(window+.273*max(n.y,.0))*.97*bank;
		vec2 counter = (point.xz-vec2(0.,-3.8))*vec2(.68,1.24);
		float stall = 1./(1.+dot(counter,counter));
		bounce += warm*stall*(.47+.54*front);
		if (deck) {
			bounce *= .43;
			bounce += cool*.64*exposure.x + warm*exposure.y*1.16;
		}
		bounce += sky*.207*smoothstep(2.8,5.4,point.y);
	}
	bounce += warm * min(2.16,5.6*energy.y);
	vec3 reflected = polish(normalize(ray),frost);
	float band = pow(max(0.,1. - abs(ray.y + .21*ray.x - .36)),23.);
	reflected += vec3(1.,.716,.462)*(.227*band+.091);
	float occlusion = pow(clamp(energy.x,.1,1.),1.63);
	if (!deck) occlusion = .147 + .853*occlusion;
	vec3 lit = base * bounce * (1.-.152*metal);
	lit += reflected * mix(vec3(1.),base,metal) * (gloss+(.173+.398*metal)*grazing);
	lit *= occlusion;
	lit /= 1.+.717*max(vec3(0.),lit-.45);
	if (finish == 4 || finish == 11) {
		float lamp = finish == 4 ? 1.36 : .981;
		lit = paint * lamp;
		if (finish == 4) lit += .063 + .081*max(.0,n.y);
	}
	// Aerial perspective only beyond the pressure wall.
	if (anchored && point.z < -8.) {
		lit = mix(lit,vec3(.154,.252,.456),.404*smoothstep(-9.,7.,-point.z-14.));
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(lit, vec3(0.))) : lit;
}

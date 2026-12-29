// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

uniform sampler2D oxides : repeat_enable, filter_linear_mipmap;
uniform vec3 shale;
uniform vec3 stone;
uniform vec3 ledge;
uniform vec3 crown;
uniform vec3 vein;
uniform vec4 fold;
uniform bool jointed;
uniform vec4 visit; // host seconds, daylight, tide, rain
uniform vec2 wind;
uniform float reach;
varying vec3 cut;
varying flat vec3 seed;
varying flat float coverage;

void vertex() {
	seed = INSTANCE_CUSTOM.gba;
	vec3 y_axis = MODEL_MATRIX[1].xyz;
	// Root skirts reach below the lowest triangle in the assigned cell.
	if (UV2.y < -.5) VERTEX.y = -32.*INSTANCE_CUSTOM.r/length(y_axis);
	if (UV2.x > 1.5) {
		float wave = sin(dot(VERTEX.xz,vec2(1.76,.71))+seed.y*5.+visit.x*2.43);
		VERTEX.y += (.018*wave+.031*visit.z-.012)*(.42+UV2.y);
	} else if (UV2.x > .5) {
		vec3 breeze = vec3(wind.x,0.,wind.y);
		float gust = .57+.35*sin(visit.x*2.82+VERTEX.x*.83+VERTEX.z);
		VERTEX.xz += vec2(dot(breeze,normalize(MODEL_MATRIX[0].xyz)),
			dot(breeze,normalize(MODEL_MATRIX[2].xyz)))*gust*.19*UV2.y;
	}
	cut = VERTEX;
	cut.y *= length(y_axis);
	coverage = 1.-smoothstep(reach*.8,reach,length(MODELVIEW_MATRIX[3].xyz));
}

void fragment() {
	vec3 normal = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(normal,VIEW) < 0.) normal = -normal;
	float view_distance = length(VERTEX);
	float density = coverage*smoothstep(1.45,3.7,view_distance);
	if (density < .999) {
		float screen = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (density <= screen) discard;
	}
	NORMAL = normal;
	float top = (INV_VIEW_MATRIX*vec4(normal,0.)).y;
	float daylight = visit.y;
	float tide = visit.z;
	float rain = visit.w;
	// Orthogonal strokes across the broken face and down the dip. The
	// waterline stays level even when shear and bed spacing change.
	vec2 plane = vec2(cut.x+.57*cut.z,cut.y+.38*cut.z);
	vec3 wash = texture(oxides,plane*.092+seed.xy).rgb;
	vec3 grit = texture(oxides,plane*.47+.08*wash.gr).rgb;
	float relief = .55*wash.g+.27*wash.b+.18*grit.r;
	vec3 glow = vec3(0.);
	vec3 rock;
	if (UV2.x > 1.5) {
		// Opaque scum on the rock-water contact. The sea itself cuts its
		// wavering outer contour. No overdraw from overlapping alpha rings.
		float pulse = cos(visit.x*2.11+cut.x*2.7+cut.z*1.8+3.6*grit.g);
		float crest = smoothstep(.56,.84,.71*grit.g+.35*wash.g+.12*pulse);
		rock = mix(vec3(.15,.51,.54),vec3(.76,.94,.84),crest);
		glow = rock*.18*(.5+crest);
	} else {
		float warp = sin(cut.x*.58+seed.x*4.1+cut.z*.31);
		float h = cut.y+cut.x*fold.x+(warp*.6+wash.g-.5)*fold.y;
		float iso = h/fold.z + .072*grit.g + seed.y*3.;
		// Cooling joints divide a basalt flow into individual pipes. Carry
		// the thermal scar across a few, then lose it in an older column.
		if (jointed) iso += .53*(UV.x-.5);
		float width = max(.016,fwidth(iso));
		float mask = 1.-smoothstep(.07,.44,width);
		if (jointed) mask *= .19+.76*smoothstep(.28,.71,UV.x);
		float band = fract(iso);
		float split = mask*(1.-smoothstep(.012,.056+width,abs(band-.2)));
		float highlight = mask*(1.-smoothstep(.025,.063+width,abs(band-.29)));
		float level = smoothstep(.17,.82,relief+.12*(UV.x-.5)+.05*warp);
		rock = mix(shale,stone,.44+.61*level);
		rock = mix(rock,ledge,.18*wash.g+.11*step(.24,band)*mask);
		rock = mix(rock,shale,.66*split+.075*rain);
		rock = mix(rock,ledge,clamp(COLOR.r+.54*highlight,0.,1.));
		rock = mix(rock,shale,COLOR.a*.83);
		float moss = smoothstep(.62,.82,relief+.24*top+.21*grit.b-.16);
		rock = mix(rock,crown,clamp(COLOR.g+.39*moss*(1.-fold.w),0.,1.));
		float ore = min(1.,COLOR.b+.49*highlight*smoothstep(.46,.77,grit.r));
		float rim = pow(1.-clamp(dot(normal,VIEW),0.,1.),3.);
		rock = mix(rock,vein,ore);
		glow = vein*fold.w*(ore*(.57+.32*rim)+.075*rim);
		float wet = 1.-smoothstep(.13,.47,cut.y-.45*tide+.29*(grit.g-.5));
		rock *= mix(vec3(1.),vec3(.49,.63,.72),wet);
		rock *= (.87+.24*grit.g+.11*(seed.z-.5))*UV.y;
		if (jointed) rock *= .72+.51*UV.x;
		glow += wet*vec3(.04,.13,.12)*(.22+.78*rim);
	}
	// Match the sky fill and wrapped sunlight of biome_strata.
	vec3 sky = mix(vec3(.18,.22,.38),vec3(.57,.58,.59),.5+.5*top);
	vec3 ambient = sky*mix(vec3(.16,.23,.47),vec3(1.),daylight);
	ALBEDO = OUTPUT_IS_SRGB ? rock : rock*rock;
	EMISSION = ALBEDO*ambient + (OUTPUT_IS_SRGB ? glow : glow*glow);
	if (OUTPUT_IS_SRGB) EMISSION = rock*sqrt(ambient)*.87 + glow;
}

void light() {
	float incidence = dot(NORMAL,LIGHT);
	float wrap = LIGHT_IS_DIRECTIONAL ? .032+.219*smoothstep(-.32,.94,incidence) : max(0.,incidence)/PI;
	DIFFUSE_LIGHT += ALBEDO*LIGHT_COLOR*ATTENUATION*wrap;
}

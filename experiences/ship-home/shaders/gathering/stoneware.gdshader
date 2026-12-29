// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The turning marks, seed and two brush strokes wrap the object in its own
// coordinates. The paint stays attached through the entire wrist movement.
uniform vec3 glaze : source_color = vec3(.1,.45,.47);
uniform float stamps = 6.;
varying vec3 vessel;
varying float part;
varying float occlusion;

void vertex() {
	vessel = VERTEX;
	part = round(COLOR.r*255.);
	occlusion = COLOR.g;
}

float ink(float edge, float aa) {
	return 1.-smoothstep(-aa, aa, edge);
}

void fragment() {
	float y = UV.y;
	float aa = clamp(.62*fwidth(y), .33, 12.);
	float edge = clamp(fwidth(UV.x)*stamps, .009, .45);
	vec3 bone = vec3(.985,.814,.514);
	vec3 lustre = vec3(.91,.51,.135);
	vec3 pigment = bone;
	float roughness = .31;
	float metal = 0.;
	float specular = .39;
	if (part < .5) {
		float ribs = sin(75.39822*UV.x);
		pigment = glaze*(.83+.16*smoothstep(-32.,24.,y)+.047*ribs);
		float a = UV.x*stamps;
		vec2 p = vec2(fract(a+.5)-.5,(y+1.)*.021);
		p.x = abs(p.x);
		float leaf = length(vec2((p.x-.147)*4.9,(p.y-1.04*p.x+.19)*12.));
		float stem = max(p.x-.018,abs(p.y+.095)-.211);
		float berry = length((p-vec2(.0,.197))*vec2(1.,.92))-.087;
		float little = length((p-vec2(.327,.06))*vec2(1.,.94))-.041;
		float flower = ink(min(min(stem,berry),min(.1*(leaf-1.),little)),edge*.52);
		float stripes = ink(min(abs(y-29.)-1.3,abs(y+25.)-.96),aa);
		float wave = ink(abs(y+20.+2.2*cos(6.283185*a))-.91,aa);
		float detail = 1.-smoothstep(.14,.43,edge);
		pigment = mix(pigment, bone, detail*max(flower,wave*.78));
		pigment = mix(pigment, lustre, max(stripes,detail*ink(berry,edge*.38)));
		roughness = .28+.11*ribs*ribs;
	} else if (part < 1.5) {
		pigment *= .96+.04*cos(75.39822*UV.x);
	} else if (part < 2.5) {
		pigment = lustre;
		metal = .53;
		roughness = .26;
	} else if (part < 3.5) {
		vec2 t = vessel.xz*22.;
		float rim = smoothstep(.14,.96,length(t));
		pigment = mix(vec3(.155,.031,.017), vec3(.66,.204,.029), rim);
		float glint = ink(abs(length(t)-.8)-.023,.033)*smoothstep(.28,.84,t.x);
		pigment += glint*bone*.72;
		// A flat meniscus can reflect an entire area of white when the
		// wrist crosses a lamp. Keep the glint on the inner rim instead.
		roughness = .39;
		specular = .085;
	} else {
		float grain = sin(42.*vessel.x+1.5*sin(27.*vessel.z)+.7*y);
		pigment = vec3(.28,.099,.042)*(.94+.05*grain);
		roughness = .66;
	}
	ALBEDO = pigment*occlusion;
	ROUGHNESS = roughness;
	METALLIC = metal;
	SPECULAR = specular;
	RIM = .085;
	RIM_TINT = .62;
}

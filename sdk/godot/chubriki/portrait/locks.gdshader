// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 dye : source_color;
uniform float clock = 0.;
uniform float under_hat = 0.;
varying float root_shade;

void vertex() {
	float feather = smoothstep(.5,1.,UV.y)*UV2.y;
	vec3 p = VERTEX;
	vec3 dome = normalize(p+vec3(0.,.008,.003));
	float rim = dot(NORMAL, dome);
	root_shade = mix(1., .49+.51*smoothstep(-.34,.90,rim), min(UV2.y*2.,1.));
	NORMAL = normalize(mix(NORMAL,dome,.125*UV2.y));
	vec3 ring = cross(vec3(.096,1.,.074),dome);
	TANGENT = normalize(ring-NORMAL*dot(NORMAL,ring));
	BINORMAL = normalize(cross(NORMAL,TANGENT));
	if (under_hat>.0) {
		// Comb under the crown instead of shearing a flat disk off the
		// upper locks. Follow the tilt of the brim all the way round.
		float h = p.y-.12*p.z;
		float r = length(p.xz*vec2(1.,1.082));
		float fit = .94*smoothstep(-.034,.087,h);
		float height = (p.y-.002)*6.50;
		float skull = .160 * pow(max(.013,1.-height*height),.44);
		float radius = r - fit*max(.0,r-skull-.002);
		p.xz *= radius/max(.001,r);
		p.y -= .71*max(.0,p.y-.144);
		root_shade *= 1.-.42*smoothstep(.017,.08,h);
	}
	// Let the temple locks part around the ear. The crest, eyebrow
	// strands and ends below the jaw keep their original silhouettes.
	float tuck = smoothstep(.123,.176,abs(p.x))
		*(1.-smoothstep(.024,.102,abs(p.y+.031)));
	p.x -= sign(p.x)*tuck*.44*max(0.,abs(p.x)-.142);
	p.z -= tuck*.037*smoothstep(-.075,.028,p.z)*(1.-smoothstep(.082,.142,p.z));
	p.x += feather * .0033*sin(clock*1.76 + p.x*26.+p.z*18.);
	p.y += feather * .002*cos(clock*2.22+p.x*20.+p.z*37.);
	VERTEX = p;
}
void fragment() {
	float u = UV.x;
	float v = UV.y;
	float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float curve = sin(6.*v+u)*.79+u*17.;
	float strands = smoothstep(.36,.98,sin(3.*curve));
	float silk = smoothstep(.56,1.,sin(6.*curve+sin(21.*u)));
	float fine = 1.-smoothstep(.024,.11,fwidth(u));
	float facet = (.75+.24*smoothstep(.16,.46,v))*(1.-.16*smoothstep(.67,.97,v));
	float luma = dot(dye.rgb, vec3(.22,.67,.11));
	vec3 shadow = mix(vec3(.64,.73,.83),vec3(.95,.84,.81),smoothstep(.12,.61,luma));
	vec3 pigment = dye.rgb*COLOR.rgb*facet*root_shade*shadow;
	float silky = .5+.5*cos(curve*.7);
	ALBEDO = pigment*(.80+fine*(.27*strands+.14*silk)+.17*silky);
	ANISOTROPY = .57;
	ANISOTROPY_FLOW = vec2(1.,.0);
	ROUGHNESS = .338+.060*(1.-silk);
	SPECULAR = .34+.135*strands;
	RIM = .15+edge*.085;
	RIM_TINT = .78;
	EMISSION = pigment*(.041+.078*edge);
	BACKLIGHT = vec3(.043,.019,.009);
}

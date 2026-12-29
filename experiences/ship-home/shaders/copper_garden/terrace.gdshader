// SPDX-License-Identifier: GPL-3.0-or-later
// Orchard grain, glazed masonry, register lamps and the stepped races.
// Vertex alpha encodes a finish, never transparency.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 roof;
uniform vec3 rock;
uniform vec3 leaf;
uniform vec3 flower;
uniform vec3 fruit;
// Water at the inlet, recorded observation, high gate and bypass.
uniform vec4 sluice;
// Local seconds, actual growth, pump effort. No independent time source.
uniform vec3 season;

varying flat int finish;
varying vec3 pigment;
varying vec3 point;

vec3 dye(vec3 colour) {
	return OUTPUT_IS_SRGB ? .89*colour : pow(max(vec3(0.),colour),vec3(2.2));
}

void vertex() {
	finish = int(round(COLOR.a*255.));
	vec3 colour = COLOR.rgb;
	float t = season.x;
	float level = sluice.x;
	if (finish>=16 && finish<=19) {
		// Each crown, leaf fan, spray of blossom and cluster of fruit
		// opens out of its own socket. No scaling about the scene origin.
		vec3 node = vec3(UV,UV2.x);
		vec3 offset = VERTEX-node;
		float life = season.y;
		float green = smoothstep(.0,.84,life);
		float wake = smoothstep(.12,.7,life);
		float size = .201+.799*green;
		vec3 spring = mix(vec3(.93,.617,.185),leaf,green);
		if (finish==17) {
			size = wake*(1.-.19*smoothstep(.73,1.,life));
			spring = flower;
		} else if (finish==18) {
			size = smoothstep(.46,.973,life);
			spring = fruit;
		} else if (finish==19) {
			size = .254+.746*green;
			spring = mix(vec3(.643,.349,.146),leaf*1.12,green);
		}
		vec3 p = offset*size;
		float flex = min(1.,length(p)) * UV2.y;
		float breeze = sin(t*1.35 + 2.16*node.x + 1.72*node.z);
		p += flex*vec3(.049*breeze,.014*sin(t*1.8+node.y),.026*breeze);
		p.y -= min(.32,length(p.xz)*.71)*(1.-green);
		VERTEX = node+p;
		colour *= spring;
	} else if (finish==20) {
		// The lower trough never rises through its stone rim.
		VERTEX.y += -.34*(1.-level)+.019*sin(t*1.65+VERTEX.x*4.2+VERTEX.z);
	} else if (finish==21) {
		VERTEX.x += .017*sin(t*2.25 + VERTEX.y*4.21+VERTEX.x);
	} else if (finish==22) {
		VERTEX.y += .033*sin(t*5.75+VERTEX.x*6.8);
	} else if (finish==23) {
		float hop = fract(t*(10./TAU)+UV2.x);
		VERTEX.y += UV2.y*4.*hop*(1.-hop);
		VERTEX.z += .123*hop;
	} else if (finish==25) {
		// These two groups share the exact travel of the current float.
		VERTEX.y = 1.083 + (VERTEX.y-1.083)*level;
	} else if (finish==26) {
		VERTEX.y -= 1.436*(1.-level);
	} else if (finish==12) {
		colour *= roof;
	} else if (finish==14) {
		colour *= mix(vec3(1.),rock,.312);
	} else if (finish==15) {
		float free_end = clamp(UV.x,0.,1.);
		VERTEX.z += free_end*.033*sin(t*2.15+VERTEX.x*3.47);
	}
	point = VERTEX;
	pigment = dye(colour);
}

float stroke(float d,float width,float aa) {
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}

// The two surveyed channels are below a flush, slotted cover with copper
// edging. Short, broad joints in the paving follow its actual orientation.
vec3 court(vec2 p, float weather, out float glow) {
	float aa = max(.001,length(fwidth(p))*.47);
	float row = floor(p.y/.77);
	vec2 joint = abs(fract(vec2(p.x/1.307+.5*mod(row,2.),p.y/.77))-.5);
	vec2 gap = (.5-joint)*vec2(1.307,.77);
	float d = min(gap.x,gap.y);
	float seam = smoothstep(.007-aa,.018+aa,d+.007*weather);
	float bevel = stroke(d-.024,.007,aa);
	float grain_tile = texture(grain,vec2(floor(p.x/1.307+.5*mod(row,2.))*.106,row*.081)).b-.5;
	float stone = .971+.17*grain_tile+.139*weather;
	float aisle = 1.-smoothstep(2.61,2.74,abs(p.x));
	vec3 base = dye(mix(vec3(.587,.466,.387),vec3(.826,.686,.521),.22+.58*aisle));
	base = mix(base*.36,base,seam)*stone*(1.+bevel*.13);
	// A narrow inlaid wave follows each rill from the gate. It fades
	// into the paving when the individual strokes are subpixel.
	float trim = abs(p.x)-2.441;
	float wave = trim-.065*sin(p.y*4.08);
	float fade = 1.-smoothstep(.072,.156,aa);
	float border = stroke(trim,.139,aa);
	float brass = stroke(abs(trim)-.151,.016,aa);
	float inlay = stroke(wave,.029,aa);
	base = mix(base,dye(vec3(.213,.352,.338)),border*fade);
	base = mix(base,dye(vec3(.99,.725,.401)),max(inlay,brass)*fade);
	float x = abs(p.x)-3.029;
	float trench = stroke(x,.188,aa);
	float slat = 1.-smoothstep(.103-aa,.104+aa,abs(fract(p.y*4.2)-.5)*.248);
	float metal = stroke(abs(x)-.204,.031,aa);
	float wet = .5+.5*sin(26.*p.y-season.x*6.15+weather*3.9);
	glow = trench*slat*sluice.x*(.12+.16*wet);
	vec3 channel = mix(vec3(.137,.179,.218),vec3(.059,.449,.431),sluice.x);
	vec3 inset = mix(vec3(.682,.379,.211),channel,slat);
	base = mix(base,dye(inset),trench);
	base = mix(base,dye(vec3(.749,.463,.226)),metal);
	// Broad shadows under the chests and the collecting pool.
	float edge = min(7.57-abs(p.x),min(p.y+8.51,11.31-p.y));
	vec2 a = max(abs(p-vec2(3.31,10.71))-vec2(.49),vec2(.0));
	vec2 b = max(abs(p-vec2(-3.31,10.71))-vec2(.49),vec2(.0));
	return base*(.37+.63*smoothstep(-.04,.97,min(edge,min(length(a),length(b)))));
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float rim = 1.-clamp(dot(n,VIEW),0.,1.);
	vec2 sample_at = (point.xz+point.y*vec2(.62,.83))*.561;
	vec2 worn = texture(grain,sample_at).ba-.5;
	float grit = texture(grain,sample_at*4.03).a-.5;
	float t = season.x;
	float roughness = .72;
	float metal = .0;
	vec3 radiance = vec3(.0);
	vec3 surface = pigment;
	if (finish==10) {
		float lit;
		surface = court(point.xz,worn.x+.59*grit,lit);
		radiance = vec3(.106,.68,.724)*lit;
		roughness = .706+.137*grit;
	} else if (finish==0) {
		float cut = texture(grain,UV*.876).r-.527;
		surface *= clamp(1.+cut*(OUTPUT_IS_SRGB ? .88 : 1.58)+.209*worn.x,.528,1.45);
		roughness = .643+worn.y*.136;
	} else if (finish==1 || finish==2 || finish==8 || finish==12) {
		metal = finish==1 ? .45 : .074;
		roughness = (finish==8 ? .254 : .392)+.129*worn.y;
		surface *= 1.+.223*worn.x+.223*grit;
		float chip = smoothstep(.17,.36,worn.x+.402*grit)*(.24+.58*rim);
		surface = mix(surface,surface*vec3(.56,.93,.815),chip);
		float skim = max(.0,1.-abs(reflect(-VIEW,n).y-.312)*3.34);
		radiance = vec3(.158,.143,.109)*(rim*rim+.44*skim*skim)*(metal+.253);
	} else if (finish==3 || finish==15 || finish==6) {
		vec2 stitch = sample_at*vec2(486.,620.);
		float cloth = sin(stitch.x)*cos(stitch.y)*(1.-smoothstep(.81,2.73,length(fwidth(stitch))));
		surface *= 1.+.15*grit+.23*worn.y+.163*cloth;
		roughness = .829;
	} else if (finish==14) {
		float stain = smoothstep(.296,.48,worn.x+grit*.34);
		surface *= 1.+.36*worn.x+.243*grit;
		surface = mix(surface,surface*vec3(.37,.67,.63),stain);
		roughness = .86;
	} else if (finish>=16 && finish<=19) {
		BACKLIGHT = pigment*.334;
		radiance = pigment*(rim*.211+(finish==18 ? .215 : .098));
		roughness = finish==18 ? .46 : .798;
	} else if (finish==20 || finish==21 || finish==24 || finish==25) {
		float speed = finish==21 ? .413 : .132;
		vec2 pos = sample_at+vec2(.0,t*speed);
		if (finish==21) pos = vec2(point.x*.92,-UV.y*.68+t*speed);
		vec2 ripple = texture(grain,pos).ba-.5;
		float jet = smoothstep(.126,.393,ripple.x+.74*ripple.y);
		float grade = finish==24 ? .495 : .935;
		float lively = .296+.349*jet+.154*ripple.x+.243*rim;
		surface = mix(pigment*vec3(.163,.493,.535),pigment,jet)*.74;
		if (finish==20) grade *= .413+sluice.x*.615;
		radiance = pigment*grade*lively;
		roughness = .218;
	} else if (finish>=28 || finish==4 || finish==11 || finish==13 || finish==26 ||
				finish==22 || finish==23) {
		float power = 1.;
		if (finish==29) power = .094+.95*sluice.w+.41*season.z;
		if (finish==30) power = .163+.96*sluice.z;
		if (finish==31) power = .893+sluice.y*.392;
		if (finish==13) power = .881+.126*sin(t*1.9+point.z*2.);
		if (finish==22) power = .648;
		surface *= .19;
		radiance = pigment*power;
		roughness = .274;
	}
	float foot = .772+.228*smoothstep(.0,.17,point.y);
	ALBEDO = surface*foot;
	EMISSION = radiance+surface*vec3(.13,.146,.173);
	METALLIC = metal;
	ROUGHNESS = roughness;
	SPECULAR = .372;
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Variations share the same castings. The energy pair holds short-range
// visibility at each vertex and irradiance from the nearest lampwork.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D stamps : repeat_disable, filter_linear_mipmap;
uniform sampler2D shadow : repeat_disable, filter_linear_mipmap;
uniform vec3 paint;
uniform vec3 trim;
uniform float crest;
uniform vec4 drive; // brake, supply, clue recorded, operation progress
uniform vec3 phase; // inlet ripple, signed through-current, input speed
varying flat int finish;
varying vec3 stock;
varying vec3 dye;
varying vec2 exposure;

void vertex() {
	finish = int(round(COLOR.a*255.));
	stock = VERTEX;
	exposure = UV2;
	dye = COLOR.rgb;
	if (finish == 8) dye *= paint;
}

float inlay(float d, float w) {
	float blur = max(.001, fwidth(d)*.58);
	return 1.-smoothstep(w-blur,w+blur,abs(d));
}

vec3 pavers(vec2 p, vec3 stone, vec4 pits) {
	// A running bond, a quartered compass on either bank and two narrow
	// arcs of gilding. They belong to the masonry, not the host's markers.
	vec2 st = p*vec2(.99,1.23);
	st.x += .5*mod(floor(st.y),2.);
	vec2 joint = .5-abs(fract(st)-.5);
	float channel = inlay(min(joint.x,joint.y),.012);
	float tile = fract(dot(floor(st),vec2(.317,.568)));
	vec3 base = stone*(1.13+.182*tile+.42*pits.r+.29*pits.b);
	base = mix(base,vec3(.09,.15,.20),.73*channel);
	if (stock.y<-.014 || stock.y>.032) return base;
	vec2 d = p - vec2(.0,-.12);
	float r = length(d);
	// The same eight points as the scale, drawn in stone and brass. End
	// the paving before the independent ring of studs at each landing.
	vec2 q = abs(d);
	float along = max(max(q.x,q.y),.707107*(q.x+q.y));
	float across = min(min(q.x,q.y),.707107*abs(q.x-q.y));
	float petal = across+.285*abs(along-2.25);
	float leaf = 1.-smoothstep(.183,.225,petal);
	float strand = inlay(petal-.217,.018);
	float stripe = inlay(r-3.398,.026)+inlay(r-3.098,.018);
	float bank = inlay(r-3.248,.126);
	base = mix(base,vec3(.066,.287,.313),bank*.76+leaf*.63);
	base = mix(base,vec3(.793,.57,.321),strand*.61);
	float stud = inlay(length(vec2(across,r-3.248)),.069);
	return mix(base,vec3(.93,.64,.31),clamp(stripe*.75+stud,.0,1.));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float eye = clamp(dot(NORMAL, VIEW),0.,1.);
	float edge = (1.-eye)*(1.-eye);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float dusk = 1.-smoothstep(.006,.13,abs(ray.y-.14));
	float high = smoothstep(.14,.86,ray.y);
	vec3 hue = dye;
	float rough = .56;
	float metal = .07;
	float polish = .048;
	float glow = .0;
	float shade = clamp(exposure.x,.16,1.);
	float sky = 1.;
	vec4 pits = texture(grain,(stock.xz+stock.y*vec2(.63,.45))*.58)-.5;
	if (finish == 10) {
		// Lower and upper contact maps use the two halves of one fetch.
		vec4 light = texture(shadow,(stock.xz+vec2(12.8,14.))/25.6);
		vec2 im = stock.y>.03 ? light.ba : light.rg;
		hue = pavers(stock.xz,hue,pits);
		shade = im.x;
		sky = .56 + .44*im.y;
		rough = .47;
		polish = .17;
		if (stock.y<.03) {
			float seam = smoothstep(.52,.96,abs(stock.x))*(1.-smoothstep(1.,2.15,abs(stock.x)));
			hue += vec3(.0,.13,.154)*seam;
		}
	} else if (finish == 1) {
		metal = .54;
		rough = .293+.25*pits.g;
		polish = .718;
		hue *= 1.+.25*pits.b+.136*pits.a;
		hue = mix(hue,vec3(.11,.42,.39),.53*smoothstep(.284,.50,pits.g+.53*pits.b));
	} else if (finish == 2 || finish == 8) {
		rough = .47+.26*pits.g;
		polish = .26;
		hue *= 1.+.281*pits.r+.29*pits.b;
		float salt = smoothstep(.304,.481,pits.b+.53*pits.a);
		hue = mix(hue,vec3(.87,.59,.32),salt*.39);
		if (finish==8) {
			// A thin regional glaze over warm glass in the clerestory.
			float hot = smoothstep(10.6,13.71,stock.y);
			hue = mix(hue,vec3(1.,.749,.42),hot*.143);
			glow = .122+.193*hot;
		}
	} else if (finish == 4 || finish == 11) {
		glow = finish==4 ? 1.42 : .639;
	} else if (finish == 12) {
		// Hammered heliostat. The sun is still warm when the intake sticks.
		float r = texture(grain,UV*vec2(2.,1.)+vec2(.0,phase.x*.159155)).r;
		hue = mix(vec3(1.,.29,.05),vec3(1.,.937,.545),eye*.72+r*.25);
		glow = .892+.61*drive.y+.28*r;
	} else if (finish == 13) {
		hue = drive.x>.5 ? vec3(1.,.27,.091) : vec3(.151,.72,.57);
		glow = .32+drive.x*.645;
	} else if (finish == 14) {
		hue = drive.y>.75 ? vec3(.31,1.,.736) : vec3(1.,.581,.11);
		glow = .67+.22*drive.w+.139*phase.z;
	} else if (finish == 15) {
		float latitude = stock.y*15.+pits.a*.46;
		hue *= .912+.122*sin(latitude)+.162*pits.g;
		hue = mix(hue,trim,.112);
		rough = .224;
		polish = .4;
		glow = .102+edge*.25;
	} else if (finish == 16) {
		float crest_mark = texture(stamps,(UV+vec2(crest,2.))/vec2(8.,3.)).r;
		hue = mix(hue,vec3(1.,.914,.67),crest_mark);
		glow = .34*crest_mark;
	} else if (finish == 17) {
		hue = drive.y>.25 ? vec3(.22,1.,.891) : vec3(.905,.561,.289);
		glow = .28+.77*drive.y+.103*sin(phase.y*3.+stock.y*11.);
	} else if (finish == 18) {
		hue = mix(vec3(.393,.82,1.),vec3(.119,1.,.696),drive.z);
		glow = .941+.19*drive.z;
	} else {
		hue *= 1.+.51*pits.r;
	}
	vec3 colour = OUTPUT_IS_SRGB ? hue : hue*hue;
	vec3 warm = vec3(1.,.685,.325);
	vec3 cold = vec3(.39,.827,.967);
	float bath = .29*edge+.285*dusk+.159*high;
	// Long soft reflections of the two gallery lamps in the moving brass.
	float window_light = 1.-smoothstep(.034,.248,abs(ray.y-.489));
	float gilt = metal*shade*(.138+.38*window_light+.174*dusk);
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .36;
	ALBEDO = colour * shade * sky * (glow>.78 ? .097 : .91);
	EMISSION = colour*(glow*(.78+.22*eye)+shade*(OUTPUT_IS_SRGB?.178:.22))
		+ exposure.y*warm*.41 + mix(colour,cold,.276)*polish*bath*shade
		+ mix(colour,warm,.31)*gilt;
}

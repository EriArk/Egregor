// SPDX-License-Identifier: GPL-3.0-or-later
// The old Orchard wood and hammer marks follow the same physical grain.
// A single opaque finish per assembly keeps the awning and cargo together.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 hull;
uniform vec3 tape;
uniform vec2 phase;
uniform bool trading;

varying vec3 dye;
varying vec3 point;
varying flat int finish;

void vertex() {
	finish = int(round(COLOR.a*255.));
	if (finish >= 16) {
		// Fan vanes alone turn about the axle. The drum stays on the roof.
		float theta = phase.y;
		mat2 bearing = mat2(vec2(cos(theta),sin(theta)),vec2(-sin(theta),cos(theta)));
		VERTEX.yz = UV + bearing*(VERTEX.yz-UV);
		NORMAL.yz = bearing*NORMAL.yz;
		finish -= 16;
	} else if (finish == 14) {
		float swell = sin(phase.x*2.85 + VERTEX.z*2.24);
		float tug = sin(phase.x*4.3 + VERTEX.z*4.18);
		VERTEX += UV.x * vec3(.039*swell, .009*tug, .017*tug);
	} else if (finish == 5) {
		float flex = clamp(UV.x,.0,1.)*sin(phase.x*1.95+VERTEX.z*1.86);
		VERTEX += flex*vec3(.017,.009,.021);
	} else if (finish == 15) {
		VERTEX.y += .026*sin(phase.x*2.05+VERTEX.x*1.19);
	}
	point = VERTEX;
	dye = COLOR.rgb;
	if (finish == 9) dye *= hull;
	if (finish == 12) dye *= tape;
	dye = OUTPUT_IS_SRGB ? dye*.9 : pow(max(dye,vec3(0.)),vec3(2.2));
}

float line_ink(float distance_to_edge, float extent, float aa) {
	return 1.-smoothstep(extent-aa,extent+aa,abs(distance_to_edge));
}

// A flush mariner's rose cut through the same boards and grain. The old
// countersunk heads and rubbed-in footmarks repeat down the central walk.
vec3 boardwalk(vec3 board, float wear) {
	vec2 p = point.xz - vec2(.0,1.81);
	vec2 cut = abs(p);
	float r = length(p);
	float aa = max(.001,length(fwidth(p))*.48);
	float ring = line_ink(r-.711,.027,aa) + line_ink(r-.627,.009,aa);
	float diamond = min(cut.x,cut.y)+max(cut.x,cut.y)*.181;
	float axis = 1. - smoothstep(.109-aa,.109+aa,diamond);
	float diagonal = abs(cut.x-cut.y)*.7071+(cut.x+cut.y)*.106;
	float points = 1. - smoothstep(.055-aa,.055+aa,diagonal);
	float stud = 1. - smoothstep(.076-aa,.076+aa,r);
	float worn = .73 + wear*.28;
	vec3 brass = OUTPUT_IS_SRGB ? vec3(.94,.68,.34) : vec3(.88,.43,.12);
	vec3 enamel = OUTPUT_IS_SRGB ? hull : pow(hull,vec3(2.2));
	vec3 rose = mix(enamel,brass,step(.0,p.x*p.y*(cut.x-cut.y)));
	board = mix(board,rose,worn*max(axis,points));
	board = mix(board,brass,worn*clamp(ring+stud,.0,1.));
	float lip = line_ink(cut.x-1.048,.03,aa);
	float inset = 1.-smoothstep(.10-aa,.10+aa,abs(fract(point.z*.503)-.5));
	board = mix(board,enamel,.85*lip);
	board = mix(board,brass,.89*inset*line_ink(cut.x-1.03,.068,aa));
	float track = 1.-smoothstep(.0,.27,abs(cut.x-.27)+wear*.067);
	return board*(1.+.108*track-.081*smoothstep(4.,6.,max(cut.x,abs(point.z-.25))));
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float edge = 1.-clamp(dot(n,VIEW),.0,1.);
	vec2 patch = (point.xz+vec2(.67,.49)*point.y)*.646;
	vec2 wear = texture(grain,patch).ba-.5;
	float fine = texture(grain,patch*3.8).a-.5;
	float rough = .62;
	float metal = .0;
	vec3 surface = dye;
	vec3 shine = vec3(.0);
	if (finish == 10 || finish == 0) {
		vec2 wood = texture(grain,UV*vec2(.72,.53)).rg;
		float cut = 1.84*(wood.r-.51)+.77*(texture(grain,UV).r-.49);
		surface *= clamp(1.+cut*(OUTPUT_IS_SRGB?.49:.97)+.14*wear.x,.47,1.4);
		rough = .58+.18*wear.y-.1*cut;
		if (finish==10) {
			surface = boardwalk(surface,wear.x);
			float boundary = min(6.10-abs(point.x),6.045-abs(point.z-.25));
			float counter = length(max(abs(point.xz-vec2(-4.82,.25))-vec2(1.26,4.68),vec2(.0)));
			surface *= (.56+.44*smoothstep(.02,.59,boundary))*(.32+.68*smoothstep(.01,.74,counter));
			// Reflected work light where the service bay opens over the boards.
			vec2 beam = (point.xz-vec2(-3.29,.25))*vec2(.84,.52);
			shine = vec3(.95,.43,.14)*max(.0,1.-dot(beam,beam))*(trading?.12:.038);
		}
	} else if (finish == 1 || finish==9 || finish==2) {
		metal = finish==1 ? .49 : .068;
		rough = .358+.171*wear.y;
		float chip = smoothstep(.18,.394,wear.x+.32*fine)*(.3+.66*edge);
		surface *= 1.+.32*wear.x+.28*fine;
		surface = mix(surface, surface*vec3(.47,.91,.78), chip);
		float skim = max(.0,1.-abs(reflect(-VIEW,n).y-.17)*3.);
		shine = vec3(.12,.119,.094)*(edge*edge+skim*skim*.48)*(metal+.11);
	} else if (finish==3 || finish==6 || finish==12 || finish==14) {
		vec2 seam = patch*vec2(427.,665.);
		float weave = cos(seam.x)*sin(seam.y)*(1.-smoothstep(1.,3.,length(fwidth(seam))));
		surface *= .99+.143*wear.x+.167*fine+.145*weave;
		rough = .784;
		RIM = .14;
		RIM_TINT = .39;
	} else if (finish==4 || finish==11 || finish==13) {
		// Warm always-on landing lights. Lamps under the canopy catch up
		// to the work bench after the first successful unloading.
		float power = finish==13 ? .89+.13*sin(phase.x*1.4+point.z) : 1.04;
		if (point.y>1. && point.y<2.16) power *= trading ? 1.22 : .69;
		shine = dye*power;
		surface *= .147;
		rough = .24;
	} else if (finish==5) {
		BACKLIGHT = dye*.39;
		shine = dye*edge*.164;
	} else if (finish==8) {
		rough = .26;
		surface *= .98+.102*wear.y;
		shine = dye*edge*.195;
	}
	// Tide stain, flecks of salt and wet leather below the loaded waterline.
	if (point.y<-.107) {
		float wet = 1.-smoothstep(-.87,-.257,point.y+wear.x*.36+fine*.163);
		float salt = smoothstep(.08,.44,wear.y+.52*fine)*wet;
		surface *= mix(vec3(1.),vec3(.39,.615,.556),wet);
		surface = mix(surface,vec3(.6,.77,.61),salt*.61);
		rough = mix(rough,.284,wet);
	}
	float contact = .79+.21*smoothstep(.0,.16,abs(point.y-.817));
	ALBEDO = surface*contact;
	ROUGHNESS = clamp(rough,.235,.932);
	METALLIC = metal;
	SPECULAR = .36;
	EMISSION = shine+dye*vec3(.097,.118,.134);
}

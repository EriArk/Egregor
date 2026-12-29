// SPDX-License-Identifier: GPL-3.0-or-later
// Opaque enamel, stamped brass, indicators and moulded signal lenses share
// a finish. All motion comes from the visit. No TIME, glow or light budget.
shader_type spatial;
render_mode unshaded;

uniform vec3 accent;
uniform vec4 maker;  // hand, machinery die, gallery die, grain offset
uniform vec4 motion; // approach, clamp, engine load, hatch
uniform vec4 watch;  // service stage, brake, locator breath, transfer
uniform vec3 power;
uniform vec3 loaded;
varying float finish_id;
varying vec3 local;

void vertex() {
	local = VERTEX;
	finish_id = round(COLOR.a*255.);
}

float soft(float field, float aa) {
	return 1. - smoothstep(-aa, aa, field);
}

vec3 lamp(vec2 q, int bank, vec3 glass, vec3 refl, float edge, float aa) {
	float level = power[bank];
	float r = length(q);
	float ridge = sin(q.y * 62.);
	float mould = .06 * (1.-smoothstep(.03,.11,aa));
	float body = mix(.25,1.,level) * (.82+.24*smoothstep(.82,.94,r)+mould*ridge);
	vec3 core = glass * body;
	core += vec3(.054,.042,.037) + glass * (.047+.27*level) * (1.-smoothstep(.30,.96,r));
	float rim = soft(abs(r-.878)-.027,aa);
	core += glass * rim * (.27+.47*level);
	// The opal is brightest at the edge. A narrow meniscus reflection
	// runs over the flutes but stays off the directional inlay.
	float window = soft(abs(q.y-.70+.24*q.x*q.x+.15*refl.y)-.043, aa);
	core += vec3(.47,.55,.61)*window*(.42+.58*level)*(1.-smoothstep(.57,.84,abs(q.x)));
	core += vec3(.62,.55,.40)*edge;
	// Count and silhouette echo the lanterns on the full-size gear.
	vec2 u = q-vec2(0.,.119);
	vec2 dir = bank==1 ? u : vec2(u.y,bank==0 ? -u.x : u.x);
	float chevron = max(abs(dir.x)-.49,abs(dir.y+.87*abs(dir.x)-.236)-.162);
	float foot = max(abs(dir.x)-.115,abs(dir.y+.017)-.296);
	float icon = min(chevron,foot);
	float y = abs(q.y+.557);
	float studs = length(vec2(q.x,y))-.073;
	if (bank==1) {
		studs = .7071*(abs(abs(q.x)-.142)+y-.096);
	} else if (bank==2) {
		float bar = min(abs(q.x),abs(abs(q.x)-.245));
		studs = max(bar-.054,y-.081);
	}
	float mark = min(icon,studs);
	core = mix(core,vec3(.09,.075,.080), soft(mark-.045,aa));
	core = mix(core,vec3(1.,.931,.745),soft(mark,aa));
	// The activated wick reads as a continuous white ring even at low saturation.
	core += level*vec3(.72,.66,.53)*soft(abs(r-.884)-.039,aa);
	return core;
}

vec3 die(vec2 p, float aa) {
	// The two dies are the Crown machine shop (left) and landing (right).
	vec2 q = (vec2(abs(p.x),p.y)-vec2(.257,.145))*vec2(26.,39.);
	float leaves = mix(4.+maker.y*2.,3.+maker.z,step(.0,p.x));
	float seal = .50+.170*cos(leaves*atan(q.y,q.x+.001));
	float icon = min(abs(length(q)-seal)-.104,length(q)-.139);
	vec3 base = mix(vec3(.095,.13,.18),accent*.54,.58);
	return mix(base,vec3(1.,.86,.51),soft(icon,aa*28.));
}

void fragment() {
	vec3 p = local;
	int tag = int(round(finish_id));
	vec3 n = normalize(NORMAL);
	vec3 ref = reflect(-VIEW,n);
	float slope = max(dot(n,normalize(vec3(-.38,.62,.715))),0.);
	float side = max(dot(n,normalize(vec3(.82,.30,-.40))),0.);
	float rim = pow(1.-clamp(dot(VIEW,n),0.,1.),3.);
	float sweep = pow(max(.0,1.-abs(ref.y-.33)),10.);
	float fall = pow(max(.0,1.-abs(ref.x+.41)),19.);
	float aa = clamp(max(fwidth(p.x),fwidth(p.y))*.64,.00010,.012);
	vec3 dye = COLOR.rgb;
	// Work in the same sRGB swatches as the mill. A local diffuse gradient
	// retains small bevels against both the dark watch and the sun window.
	vec3 lit = vec3(.50,.534,.599)+slope*vec3(.57,.53,.448)+side*vec3(.22,.32,.45);
	vec3 col = dye*lit;
	float brush = .5+.5*sin(740.*p.y+3.*sin(44.*p.x+maker.w));
	float texture_mix = 1.-smoothstep(.001,.004,aa);
	if (tag==0 || tag==2) {
		if (tag==0) {
			col += .044*sweep + .104*rim + .019*texture_mix*(brush-.5);
			// Contact shade at the three fixed wells on the raked plate.
			float d = min(length(p.xy+vec2(0.,.024)),length(vec2(abs(p.x)-.515,p.y+.062)));
			col *= 1.-.52*(1.-smoothstep(.175,.222,d))*(1.-step(.006,abs(p.z)));
		}
	} else if (tag==1 || tag==24) {
		float band = smoothstep(.04,.47,ref.y);
		float polish = .36+.39*slope+.28*band+.154*rim;
		col = dye * (polish + .075*texture_mix*(brush-.5));
		col += (.46*sweep+.21*fall)*vec3(1.,.87,.69) + .24*side*vec3(.37,.65,.83);
	} else if (tag==3) {
		col = dye*(.69+.36*slope)+.092*rim;
	} else if (tag==4) {
		col = vec3(1.,.85,.44)+vec3(.0,.137,.52)*watch.z;
	} else if (tag==5) {
		col = accent*lit;
	} else if (tag==6) {
		col = mix(vec3(.16,.21,.20),dye,smoothstep(.65,1.,motion.y));
	} else if (tag==7) {
		float along = -p.x*maker.x;
		float reach = along>.0 ? smoothstep(.56,.60,along+.588*motion.x) : step(-along,.67*motion.y);
		float pilot = .16*step(.5,watch.x);
		col = mix(vec3(.071,.106,.149),dye,pilot+reach*(.56+.26*watch.w));
	} else if (tag==8) {
		float stripe = soft(.47-fract((p.x+p.y*.57)*36.),aa*24.);
		vec3 rest = mix(vec3(.102,.144,.163),vec3(.58,1.,.79),motion.y*.86);
		col = mix(rest,mix(vec3(.2,.12,.1),dye,stripe),watch.y);
	} else if (tag==9) {
		col = mix(vec3(.09,.175,.207),dye,motion.w);
	} else if (tag<13) {
		col = lamp(p.xy/.135,tag-10,dye,ref,rim,aa/.135);
	} else if (tag<16) {
		col = dye*(.30+.8*power[tag-13]);
	} else if (tag<19) {
		col = dye*(.36+.12*step(.5,watch.x)+.54*power[tag-16]);
	} else if (tag<22) {
		col = mix(vec3(.122,.19,.236),dye,loaded[tag-19]) + .15*watch.w;
	} else if (tag==22) {
		col = die(p.xy,aa);
		// Permanent service brings out a gilded edge on each shop's stamp.
		float border = max(abs(abs(p.x)-.257)*.66,abs(p.y-.145));
		col = mix(col,vec3(1.,.77,.34),step(1.5,watch.x)*smoothstep(.019,.024,border));
	} else if (tag==23) {
		col = dye*(.51+.53*slope)+sweep*.29+rim*.37;
	} else if (tag==25) {
		float ridges = cos(915.*p.x);
		col *= 1.+.18*ridges*texture_mix;
		col += .17*sweep;
	} else if (tag==26) {
		col = dye*lit + accent*(.12+rim*.33) + .19*fall;
	}
	col = clamp(col,vec3(0.),vec3(1.));
	ALBEDO = OUTPUT_IS_SRGB ? col : col*col;
}

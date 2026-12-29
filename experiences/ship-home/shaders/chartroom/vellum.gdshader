// SPDX-License-Identifier: GPL-3.0-or-later
// One opaque finish. The plotter, proof sheet and globe read the same survey.
// No TIME or repeated landscape queries. The host owns the shift and the sun.
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D soundings : repeat_enable, filter_linear;
uniform vec2 berth;
uniform bool charted;
uniform vec3 hull;
uniform vec3 silk;
uniform vec3 summit;
uniform vec3 district;  // craft, street plan, maker
uniform vec4 shift;     // phase, daylight, close inspection, staffed and drawing
uniform vec4 inks;      // fraction traced, seal, paper, tied charts
uniform float cover;

varying float finish_id;
varying vec3 local;

const vec3 METAL = vec3(.965,.765,.421);
const vec3 LINEN = vec3(1.,.919,.72);
const vec3 BLUE = vec3(.065,.183,.244);
const vec3 VERMILION = vec3(.855,.194,.122);

void vertex() {
	finish_id = round(COLOR.a*255.);
	local = VERTEX;
	if (finish_id==12.) {
		VERTEX.y = mix(.546,VERTEX.y,cover);
		local.y = VERTEX.y-1.092*(1.-cover);
	} else if (finish_id==17.) {
		VERTEX.y += 1.039*(1.-cover);
	}
}

float edge(float field, float aa) {
	return 1.-smoothstep(-aa,aa,field);
}

float rose(vec2 p, float aa) {
	vec2 q = abs(p);
	float ray = max(q.x,q.y)*.198 + min(q.x,q.y) - .198;
	float inner = max(abs(q.x-q.y),q.x+q.y-.78) - .122;
	return edge(min(ray,inner),aa);
}

float ruled(vec2 p, float period, float width, float aa) {
	vec2 k = abs(fract(p/period+.5)-.5)*period;
	return edge(min(k.x,k.y)-width,aa);
}

// North is negative local island Z. A texel centre is exactly one of 112
// spokes. R carries the headland radius, G is elevation relative to the sea.
vec3 survey(vec2 p) {
	vec2 radial = p*vec2(1.,-1./.9);
	float t = fract(atan(radial.y,radial.x+.000003)/TAU+1.);
	float u = t+.5/112.;
	float r = max(.01,texture(soundings,vec2(u,.5/16.)).r*1.5*.353);
	float d = length(radial);
	float h = texture(soundings,vec2(u,(.5+15.*clamp(d/r,0.,1.))/16.)).g-.16;
	return vec3(d-r,h,t);
}

vec3 print_chart(vec2 p, float aa, bool tracing) {
	vec3 sample_at = survey(p);
	float coast = sample_at.x;
	float h = sample_at.y;
	float land = charted ? edge(coast,aa)*smoothstep(-.007,.006,h) : 0.;
	float margin = min(.5965-abs(p.x),.5445-abs(p.y));
	float deckle = sin(p.x*186.)*sin(p.y*120.);
	float wash = .5+.5*sin(p.y*31.+sin(p.x*29.)+sin(p.x*67.+p.y*54.));
	vec3 sheet = LINEN*(.962+.026*wash+.016*deckle);
	vec3 lake = mix(vec3(.152,.488,.552),vec3(.549,.785,.74),1.-smoothstep(.0,.34,max(.0,coast)));
	float depth = abs(fract(coast*18.+.5)-.5);
	lake += edge(depth-.041,aa*11.)*vec3(.116,.097,.077)*smoothstep(.0,.035,coast);
	// The colour bands are registrations of the actual relief, including
	// the sunken middle of a caldera and the two open channels of a delta.
	float high = clamp(h*1.69,.0,1.);
	vec3 land_ink = mix(vec3(.942,.839,.545),summit,smoothstep(.0,.27,high));
	land_ink = mix(land_ink,vec3(.977,.908,.731),smoothstep(.50,.93,high));
	float shelf = abs(fract(h*9.1+.5)-.5);
	float key = edge(shelf-.062,.055)*smoothstep(.096,.256,h);
	land_ink *= .998-.19*key+.045*wash;
	land_ink = mix(land_ink,BLUE,.52*edge(abs(h)-.004,.004));
	vec3 map = mix(lake,land_ink,land);
	float progress = tracing ? inks.x : 1.;
	float track = edge(abs(coast)-.013,aa);
	if (charted) {
		float wet = 1.-step(progress,sample_at.z);
		// Follow the nib around the island, washing colour over the pencil proof.
		if (tracing && shift.w>.5) {
			vec3 pencil = mix(sheet,BLUE,.10+.21*land);
			map = mix(pencil,map,wet);
		}
		map = mix(map,LINEN,edge(abs(coast)-.022,aa)*.91);
		map = mix(map,BLUE,track);
		map = mix(map,VERMILION,wet*edge(abs(coast)-.007,aa));
		float pier = length(p-berth);
		map = mix(map,LINEN,edge(pier-.033,aa));
		map = mix(map,BLUE,edge(pier-.024,aa));
		map = mix(map,VERMILION,edge(pier-.013,aa));
	}
	map = mix(map,sheet,smoothstep(.045,.215,.245-margin));
	map = mix(map,BLUE,.207*ruled(p,.116,.0014,aa));
	map = mix(map,BLUE,edge(abs(margin-.03)-.004,aa));
	// Unissued stock has no printed coast. The clips reveal a slate with an
	// old dry-point survey. A missing sheet exposes the striped oak register.
	// A booked shift may still be on the ferry. Keep the slate on the desk.
	if (tracing && (shift.x<2.5 || (shift.x==3. && shift.w<.5))) {
		vec3 slate = mix(BLUE,vec3(.098,.36,.42),.31+.58*land);
		slate += ruled(p,.116,.0017,aa)*.094;
		slate += (charted ? track : 0.)*vec3(.28,.30,.25);
		if (shift.x==2.) {
			float joints = edge(abs(fract(p.y*6.+.5)-.5)-.013,aa*5.);
			slate = mix(vec3(.264,.124,.106),vec3(.444,.222,.128),.36+.25*wash-.70*joints);
			float braid = step(.5,fract((p.x+p.y)*8.));
			slate = mix(slate,vec3(1.,.65,.19),braid*edge(abs(margin-.075)-.032,aa));
			slate = mix(slate,LINEN,.72*edge(abs(margin-.129)-.003,aa));
		}
		map = slate;
	}
	vec2 mark = p-vec2(-.467,.419);
	float r = length(mark);
	map = mix(map,BLUE,edge(r-.094,aa));
	map = mix(map,METAL,edge(abs(r-.080)-.004,aa));
	map = mix(map,LINEN,rose(mark/.079,aa/.079));
	if (tracing && inks.y>.5) {
		vec2 seal = p-vec2(-.524,-.411);
		float wax = length(seal)+.0035*sin(163.*seal.x+cos(seal.y*121.));
		map = mix(map,vec3(.50,.128,.07),edge(wax-.063,aa));
		map = mix(map,VERMILION,edge(wax-.053,aa));
		map = mix(map,LINEN,rose(seal/.039,aa/.039));
	}
	return map;
}

vec3 transom(vec2 p, float aa) {
	// A stained-glass section of the local ridge above the ledgers.
	vec2 q = p+.5;
	float day = shift.y;
	vec3 high = mix(vec3(.065,.122,.26),vec3(.169,.501,.641),day);
	vec3 low = mix(vec3(.442,.308,.438),vec3(1.,.775,.44),day);
	vec3 col = mix(low,high,smoothstep(.04,.93,q.y));
	vec2 g = q*vec2(31.,17.)+district.z;
	float star = fract(sin(dot(floor(g),vec2(51.83,11.27)))*3137.11);
	col += LINEN * step(.83,star)*edge(length(fract(g)-.5)-.067,aa*24.)*(1.-.8*day);
	vec2 sun = (q-vec2(.47+.24*day,.52+.23*day))*vec2(1.71,1.);
	float circle = length(sun);
	col += vec3(.45,.33,.15)*(1.-smoothstep(.0,.32,circle));
	col = mix(col,LINEN,edge(circle-.095,aa));
	col = mix(col,METAL,edge(abs(circle-.144)-.004,aa));
	float ridge = texture(soundings,vec2(q.x,.44)).g;
	col = mix(col,mix(hull,low,.34),edge(q.y-.265-ridge*.36,aa));
	col = mix(col,hull*.64,edge(q.y-.098-.12*ridge-.087*cos(q.x*9.+district.x),aa));
	float muntin = abs(fract((p.x+.5)*(district.y+3.))-.5);
	return mix(col,BLUE,.85*edge(muntin-.019,aa*4.));
}

vec3 globe(vec3 p, float aa) {
	vec3 sphere = normalize(p-vec3(-2.061,1.728,-.305));
	vec3 sample_at = survey(sphere.xy*.627);
	float land = charted ? edge(sample_at.x,aa)*smoothstep(-.008,.006,sample_at.y) : 0.;
	vec3 water = vec3(.075,.34,.458)+.085*sphere.y;
	vec3 col = mix(water,mix(summit,LINEN,.28+sample_at.y*.49),land);
	vec2 lines = vec2(atan(sphere.x,sphere.z+.00003),asin(clamp(sphere.y,-1.,1.)));
	col += METAL*(.52*ruled(lines,PI/8.,.011,aa*3.));
	col += .31*LINEN*edge(abs(sample_at.x)-.009,aa);
	return col;
}

void fragment() {
	int tag = int(round(finish_id));
	vec3 p = local;
	float aa = clamp(max(fwidth(p.x),max(fwidth(p.y),fwidth(p.z)))*.57,.00014,.027);
	float day = shift.y;
	float writing = shift.w;
	vec3 n = normalize(NORMAL);
	vec3 world_n = normalize(mat3(INV_VIEW_MATRIX)*n);
	vec3 refl = reflect(-VIEW,n);
	float sun = max(0.,dot(world_n,vec3(-.282,.743,.606)));
	float warm = max(0.,dot(world_n,vec3(.53,.42,.732)));
	float rim = pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	float sheen = pow(max(0.,1.-abs(refl.y-.36)),10.);
	float beam = pow(max(0.,1.-abs(refl.x+.38)),12.);
	float tiny = 1.-smoothstep(.003,.014,aa);
	vec3 dye = COLOR.rgb;
	vec3 ambient = mix(vec3(.315,.382,.506),vec3(.519,.565,.60),day);
	vec3 light = ambient + (.29+.25*day)*sun*vec3(1.,.942,.794)
		+ warm*vec3(.296,.174,.087)*(1.-day*.55+.18*writing);
	vec3 col = dye*light;
	if (tag==0) {
		float grain = sin(151.*p.y+23.*p.x+6.*sin(p.z*13.+p.x*7.+district.z));
		col *= 1.+.068*grain*tiny;
		col += vec3(.115,.063,.018)*(sheen+.54*rim);
	} else if (tag==1 || tag==17) {
		col = dye*(.33+.35*sun+.24*smoothstep(-.04,.57,refl.y)+.18*day+.19*rim);
		col += (.44*sheen+.32*beam+.21*warm)*vec3(1.,.84,.55);
		col += vec3(.08,.156,.217)*smoothstep(.1,.61,refl.x);
	} else if (tag==3 || tag==4) {
		col = dye*light*(tag==3 ? hull : silk)+(.132*rim+.08*sheen);
		if (tag==3 && abs(p.x)<2.27 && p.z>.38 && p.y<.57) {
			col *= .86+.14*smoothstep(.14,.44,p.y);
		}
	} else if (tag==5) {
		col = mix(vec3(1.,.684,.319),LINEN,.49+.38*n.y);
		col += vec3(.06,.063,.047)*(writing+shift.z);
	} else if (tag==6) {
		col = dye*light+.098*rim;
	} else if (tag==7) {
		col = globe(p,aa)*light+.15*sheen+.21*rim;
	} else if (tag==8 || tag==19) {
		vec3 cloth = tag==8 ? hull : silk;
		float seam = 1.-smoothstep(.0,.045,abs(fract(p.x*3.142)-.5));
		col = cloth*dye*light*(1.12+.29*seam);
	} else if (tag==9) {
		col = transom(UV,aa*.42);
	} else if (tag==10 || tag==11) {
		vec2 uv = tag==10 ? UV : -UV;
		col = print_chart(uv*vec2(1.193,1.089),aa,tag==10);
		col *= mix(vec3(.849,.732,.618),vec3(1.04,1.025,.986),day)+.036*shift.z;
	} else if (tag==12) {
		float rib = smoothstep(.03,.08,abs(fract(p.y*12.)-.5));
		col = hull*light*(.59+.36*rib);
		float r = length(p.xy);
		col = mix(col,METAL,.82*edge(abs(r-.331)-.009,aa));
		col = mix(col,silk,rose(p.xy/.31,aa/.31));
	} else if (tag==13 || tag==14) {
		col = dye*light+.16*sheen+.27*rim;
	} else if (tag==15) {
		float check = step(.5,fract(p.x*16.+district.x*.28));
		col = mix(silk,LINEN,check*.52)*light;
	} else if (tag==16) {
		float hatch = step(.5,fract(UV.x*6.+UV.y*.88));
		col = shift.x==2. ? mix(BLUE,vec3(1.,.667,.19),hatch) : (inks.z>.5 ? silk : BLUE);
	} else if (tag==18) {
		float index = round((p.y+.174)/.098);
		col = mix(BLUE,.62*LINEN+.38*silk,step(index+.5,inks.x*4.));
	}
	col = clamp(col,vec3(.0),vec3(1.));
	ALBEDO = OUTPUT_IS_SRGB ? col : col*col;
}

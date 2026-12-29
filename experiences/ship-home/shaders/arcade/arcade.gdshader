// SPDX-License-Identifier: GPL-3.0-or-later
// All the ironwork, turned wood, came and moving parts in a single pass.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D windows : repeat_disable, filter_linear_mipmap;
uniform sampler2D stamps : repeat_disable, filter_linear_mipmap;
uniform vec3 house;
uniform vec3 trim;
uniform vec3 sky;
uniform vec3 leaf;
uniform vec2 guild;
uniform vec4 shift; // three actual shift phases, then local daylight
uniform vec3 hood;
uniform float seconds;

varying flat int finish;
varying vec3 dye;
varying vec3 axis;
varying vec3 point;
varying vec3 eye;

mat2 swing(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	finish = int(round(COLOR.a*255.));
	dye = COLOR.rgb;
	point = VERTEX;
	axis = NORMAL;
	if (finish==5) dye *= leaf;
	if (finish==6) dye *= house;
	if (finish==10) dye *= trim;
	if (finish>=16 && finish<=19) {
		// The hand follows light, never host or system clock minutes. The
		// escapement swings between the two weights under the paired gears.
		vec2 pivot = vec2(0.,3.618);
		float hand = (1.-shift.w)*PI;
		float side = sign(point.x);
		if (finish==17) {
			pivot = vec2(side*1.714,2.153);
			hand = side*.098*sin(PI*seconds);
		}
		if (finish==18) {
			pivot = vec2(side*1.714,3.412);
			hand = side*TAU*seconds/15.;
		}
		if (finish==19) {
			pivot = vec2(side*1.714,4.044);
			hand = -side*TAU*seconds/9.+.32;
		}
		mat2 rotation = swing(hand);
		point.xy = rotation*(point.xy-pivot)+pivot;
		axis.xy = rotation*axis.xy;
	}
	if (finish>=24 && finish<=26) point.y += .391*hood[finish-24];
	if (finish==27) {
		dye *= dye.g<.92 ? vec3(1.) : trim;
		point.z += .034*sin(PI*seconds*.5+point.x*1.35)*clamp(5.09-point.y,0.,1.);
	}
	dye *= dye;
	eye = -(transpose(mat3(MODELVIEW_MATRIX))*MODELVIEW_MATRIX[3].xyz);
	VERTEX = point;
}

vec3 indicator(int phase, float seconds_now) {
	if (phase==0) return vec3(.129,.082,.054);
	if (phase==1) return vec3(.887,.564,.207);
	if (phase==2) return vec3(1.28,.164,.038);
	if (phase==3) return vec3(1.51,.923,.327)*(.93+.146*sin(TAU*.25*seconds_now));
	if (phase==4) return vec3(.241,1.233,.616);
	return vec3(.284,.756,1.);
}

float pool(vec3 d, float width) {
	float t = clamp(1.-dot(d,d)/(width*width),0.,1.);
	return t*t;
}

void fragment() {
	vec3 n = normalize(axis);
	vec3 v = normalize(eye-point);
	float facing = min(1.,abs(dot(n,v)));
	float edge = (1.-facing)*(1.-facing);
	float day = shift.w;
	vec3 warm = vec3(1.,.489,.181);
	vec3 air = mix(vec3(.239,.457,.963),sky,day);
	vec3 p = point;
	vec3 half_room = vec3(abs(p.x),p.yz);
	vec3 light;
	if (finish==13 || finish==28) {
		vec2 pos = finish==13 ? UV : (UV+guild)*vec2(.25,.33333333);
		vec3 glass = finish==13 ? texture(windows,pos).rgb : texture(stamps,pos).rgb;
		// Small trapped bubbles and a second reflection across the lead.
		float fleck = texture(grain,(p.xy+p.zy*.537)*.751).r-.5;
		float gleam = smoothstep(.935,.983,abs(v.z+.18*v.y+fleck*.082));
		vec3 back = mix(vec3(.381,.413,.636),vec3(1.46,1.29,1.14),day);
		if (finish==28) back = mix(vec3(1.38,.99,.582),vec3(1.),day);
		light = glass*glass*back*(1.+.39*fleck);
		light += air*(.015+.104*edge)+vec3(.078,.112,.112)*gleam*day;
	} else if (finish==4 || finish==11 || finish==15) {
		light = dye*(finish==4 ? 1.46 : .873)+vec3(.061,.044,.037);
		if (finish==15) {
			vec3 far_sky = mix(vec3(.112,.231,.536),.774*sky+vec3(.572,.433,.182),day);
			light = dye*far_sky*(1.12-.19*edge)+.041*air;
		}
	} else if (finish>=21 && finish<=23) {
		light = indicator(int(shift[finish-21]),seconds)+vec3(.082,.041,.026)*edge;
	} else {
		vec3 d = texture(grain,UV).rgb-.5;
		vec3 base = dye;
		float metal = float(finish==1 || (finish>=16 && finish<=19));
		float gloss = .042+.358*metal;
		if (finish==0) {
			float knots = texture(grain,UV*vec2(.39,.811)).g-.5;
			base *= clamp(1.+.882*d.g+.33*d.b+.613*knots,.47,1.59);
		} else if (finish==3 || finish==20 || finish==27) {
			float weft = sin(113.*p.y+19.*p.x)*sin(81.*p.x-46.*p.z);
			base *= 1.+.482*d.r+.295*d.g+.067*weft;
			gloss = .016;
		} else {
			base *= 1.+.373*d.b+.254*d.r;
			if (finish==6 || finish==10) gloss = .085;
		}
		// Daylight through the south panes and roof, reflected lamplight and
		// a narrow local pool under each shop's real signal hood.
		float south = smoothstep(-2.5,5.73,p.z);
		float sun = max(0.,dot(n,vec3(-.281,.642,.711)));
		float diffuse = max(0.,dot(n,vec3(.461,.663,-.587)));
		vec3 fill = mix(vec3(.161,.151,.234),vec3(.292,.308,.338),day);
		fill += air*(.219+.449*day)*(.16+diffuse);
		fill += vec3(1.14,.871,.551)*(.171+.737*day)*(.297+sun)*(.714+.394*south);
		fill *= 1.-.269*smoothstep(4.041,6.647,p.y);
		float gate = pool(half_room-vec3(1.714,2.629,5.308),1.646);
		float portal = pool(half_room-vec3(.504,1.994,5.317),1.207);
		float overhead = pool(p-vec3(0.,4.622,.19),4.335);
		fill += warm*(.091+min(1.11,UV2.y*3.53)+(.51-.207*day)*overhead
				+gate*(1.04-.34*day)+.167*south);
		fill += vec3(.212,.879,.711)*portal*.457;
		float north = pool(half_room-vec3(2.972,2.346,-2.246),1.47);
		float entry = pool(half_room-vec3(3.494,2.346,3.275),1.47);
		fill += (.764-.389*day)*(north*indicator(int(shift.y),seconds)
				+entry*indicator(int(p.x<0. ? shift.x : shift.z),seconds));
		vec3 ray = reflect(-v,n);
		float stripe = smoothstep(.86,.989,1.-abs(ray.y-.473+.253*ray.x));
		float streak = smoothstep(.795,.983,abs(ray.x)-.073*abs(ray.z));
		vec3 shine = warm*(.102+.931*stripe)+air*(.091+.672*streak);
		shine += vec3(.192,.336,.412)*smoothstep(.683,.964,ray.z)*day;
		light = base*fill*(1.-metal*.103);
		light += shine*mix(vec3(1.),base,.561*metal)*(gloss+edge*(.061+.285*metal));
		light *= .122+.878*pow(clamp(UV2.x,.051,1.),1.57);
		light /= 1.+.674*max(vec3(0.),light-.437);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(vec3(0.),light)) : light;
}

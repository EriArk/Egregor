// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

#include "res://shaders/littoral/swell.gdshaderinc"

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D imprint : filter_linear_mipmap, repeat_disable;
uniform vec4 contacts[72];
uniform float side;
uniform float growth;
uniform vec4 undertow : source_color;
uniform vec4 pearl : source_color;
uniform float exposure;
uniform vec3 light_filter = vec3(1.);
uniform float reach;
uniform float level;
uniform float limit;
uniform float climb;
varying vec2 bed;
uniform vec4 flow; // local wind, rain, outdoor clock
varying vec2 at;
varying float visibility;
varying float energy;
varying float swell;
varying flat int print_id;

vec3 linear_ink(vec3 c) {
	return OUTPUT_IS_SRGB ? c*(c*(.305306*c+.682171)+.012523) : c;
}

void vertex() {
	print_id = -1;
	if (UV.y >= 2.) {
		// Reconstruct the same local frame and taper as the opaque
		// piece. Empty slots collapse to a point without a draw split.
		vec4 mark = contacts[int(UV.y)-2];
		float extent = length(mark.zw);
		print_id = min(3,int(.5*extent));
		vec2 axis = mark.zw / max(.0001,extent);
		mat2 turn = mat2(axis,vec2(-axis.y,axis.x));
		float dist = length((MODELVIEW_MATRIX*vec4(mark.x,0.,mark.y,1.)).xyz);
		visibility = 1.-smoothstep(.68*growth,growth,dist);
		UV = VERTEX.xz+.5;
		float scale = extent-2.*float(print_id);
		at = mark.xy + turn*VERTEX.xz*(side*scale*visibility);
		VERTEX = vec3(at.x,.006,at.y);
		bed = vec2(0.);
		energy = 0.;
	} else {
		at = VERTEX.xz;
		// Depth is affine on every terrain face. Its zero is precisely
		// the contact with Water, including the short triangle diagonals.
		float grade = length(NORMAL.xz);
		bed = vec2(level-VERTEX.y,clamp(grade/max(.12,NORMAL.y),.34,1.6));
		// The second set of faces stays on its original terrain plane,
		// just above the sand. Connect the broken tongues across grade
		// changes instead of stretching a flat sheet uphill.
		bool film = UV.y < -2.;
		if (film) print_id = -2;
		VERTEX.y = film ? -bed.x+.005 : .005;
		float d = length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
		visibility = 1. - smoothstep(.55*reach, reach, d);
		if (film) visibility *= -3.-UV.y;
		float onshore = clamp(.52 - .5*dot(NORMAL.xz,flow.xy),0.,1.);
		energy = mix(.77,1.,smoothstep(-17.,-2.,UV.x))*exposure*(.48+.39*onshore+.18*length(flow.xy)+.32*flow.z);
	}
	swell = littoral_phase(MODEL_MATRIX[3].xz+at,flow);
}

// A soft occlusion and one short broken highlight follow the outline,
// including between neighbouring stems. There is no circular decal.
vec4 water_mark(vec2 uv) {
	vec4 ripple = texture(ripples, at*.32 + flow.w*vec2(.019,-.031));
	vec4 masks = texture(imprint,uv+.018*(ripple.rg-.5));
	float shade = masks[max(0,print_id)];
	float phase = swell+dot(uv-.5,vec2(4.13,-2.4))+3.4*ripple.b;
	float rim = 1.-smoothstep(.013,.053,abs(shade-.065-.025*sin(phase)));
	float flash = smoothstep(.41,.87,ripple.g+.19*sin(phase*.83));
	float gleam = rim*flash*(.28+.17*flow.z);
	float dark = .68*smoothstep(.0,.57,shade);
	float alpha = dark+gleam*(1.-dark);
	vec3 shadow = linear_ink(undertow.rgb)*.16;
	vec3 ink = mix(shadow,linear_ink(pearl.rgb),gleam/max(.001,alpha));
	return vec4(ink,alpha);
}

// Work in the original sloping face. The backwash wets a wider, broken
// fan than the crest. Keep a damp skirt after the water retreats.
vec4 swash() {
	float t = flow.w;
	vec4 surge = texture(ripples, at*.056 + t*vec2(.006,-.004));
	vec4 chop = texture(ripples, at*.23 + .11*surge.gb + t*vec2(-.017,.014));
	vec4 lace = texture(ripples, at.yx*.61 + .13*chop.bg - t*vec2(.024,.012));
	float cross_sea = sin(swell+3.7*(surge.g-.5));
	float beat = .5+.5*sin(swell+cross_sea*.64+2.*(surge.g-.5));
	float broad = smoothstep(.23,.74,.56*surge.b+.44*surge.r);
	float lobe = (chop.b-.5)*.46+(chop.g-.5)*.23+(lace.r-.5)*.079;
	float steep = smoothstep(.39,1.31,bed.y);
	float run = energy*mix(1.06,.87,steep);
	// Both surfaces have exactly the same position and wet colour at
	// zero depth. Blend back to their different substrates away from it.
	float roll = smoothstep(.38,.74,.49*chop.g+.51*lace.b+.07*broad);
	float join_weight = 1.-smoothstep(.002,.047+.012*(surge.r-.5),abs(bed.x));
	vec3 line = linear_ink(undertow.rgb)*(.72+.58*chop.r);
	line = mix(line,linear_ink(pearl.rgb),.072+.61*roll*roll);
	if (print_id == -2) {
		float dry = -bed.x;
		float d = dry / mix(.42,bed.y,.55);
		float aa = clamp(fwidth(d),.005,.093);
		float drive = .5+.5*sin(swell-.63+cross_sea*.59+2.*(surge.g-.5));
		float froth = roll;
		float toe = (.103+.321*drive+.141*lobe+.077*(surge.b-.5))*run;
		float front = d-toe-.16*lobe-.042*(lace.b-.5);
		float body = 1.-smoothstep(-.033-aa,.046+aa,front);
		float wet = 1.-smoothstep(.06,.42,front);
		float threads = 1.-smoothstep(.004,.025+aa,abs(front));
		float white = threads*(.14+.72*froth);
		white += body*froth*froth*(.27+.34*drive)*smoothstep(.0,.042,d);
		float contact = 1.-smoothstep(.0,.132,d);
		vec3 water = linear_ink(undertow.rgb)*(.65+.42*chop.r);
		vec3 sand = water*vec3(.42,.38,.33);
		vec3 tint = mix(sand,water,max(contact,body*.75));
		tint = mix(tint,linear_ink(pearl.rgb),clamp(white*1.6,0.,1.));
		float wash_in = .28*wet+.14*body+.26*contact;
		float mask = step(0.,dry)*(1.-smoothstep(.62*climb,climb,dry));
		float alpha = mix(wash_in+white*(1.-wash_in),1.,join_weight)*mask;
		return vec4(mix(tint,line,join_weight),alpha);
	}
	float d = max(.0,bed.x/bed.y);
	float aa = clamp(fwidth(d),.009,.2);
	float shore = .036+run*(.107+.33*beat+.114*broad+.067*cross_sea+lobe);
	float rim = d-shore;
	float wash = 1.-smoothstep(-aa,.026+aa,rim);
	float web = .52*chop.r+.48*lace.g;
	float air = smoothstep(.31,.68,.6*surge.g+.4*chop.b);
	float froth = smoothstep(.41,.63,web+.24*lace.a+.09*air);
	float edge = 1.-smoothstep(.012,.055+aa,abs(rim));
	float wet = 1.-smoothstep(.01,.108+aa,d);
	float cap = wash*(.135+.56*froth+.28*chop.a);
	cap = max(cap, edge*(.32+.64*air));
	float finish = smoothstep(.34,.69,.67*surge.b+.33*chop.b+.21*(beat-.5));
	cap *= (.25+.72*finish)*(.93+flow.z*.07)*(1.-wet*.74)*min(1.,energy*1.39);
	// Small runnels break the returning wash right at the bed.
	float fingers = smoothstep(.38,.73,chop.g+.22*lace.b);
	float seam = 1.-smoothstep(.009,.046+aa,abs(d-.106-.21*lobe));
	cap += .17*seam*fingers*(1.-.6*beat)*energy;
	// Seaward of the returning wash only a few broken arcs catch light.
	float echo = d - (.26+.68*run+.31*broad+.31*beat+lobe*1.31);
	float comb = 1.-smoothstep(.0,.041+aa,abs(echo));
	cap += comb*smoothstep(.52,.86,air+.21*chop.a)*.32*energy;
	float depth = (1.-smoothstep(.0,2.35,.92*d+.23*lobe))*(.24+.09*steep+.16*wash);
	vec3 pigment = linear_ink(undertow.rgb)*(.61+.68*surge.r);
	vec3 crest = mix(linear_ink(pearl.rgb),vec3(.84,1.,.96),.32+.57*chop.g);
	float base = depth+.31*wet;
	float alpha = cap+base*(1.-cap);
	vec3 sea = mix(pigment,crest,cap/max(.001,alpha));
	// Only the uphill film owns the contact itself.
	float submerged = (1.-step(bed.x,.0))*(1.-smoothstep(limit*.61,limit,bed.x));
	return vec4(mix(sea,line,join_weight),mix(alpha,1.,join_weight)*submerged);
}

void fragment() {
	vec4 ink;
	if (print_id<0) {
		ink = swash();
	} else {
		ink = water_mark(UV);
	}
	ALBEDO = ink.rgb*light_filter;
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(ALBEDO);
	ALPHA = clamp(ink.a,0.,1.)*visibility;
}

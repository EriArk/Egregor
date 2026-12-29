// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;

#include "res://shaders/littoral/swell.gdshaderinc"

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec4 channel : source_color;
uniform vec4 shallows : source_color;
uniform vec3 light_filter = vec3(1.);
uniform vec4 flow;
uniform float reach;
uniform vec4 poses[3]; // field metres from island centre, heading of hull X
uniform vec3 heave;
varying vec4 edge; // oriented phase, windward factor, beam, vertical offset
varying vec2 place;
varying float fade;

vec3 pigment(vec3 c) {
	return OUTPUT_IS_SRGB ? c*(c*(.305306*c+.682171)+.012523) : c;
}

void vertex() {
	int body = int(VERTEX.y+.5);
	vec4 frame = poses[body];
	if (dot(frame.zw,frame.zw)<.5) {
		VERTEX = vec3(0.);
		edge = vec4(0.);
		place = vec2(0.);
		fade = 0.;
	} else {
		mat2 basis = mat2(frame.zw,vec2(-frame.w,frame.z));
		vec2 outward = basis*UV2;
		place = frame.xy+basis*VERTEX.xz;
		// Carry the phase of the existing bank wash through each side
		// of the hull. The contact stays on Water as the deck heaves.
		float phase = littoral_phase(MODEL_MATRIX[3].xz+place,flow);
		float pressure = clamp(.52-.48*dot(outward,flow.xy),.0,1.);
		float beam = body==0 ? .0 : 1.;
		// Leave the stem and propulsion ripples to the boat. These
		// port and starboard sheets follow the broadside at rest.
		float side = 1.-beam*smoothstep(3.36,5.,abs(VERTEX.x));
		float ride = heave[body];
		float lift = .5+.5*sin(phase-UV.y*4.+.6*pressure);
		float rim = 1.-smoothstep(.0,.53,abs(UV.y));
		float h = .006+(.013+.041*lift*lift+.026*flow.z)*rim*(.64+.54*pressure);
		VERTEX = vec3(place.x,h,place.y);
		edge = vec4(phase,pressure,beam,ride);
		fade = side*(1.-smoothstep(.59*reach,reach,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz)));
	}
}

void fragment() {
	float d = UV.y;
	float wet = smoothstep(-.155,-.041,d)*(1.-smoothstep(.52,1.04,d));
	float t = flow.w;
	float s = UV.x*TAU;
	vec4 run = texture(ripples,place*.107+t*vec2(.014,-.018));
	vec4 suds = texture(ripples,place*.37+.044*run.bg+t*vec2(-.032,.016));
	float sling = sin(s*9.+run.b*2.+1.22*t);
	float lap = .5+.5*sin(edge.x+.61*sling+1.86*(run.b-.5));
	float fetch = .34+.49*edge.y+.22*flow.z+.14*edge.z;
	float push = fetch*(.054+.25*lap+.077*sling);
	float wrack = (suds.b-.5)*.072+(run.b-.5)*.10;
	float drift = d+.22*edge.w;
	float aa = clamp(fwidth(d)*.64,.004,.079);
	// The dark reflected hull touches a narrow wet line even in a lull.
	// A wider detached run arches away and splits into lace at its tip.
	float contact = 1.-smoothstep(.023,.061+aa,abs(drift-.024-.48*wrack));
	float front = drift-push-wrack-.13*edge.z;
	float curve = 1.-smoothstep(.017,.063+aa,abs(front));
	float fringe = 1.-smoothstep(.0,.028+aa,abs(front-.076-.071*suds.b));
	float froth = smoothstep(.42,.73,.48*run.b+.52*suds.b+.14*lap);
	float foam = contact*(1.-edge.z)*(.45+.47*froth)+(.25+.65*froth)*curve+.54*fringe*froth;
	foam += (1.-smoothstep(.03,.25,abs(front)))*(.47*suds.a+.15*run.a);
	foam = clamp(foam*(.64+.43*fetch),.0,.91);
	float shade = (1.-.58*edge.z)*(.73-.21*lap)*(1.-smoothstep(.0,.72+.24*edge.z,drift));
	float alpha = shade+(1.-shade)*foam;
	vec3 under = pigment(channel.rgb)*(.19+.39*run.b);
	vec3 bright = mix(vec3(.79,.98,.96),pigment(shallows.rgb),.17);
	vec3 color = mix(under,bright,foam/max(alpha,.001))*light_filter;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(vec3(.0),color)) : color;
	ALPHA = alpha*wet*fade;
}

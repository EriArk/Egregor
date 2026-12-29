// SPDX-License-Identifier: GPL-3.0-or-later
// Opaque enamel, optically coated panes and instrument lights in one draw.
// The high nibble selects rigid motion. The shaft or stroke is in part space.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 enamel : source_color;
uniform vec3 signal_colour : source_color;
uniform vec3 coast : source_color;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float phase;

varying vec3 ink;
varying vec3 p;
varying float polish;
varying float lamp;
varying flat int deck;

void vertex() {
	int code = int(round(COLOR.a*255.));
	int mode = code/16;
	int finish = code%16;
	// Carry the metal grain with each moving part. All periods divide
	// the one-hour rollover of TIME, including the two opposed drums.
	p = VERTEX;
	if (mode==3 || mode==4) {
		float slide = UV.x * sin(TIME*(TAU/20.) + phase + UV.y);
		if (mode==3) VERTEX.z += slide;
		else VERTEX.y += slide;
	} else if (mode>0) {
		float rate = mode==1 ? TAU/18. : (mode==2 ? -TAU/30. : (mode==5 ? TAU/24. : TAU/36.));
		float a = rate*TIME + phase;
		mat2 spin = mat2(vec2(cos(a),sin(a)), vec2(-sin(a),cos(a)));
		if (mode==1) {
			VERTEX.yz = UV + spin*(VERTEX.yz-UV);
			NORMAL.yz = spin*NORMAL.yz;
		} else if (mode==5) {
			VERTEX.xy = UV + spin*(VERTEX.xy-UV);
			NORMAL.xy = spin*NORMAL.xy;
		} else {
			VERTEX.xz = UV + spin*(VERTEX.xz-UV);
			NORMAL.xz = spin*NORMAL.xz;
		}
	}
	vec3 paint = pow(COLOR.rgb,vec3(2.2));
	if (finish==8) paint *= enamel;
	if (finish==15) paint *= mix(coast,vec3(1.),.13);
	float key = max(dot(NORMAL,normalize(vec3(.414,.85,-.618))),0.);
	float fill = max(dot(NORMAL,vec3(-.69,.48,.53)),0.);
	ink = paint*(vec3(.145,.184,.288)+vec3(.94,.825,.67)*key+vec3(.39,.21,.115)*fill);
	polish = finish==1 ? 1. : .24;
	lamp = 0.;
	deck = finish==3 && NORMAL.y>.9 ? 1 : 0;
	if (finish==12) {
		ink = mix(paint,signal_colour,.18)*(.42+.6*key+.22*NORMAL.y);
		polish = 1.67;
	} else if (finish==11 || finish==13 || finish==14) {
		lamp = 1.;
		ink = paint.r>paint.b*1.45 ? paint*vec3(1.93,1.44,1.) : mix(paint,signal_colour,.35)*1.45;
		if (finish==13) ink *= .84+.34*sin(TIME*(TAU/4.)+phase);
		if (finish==14) {
			float beat = .5+.5*cos(TIME*PI+phase+p.z*.51);
			ink *= .46+1.12*beat*beat;
		}
	}
}

void fragment() {
	vec2 uv = vec2(p.x+p.z*.68,p.y*.785-p.z*.15);
	vec2 patina = texture(grain,uv*.195).ba-.5;
	float seam = p.y*.22+.073;
	float channel = 1.-smoothstep(.012,.038,abs(fract(seam)-.5));
	channel *= 1.-smoothstep(.023,.162,fwidth(seam));
	vec3 layer = ink*(.995+.235*patina.x+.17*patina.y-channel*.16);
	// Flush paint on the working plane. Free for clamp soles everywhere,
	// with no coplanar decal or transparent layer at the gallery window.
	if (deck!=0) {
		float x = abs(p.x);
		float z = p.z-abs(x-4.8)*.78;
		float w = max(.018,fwidth(z));
		float stripe = 1.-smoothstep(.15,.15+w,abs(fract(z*.39)*2.56-1.28));
		stripe *= smoothstep(3.79,3.79+w,x)*(1.-smoothstep(5.92,5.92+w,x));
		float line = 1.-smoothstep(.04,.04+w,abs(x-6.18));
		float slot = 1.-smoothstep(.04,.04+w,abs(x-2.39));
		// Flush drain slots and lock alignment marks between the skids.
		// Filter the thin joints out before they become subpixel lines.
		float bay = abs(fract(p.z*.39+.46)*2.56-1.28);
		float joint = 1.-smoothstep(.015,.015+w,bay);
		float edge_gap = 1.-smoothstep(.032,.032+w,abs(x-3.58));
		float button = 1.-smoothstep(.075,.075+w,length(vec2(x-3.29,bay-.23)));
		float datum = (1.-smoothstep(.098,.098+w,x))*(1.-smoothstep(.71,.71+w,bay));
		float fade = 1.-smoothstep(.15,.52,w);
		layer *= 1.-.66*slot-.17*fade*edge_gap;
		layer *= 1.-.53*joint*fade;
		layer += vec3(.22,.18,.126)*button*fade;
		layer = mix(layer,vec3(.94,.61,.26),max(line,stripe)*(1.-smoothstep(.27,1.,w)));
		layer = mix(layer,vec3(.38,.69,.81),.73*datum*fade);
	}
	float edge = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	float sheen = pow(max(0.,1.-abs(reflect(-VIEW,NORMAL).y-.04)),10.);
	layer += edge*(.59+.53*polish)*vec3(.068,.121,.204);
	layer += polish*sheen*vec3(.141,.091,.062);
	ALBEDO = mix(layer,ink,lamp);
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(max(vec3(0.),ALBEDO));
}

// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, shadows_disabled;

uniform vec3 light_filter = vec3(1.);
uniform vec4 flow; // horizontal wind, rain, seconds outdoors
uniform vec2 cycle = vec2(1.,0.); // sunlight and tide
uniform bool nocturnal;
uniform vec3 pilot = vec3(0.,100.,0.); // relative to this eye
uniform float reach = 26.;
varying vec3 pigment;
varying vec3 finish; // wetness, wax, glow
varying float rib;

void vertex() {
	vec4 centre = MODELVIEW_MATRIX[3];
	float d = length(centre.xyz);
	vec4 clip = PROJECTION_MATRIX*centre;
	vec2 limits = clip.w+1.18*(vec2(1.)+abs(vec2(PROJECTION_MATRIX[0].x,PROJECTION_MATRIX[1].y)));
	int kind = int(round(COLOR.a*255.));
	bool plucked = kind>=6 && INSTANCE_CUSTOM.a<.5;
	pigment = vec3(0.);
	finish = vec3(0.);
	rib = 0.;
	if (plucked || d>=reach || d<.21 || any(greaterThan(abs(clip.xy),limits))) {
		VERTEX = vec3(0.);
	} else {
		vec3 p = VERTEX;
		float seed = INSTANCE_CUSTOM.x;
		float variation = INSTANCE_CUSTOM.y;
		float phase = 6.283185*seed;
		float h = max(0.,p.y);
		mat3 axes = mat3(MODEL_MATRIX);
		float height = INSTANCE_CUSTOM.b*(4./3.)+(axes*p).y;
		float swell = sin(flow.w*1.55+phase);
		// A retreating tide leaves a dark stain on the bark. Spray reaches
		// higher than the water plane but cannot raise the ground or foot.
		float salt = .12+.72*cycle.y+.048*swell;
		float wet = max(.77*flow.z,1.-smoothstep(salt-.17,salt+.21,height));
		float night = 1.-smoothstep(.04,.65,cycle.x);
		float bloom = nocturnal ? night : cycle.x;
		float glow = .0;
		if (kind>=2) {
			vec2 wind = vec2(dot(flow.xy,axes[0].xz),dot(flow.xy,axes[2].xz));
			wind /= max(1.,length(wind));
			vec2 side = vec2(-wind.y,wind.x);
			float gust = sin(1.75*flow.w+phase+2.9*h)+.34*sin(3.95*flow.w+variation*8.);
			vec2 drift = wind*(.041+.047*gust)+side*(.026*swell);
			// Movement at the calyx is slight enough to preserve the anchor.
			p.xz += drift*h*h;
			if (kind<6) {
				vec3 touch = mat3(INV_VIEW_MATRIX)*centre.xyz-pilot;
				float brushed = 1.-smoothstep(.19,.79,length(touch));
				p.xz += (transpose(axes)*touch).xz*brushed*(.32*h);
				p.y -= h*h*(.074*flow.z+.153*brushed);
				if (kind==3 || kind==4) rib = 1.;
				if (kind==5) glow = night*(nocturnal ? .50 : .21);
			}
			if (kind==9) {
				// Three individually folded airborne seeds rise on the lee
				// side and dwindle away. Every vertex on a seed shares a phase.
				float t = fract(flow.w*.15/6.283185*5.+seed+UV.x);
				float size = smoothstep(.0,.18,t)*(1.-smoothstep(.51,1.,t));
				size *= smoothstep(.17,.77,bloom)*(1.-smoothstep(.14,.72,flow.z));
				vec3 cup = vec3(0.,.318,0.);
				p = cup+(VERTEX-cup)*size;
				p.y += .09+.306*t+.024*sin(phase+t*9.);
				p.xz += wind*(.11*t+.45*t*t)+side*sin(t*8.+UV.x*6.28)*.116;
				glow = .37+.39*night;
			} else if (kind>=6) {
				float flicker = .79+.19*sin(flow.w*2.3+phase);
				glow = kind==8 ? .64+.54*night*flicker : .055+.17*night;
				if (kind==7) {
					float glint = max(.0,cos(UV.x*7.-flow.w*1.85+phase));
					glow += .18+.38*night+glint*glint*glint*glint*.33;
				}
			}
		}
		VERTEX = p*(1.-smoothstep(.73*reach,reach,d))*smoothstep(.21,.56,d);
		float hue = variation-.5;
		pigment = COLOR.rgb*vec3(1.+.32*hue,1.+.033*hue,1.-.29*hue);
		pigment *= mix(vec3(1.),light_filter,.32)*(.54+.46*smoothstep(.0,.23,h));
		finish = vec3(wet,kind>=4 ? 1. : .0,glow);
	}
}

void fragment() {
	// Pale veins follow the actual crease. Irregular oil glints on the
	// whorl are lit by the field sun, including on the reverse spiral.
	float edge = abs(UV.x-.5);
	float line = 1.-smoothstep(.0,.068,edge);
	float fork = smoothstep(.83,.99,cos(UV.y*43.-edge*8.));
	vec3 ink = pigment*(1.+rib*(.28*line+.11*fork));
	ink *= mix(vec3(1.),vec3(.68,.79,.88),finish.x);
	ALBEDO = OUTPUT_IS_SRGB ? ink : ink*ink;
	ROUGHNESS = .82-.21*finish.y-.32*finish.x;
	SPECULAR = .18+.19*finish.y+.25*finish.x;
	EMISSION = (OUTPUT_IS_SRGB ? pigment : pigment*pigment)*finish.z;
}

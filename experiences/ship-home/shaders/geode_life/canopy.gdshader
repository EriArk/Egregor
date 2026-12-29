// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/geode_life/contact.gdshaderinc"
uniform vec3 feet;
uniform vec3 air;
uniform vec3 moss;
uniform vec3 entry;
uniform vec3 opening;
uniform vec3 shaft;
varying vec3 position_in_cave;
varying vec3 to_eye;
varying vec3 pigment;
varying vec3 emission;
varying float exposure;

float well(vec3 p, vec3 hole) {
	vec2 offset = p.xz-hole.xz;
	return 1./(1.+dot(offset,offset)*.103);
}

void vertex() {
	mat4 model = local_from_world * MODEL_MATRIX;
	vec3 root = model[3].xyz;
	vec3 p = VERTEX;
	vec4 gene = INSTANCE_CUSTOM;
	float kind = floor(8.*gene.w+.5);
	float heat = UV2.y;
	bool seam = heat>7.;
	if (seam) {
		root = p;
		kind = 8.;
		gene = vec4(.0);
		heat -= 8.;
	}
	bool ore = kind==2.;
	bool lily = kind==3.;
	bool flight = kind==4. || kind==5.;
	float t = clock.x;
	float phase = gene.x*6.283185;
	float tempo = .91+.23*gene.y;
	vec3 response = arrival(root);
	float live = max(response.x,response.y);
	float surge = response.z;
	float awake = ore ? open_at(clock.y) : open_at(clock.z);
	float sway = sin(t*tempo+phase);
	float flee = 1.-smoothstep(.25,1.48,length(root.xz-feet.xz));
	if (ore || lily) {
		// Unfurl about the base of the calyx. Curl the tip up as its
		// horizontal radius contracts so the leaf keeps its full length.
		if (heat>1.5) {
			heat -= 2.;
			float joint = ore ? .88 : .187;
			float radius = length(p.xz);
			float h = p.y-joint;
			float angle = (1.-awake)*1.23 + .036*sway;
			float a = clamp(atan(h,radius)+angle,-.17,1.348);
			float len = length(vec2(radius,h));
			p.xz *= cos(a)*len/max(.0001,radius);
			p.y = joint+sin(a)*len;
		}
		if (lily) {
			p.y += .019*sway*smoothstep(.0,.18,p.y);
		}
		live = max(live,awake);
	} else if (flight) {
		// Paired hinged wings beat independently from the looping body.
		float orbit = t*tempo + phase;
		float flutter = sin(15.*orbit+gene.z*2.);
		if (heat>3.) {
			heat -= 4.;
			float flap = .89*flutter+.31;
			p.y += abs(p.x)*sin(flap);
			p.x *= cos(flap);
		}
		float c = cos(orbit);
		float s = sin(orbit);
		p.xz = mat2(vec2(c,-s),vec2(s,c))*p.xz + vec2(c,-s)*(.272+.097*gene.y);
		p.y += .094*sin(orbit*2.) + .031*flutter + .23*live + .28*flee + .35*surge;
	} else if (kind<1.5) {
		float flex = kind<.5 ? smoothstep(.07,1.51,p.y) : smoothstep(.0,2.36,-p.y);
		p.xz += flex*vec2(.031*sway,.016*cos(1.427*t+phase));
		if (kind<.5) {
			p.xz *= 1.+.03*flex*flee;
			p.y *= 1.-.14*flex*flee;
		}
	}
	VERTEX = p;
	vec3 pt = (model*vec4(p,1.)).xyz;
	position_in_cave = pt;
	to_eye = (local_from_world*vec4(CAMERA_POSITION_WORLD,1.)).xyz - pt;
	vec3 ink = vec3(UV,UV2.x);
	vec3 tint = mix(crest,pool,.25+.53*gene.z);
	if (kind==1. || kind==6. || kind==7.) {
		ink = mix(ink,mix(moss,tint,heat),.41);
	} else if (ore || lily) {
		ink = mix(ink,ore ? crest : pool,.24*heat);
	}
	pigment = ink*(.91+.16*gene.y);
	float sun = .91*well(pt,opening)+.82*well(pt,shaft)+.86*well(pt,entry);
	exposure = .066+.59*sun+.11*live;
	float pulse = .5+.5*sin(t*1.71+phase+pt.z*1.36);
	float intensity = .45+.095*pulse+.38*live+.23*response.y;
	if (seam) {
		float flow = smoothstep(.36,1.,sin(pt.z*2.28-t*3.3+pt.x*.71));
		intensity = .082+.044*pulse+.34*response.x+response.y*(.52+.48*flow);
	} else if (ore || lily) {
		intensity = .13 + .073*pulse+.87*awake+.12*response.y;
	} else if (flight) {
		intensity += .31+.26*pulse;
	}
	emission = heat*(ink*(intensity+.84*surge)+.27*surge);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(position_in_cave),dFdy(position_in_cave)));
	vec3 v = normalize(to_eye);
	n *= sign(dot(v,n));
	float light = .44+.56*max(.0,dot(n,vec3(.48,.77,-.41)));
	float edge = 1.-max(.0,dot(n,v));
	float sheen = edge*edge*(.13+.066*n.y);
	vec3 c = pigment*((.76+exposure)*light+.066)+emission+sheen*pigment.gbr;
	float dist = length(to_eye);
	float fog = 1.-exp(-max(.0,dist-2.4)*.026);
	ALBEDO = light_space(mix(c,air,fog));
}

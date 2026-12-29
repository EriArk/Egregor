// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://shaders/copper_mine/oxide.gdshaderinc"
// stripe count, studied, operating circuit (idle, bypass, main), cart travel
uniform vec4 readout;
varying vec3 p;
varying flat float finish;
varying flat float vertical;
varying flat float tag;

void vertex() {
	p = VERTEX;
	finish = round(UV2.x);
	vertical = 1.-step(.31,abs(NORMAL.y));
	tag = UV2.y;
	if (finish==18.) {
		// The cart runs towards -X. Each wheel turns about its own axle
		// while the load and chassis remain rigid in the same draw.
		vec2 hub = vec2(sign(p.x)*.597,.36);
		float a = smoothstep(0.,1.,readout.w)*9.155/.238;
		vec2 u = vec2(cos(a),sin(a));
		mat2 turn = mat2(u,vec2(-u.y,u.x));
		VERTEX.xy = hub+turn*(VERTEX.xy-hub);
		NORMAL.xy = turn*NORMAL.xy;
	} else if (finish==13.) {
		// Whole turns in the 128-second water cycle, including the jet.
		float jet_time = cycle.x*(6.28318531/128.);
		float t = max(0.,-p.y);
		VERTEX.xz *= (.67+cycle.w*.42)*(1.+.071*cos(t*32.+jet_time*183.));
		VERTEX.x += .036*sin(p.y*10.7+jet_time*86.)*t;
	}
}

// Integrate the narrow cut across a pixel at a grazing angle. Keep
// the seam in board space so it cannot swim as the camera approaches.
float joint(float distance_to_cut, float half_gap, float footprint) {
	float w = max(footprint*.5,.00001);
	return clamp((half_gap+w-distance_to_cut)*.5/w,0.,min(1.,half_gap/w));
}

float contact(vec2 local_offset, vec2 half_size) {
	vec2 d = abs(local_offset)-half_size;
	return max(d.x,d.y);
}

void fragment() {
	vec3 c = sqrt(max(COLOR.rgb,vec3(0.)));
	vec3 glow = vec3(0.);
	float rough = UV.x;
	float metal = UV.y;
	vec2 st = vec2(p.x+.519*p.y,p.z+.617*p.y);
	vec4 oxide = texture(grain,st*.273);
	vec4 fleck = texture(grain,st*1.923+.02*oxide.rg);
	float scratches = smoothstep(.65,.826,oxide.a*.36+fleck.g*.71);
	float patina = smoothstep(.667,.861,oxide.r*.83+fleck.a*.32);
	float edge = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float coat = .08;
	if (finish==1.) {
		c = mix(c,stripe*(.48+.894*c.g),.57);
		c = mix(c,vec3(.59,.308,.166),scratches*.41);
		coat = .316;
	} else if (finish==2.) {
		c *= .927+.11*oxide.g;
		c = mix(c,sand,.183*patina);
	} else if (finish==3. || finish==18.) {
		c = mix(c,vec3(.128,.526,.457),patina*.59);
		c += vec3(.101,.078,.023)*scratches;
		metal = min(metal,.478);
		rough = max(.332,rough);
		coat = .276;
		glow += vec3(.084,.054,.026)*edge*edge;
	} else if (finish==4.) {
		vec2 board = vertical>.5 ? vec2(p.y,st.x) : st;
		float fibre = texture(grain,vec2(board.x*.21,board.y*.9)+oxide.rg*.012).g;
		c *= .81+.351*fibre;
		rough = .726;
	} else if (finish==5. || finish==6.) {
		c *= .867+.267*fleck.g;
	} else if (finish==7.) {
		c = mix(c,stripe,.26);
		c *= .98+.12*oxide.g;
	} else if (finish==9.) {
		// Flush saw cuts and the soft footings of the three fixed
		// assemblies. The entry shadow stays under the arch.
		vec2 q = vec2(p.x,p.z+.05*p.x);
		float row = q.y*2.81;
		float plank = floor(row+.5);
		float wear = texture(grain,q*vec2(.057,.805)+oxide.rg*.009).g;
		float toe = p.z+5.68+.175*p.x;
		float rim = smoothstep(.0,1.65,toe)*smoothstep(.0,3.13,9.95-abs(p.x));
		c *= (.615+.34*rim+.101*sin(plank*8.21))*(.769+.422*wear);
		float gap = joint(abs(row-plank),.022,fwidth(row));
		float cut = joint(abs(fract(q.x*.178+plank*.69)-.5),.00197,.178*fwidth(q.x));
		c *= 1.-.42*max(gap,cut);
		float pump = contact(p.xz-vec2(-8.464,.648),vec2(1.072,2.266));
		float rack = contact(p.xz-vec2(9.021,2.48),vec2(.775,2.179));
		float gate = max(2.968-abs(p.x),abs(p.z-8.958)-.565);
		float near_base = min(min(pump,rack),min(gate,11.23-p.z));
		float shelter = 1.-smoothstep(.12,2.32,abs(p.z-9.27));
		float shade = .58*(1.-smoothstep(-.05,.925,near_base))+.33*shelter;
		c = mix(c,c*vec3(.44,.52,.63)+vec3(.015,.007,.028),shade);
		float line = stroke(toe-.475,.029,.024);
		c = mix(c,vec3(.84,.67,.38),line*.73);
		rough = .835;
	} else if (finish==10.) {
		// The observed count is independent of the floating water mark.
		float on = step(tag,readout.x+.02);
		c = mix(vec3(.149,.109,.104),vec3(1.,.862,.484),on);
		glow = vec3(.987,.621,.237)*on*(.651+.224*readout.y);
	} else if (finish==11.) {
		c = mix(vec3(.926,.348,.113),vec3(.423,1.,.801),readout.y);
		glow = c*(.547+.121*sin(cycle.x*3.14159));
	} else if (finish==12.) {
		float bubble = smoothstep(.71,.835,texture(grain,st*.421-vec2(0.,cycle.x*.28125)).g);
		c = mix(vec3(.025,.478,.52),vec3(.117,.929,.851),.36+.6*bubble);
		glow = c*(.4+.49*smoothstep(.943,.997,p.y));
		coat = .74;
	} else if (finish==13.) {
		float foam = texture(grain,vec2(p.x*.84,p.y*.84+cycle.x*.53125)).g;
		c = mix(vec3(.025,.43,.534),vec3(.71,.972,.862),foam);
		glow = c*.356;
	} else if (finish==14. || finish==15.) {
		float open = 1.-step(.25,abs(readout.z-(finish-13.)));
		float pulse = .735+.235*cos(6.283185*(tag-cycle.x*.5));
		c = mix(vec3(.115,.175,.177),finish==14. ? vec3(1.,.602,.142) : vec3(.121,.921,.69),open);
		glow = c*open*pulse;
	} else if (finish==16.) {
		c = mix(c,shale,.285);
		c *= .69+.44*oxide.g+.13*fleck.g;
		rough = .918;
	} else if (finish==17.) {
		vec3 line = mix(vec3(1.,.208,.056),vec3(.167,.99,.761),smoothstep(.62,.868,cycle.z));
		c = mix(line,vec3(1.,.625,.111),step(.5,readout.z)*(1.-step(1.5,readout.z)));
		glow = c*(.64+.071*sin(6.283185*cycle.x));
	} else if (finish==19.) {
		c = mix(vec3(.227,.153,.176),ore,.55+.29*fleck.r);
		glow = c*(.139+.268*fleck.a);
	} else if (finish==20.) {
		float tooth = smoothstep(.46,.506,fract(p.x*2.166-p.y*2.45));
		c = mix(vec3(.172,.186,.194),vec3(.996,.647,.137),tooth);
	} else {
		glow = c*tag*.738;
	}
	c *= .942+.106*oxide.r;
	vec3 albedo = pigment(c);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough,.227,.94);
	METALLIC = min(metal,.54);
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = .335;
	EMISSION = albedo*.111+pigment(glow);
}

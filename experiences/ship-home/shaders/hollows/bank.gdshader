// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled;

// Match the aquifer's pigments, but sample the sky over the island.
// Coordinates travel with the rock during a descent or a camera pivot.
uniform sampler2D pigment : filter_linear_mipmap, repeat_enable;
uniform vec3 shadow_ink;
uniform vec3 stone_ink;
uniform vec3 sand_ink;
uniform vec3 moss;
uniform vec3 mineral;
uniform vec3 lake;
uniform vec3 sun;
uniform vec3 ray = vec3(.43,.81,.31);
uniform float day = 1.;
uniform float age;
uniform float pitch;
uniform float phase;
uniform vec3 contact;
uniform float pulse;

varying vec3 pos;
varying vec3 eye;
varying vec2 mark;
varying vec2 grain;

void vertex() {
	eye = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
	mark = UV;
	grain = UV2;
	if (UV.x > 3.5 && UV.x < 5.5) {
		float flex = UV2.x;
		float beat = sin(age*1.9 + phase + UV2.y*TAU);
		VERTEX.xz += vec2(.037,.015)*beat*flex;
		if (UV.x > 4.5) {
			VERTEX.y += flex * (-.112 + .139*contact.z + .024*beat);
			VERTEX.x += flex * .036*cos(age+phase+UV2.y*TAU);
		}
	}
	pos = VERTEX;
}

void fragment() {
	vec3 v = normalize(eye-pos);
	vec3 n = normalize(cross(dFdx(pos),dFdy(pos)));
	n *= sign(dot(n,v));
	float edge = 1. - clamp(dot(n,v),.0,1.);
	float facing = max(.0,dot(n,ray));
	vec2 plane = abs(n.y) > .76 ? pos.xz : vec2(pos.x+.71*pos.z, pos.y-.17*pos.x);
	vec4 tile = texture(pigment, plane*vec2(.26,.19) + vec2(.081,.19)*phase);
	vec4 seam = texture(pigment, plane*vec2(.92,.86) + tile.rg*.064);
	float split = tile.g*.63 + seam.r*.37;
	float ash = tile.r + .37*seam.g - .66;
	float bed = pos.y*pitch + .23*pos.x - .18*pos.z + .17*tile.g + .055*seam.r;
	float vein = abs(fract(2.36*bed) - .43);
	float joint = 1. - smoothstep(.012,.062,vein);
	float gloss = smoothstep(.83,.99,split);
	float flare = pulse * (.51+.49*cos(5.4*length(pos-vec3(0.,.0,-1.)) - age*6.));
	float shimmer = .49+.51*sin(age*2.4 + phase + pos.x*3. - 2.5*pos.y);
	float wet = 1. - smoothstep(.08,.98,length(pos.xz-vec2(1.01,1.73)));
	vec3 base;
	vec3 shine = vec3(.0);
	float t = mark.x;
	float occlusion = .68 + .32*smoothstep(-.09,.69,pos.y);
	if (t < 1.5) {
		float inside = clamp(t,.0,1.);
		float fleck = smoothstep(.61,.79,split);
		float slope = smoothstep(.14,.95,n.y);
		float bedding = .44 + .31*cos(bed*5.) + .42*ash;
		vec3 dry = mix(stone_ink, sand_ink, .17 + .30*bedding + .14*fleck);
		float coat = smoothstep(.42,.68,split+.13*n.y)*slope;
		base = mix(dry, moss, coat*(.56+.24*contact.z));
		base *= mark.y * (.96+.32*ash-.26*joint + .12*gloss);
		base = mix(base, shadow_ink*.41, inside*(1.0-mark.y));
		float waterline = smoothstep(1.05,1.48,pos.z)*wet;
		shine += lake * waterline * (.063+contact.y*.09+contact.z*.29+flare*.25);
		float halo = 1./(1.+.87*dot(pos-vec3(.06,1.,.17),pos-vec3(.06,1.,.17)));
		shine += lake * halo * (.093 + contact.z*.32);
		float glints = joint * smoothstep(.58,.81,split) * smoothstep(.16,1.42,pos.y);
		shine += mineral * (.13 + contact.x*.69 + contact.z*.15) * glints * (.4+.5*shimmer);
	} else if (t < 2.5) {
		float rim = smoothstep(.32,.83,abs(mark.y)+.18*ash);
		base = mix(sand_ink,stone_ink,.32+.36*rim)*(.81+.38*ash-.11*joint);
		occlusion = grain.x;
		shine += lake * (.06+.21*contact.z)*(1.-occlusion);
	} else if (t < 3.5) {
		float h = grain.x;
		float flash = h*.55 + .17*n.x + .23*shimmer + .28*edge;
		base = mix(stone_ink*.43,mineral,clamp(flash,.0,1.));
		shine += mineral * (.14+.38*contact.x+.34*contact.z+.42*flare)*(.31+flash);
		shine += vec3(.5,.75,.87)*smoothstep(.78,1.08,flash)*(.29+.53*contact.z);
	} else if (t < 4.5) {
		base = mix(moss*.36,mix(moss,sand_ink,mark.y*.5),grain.x);
		base *= .8+.38*mark.y;
		shine += (moss*.12+lake*.09) * grain.x * contact.z;
	} else if (t < 5.5) {
		base = mix(mineral,moss,.14+mark.y*.32);
		shine += mix(mineral,lake,.23)*(.09+.17*grain.x+contact.z*(.5+.37*shimmer)+.51*flare);
	} else if (t < 6.5) {
		base = mix(vec3(1.,.94,.78),lake*1.42,mark.y);
		shine = base * (.46+.17*contact.y+.23*contact.z);
	} else if (t < 7.5) {
		base = mix(stone_ink,sand_ink,mark.y*.58)*(.86+.41*ash);
		float near_lip = 1. - smoothstep(1.35,3.,pos.z);
		occlusion = .88 - near_lip*.64;
		shine = lake*(.03+.13*contact.z)*near_lip;
	} else {
		base = mix(shadow_ink,stone_ink,.58)*mark.y*(.85+.32*ash);
	}

	vec3 fill = mix(vec3(.29,.38,.55),vec3(.64,.72,.79),day);
	float sky = .81 + .19*n.y;
	vec3 colour = base * (fill*sky + sun*facing*(.17+.64*day)) * occlusion;
	colour = max(colour + shine, vec3(0.));
	ALBEDO = OUTPUT_IS_SRGB ? colour : colour*colour;
}

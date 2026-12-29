// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/copper_mine/oxide.gdshaderinc"
uniform vec3 look;
varying vec2 site;

void vertex() {
	site = VERTEX.xz;
}

float ring(vec2 p, float r, float clock) {
	float d = length(p);
	float crest = stroke(fract(d*1.28-clock)-.37,.042,.101);
	return crest*(1.-smoothstep(.24,r,d));
}

void fragment() {
	vec2 p = site;
	vec3 eye = normalize(look-vec3(p.x,cycle.y,p.y));
	float t = cycle.x;
	vec4 a = texture(grain,p*.096+t*vec2(.015625,-.0234375));
	vec4 b = texture(grain,p*vec2(.119,.293)-t*vec2(.0234375,.03125)+.054*a.ra);
	vec2 wave = (vec2(a.r,b.g)-.48)*.216;
	vec3 n = normalize(vec3(wave.x,1.,wave.y));
	float sky = 1.-max(.0,dot(n,eye));
	vec2 q = p+wave*.87;
	float bank = p.y+5.68+.175*p.x-.12*wave.y;
	float island = length(q-vec2(-.65,-9.286));
	float eddy = ring(q-vec2(-6.482,-5.278),2.6,t*.5625)*cycle.w;
	float current = ring(q-vec2(-2.936,-6.202),1.6,t*.3984375);
	float rim = stroke(bank,.056,.137)+stroke(length(q-vec2(-2.936,-6.202))-.45,.02,.093);
	float cage = max(abs(q.x+.65)-1.421,abs(q.y+9.286)-.985);
	rim += stroke(cage,.027,.105)*(1.-smoothstep(.24,.54,cycle.z));
	// Broken reflections below the two trusses, and travelling intake ripples.
	vec2 shaft = vec2(abs(abs(q.x+.65)-2.92),abs(abs(q.y+9.286)-1.76));
	float block = 1.-smoothstep(.33,.79,max(shaft.x,shaft.y));
	rim += stroke(max(shaft.x,shaft.y)-.43,.026,.137);
	float flick = smoothstep(.76,.938,b.g+.166*a.g);
	vec3 c = mix(vec3(.035,.273,.36),vec3(.052,.753,.718),.53*a.r+.38*b.r+.25*sky);
	c = mix(c,air,sky*sky*.52);
	c *= 1.-.41*block-.22*smoothstep(-.93,.02,bank);
	c += vec3(.71,.95,.88)*(.34*flick+.46*rim*(.39+.61*b.g)+.31*current+.68*eddy);
	c += vec3(.071,.179,.153)*smoothstep(.663,.842,b.a);
	ALBEDO = pigment(c);
	ALPHA = clamp(.814+.132*sky+.19*rim+.13*eddy-.318*(1.-smoothstep(.9,2.43,island)),.46,.977);
}

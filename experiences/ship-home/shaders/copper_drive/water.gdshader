// SPDX-License-Identifier: GPL-3.0-or-later
// The pool lies under the court. The water sheets bend over the stone
// sills. Use the same sampled tide, with gravity pointing down either way.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 race; // flow, time, mine level and supply
varying vec3 bed;
varying flat float curtain;

void vertex() {
	bed = VERTEX;
	// The stilling basin is one flat disc with its own large metre UVs.
	// Lip vertices have displaced normals facing along and across the fall.
	curtain = step(.012,abs(NORMAL.z));
}

void fragment() {
	vec2 q = bed.xz;
	float flow = race.x*.15915494;
	float t = race.y*.15915494;
	vec2 a = q*vec2(.073,.125) + vec2(.0,-2.*flow);
	vec2 b = q*vec2(.149,.094) + vec2(t,flow);
	if (curtain>.5) {
		a = UV*vec2(.66,.093)-vec2(.0,3.*t);
		b = UV*vec2(1.18,.109)-vec2(.0,5.*t);
	}
	vec4 cell = texture(grain,a)-.5;
	vec4 eddy = texture(grain,b+cell.rg*.156)-.5;
	float p = dot(cell.rg,vec2(.71,.53))+.63*eddy.b;
	float ripple = .5+.5*sin(q.y*5.9-6.*race.x+1.45*p+cos(q.x*4.+race.y));
	float shine = smoothstep(.186,.422,p+.089*ripple);
	float glare = pow(1.-abs(dot(NORMAL,VIEW)),3.);
	vec3 deep = mix(vec3(.015,.177,.245),vec3(.02,.26,.295),race.z);
	vec3 tint = mix(deep,vec3(.04,.83,.831),clamp(.26+p*.773+.14*ripple,.0,1.));
	if (curtain>.5) {
		float rim = smoothstep(.349,.49,abs(UV.x-.5)+.037*cell.r);
		tint = mix(tint,vec3(.74,1.,.932),.263+rim*.296+shine*.37);
		tint *= .9+.15*cos(UV.x*65.+p*2.);
	} else {
		// Travelling caustic lines and suspended flecks show the reversal
		// through the eight windows in the middle of the public passage.
		float caustic = 1.-smoothstep(.015,.132,abs(p+.129*sin(2.7*q.x+race.y)));
		tint += vec3(.015,.125,.091)*caustic;
		float radial = abs(length(q)-12.6);
		tint += vec3(.23,.106,.04)*glare*(.21+.56*ripple);
		vec2 v = q-vec2(0.,-9.35);
		float side = length(vec2(abs(v.x)-3.18,v.y));
		float impact = abs(race.w-.5)<.1 ? min(side,length(v)) : side;
		float foam = 1.-smoothstep(.21,1.25,impact+.18*p);
		tint = mix(tint,vec3(.77,1.,.934),foam*(.71+.26*cos(impact*27.-race.y*12.)));
		tint *= .9+.08*cos(radial*1.8+p);
	}
	tint += vec3(.5,.643,.512)*shine*.58+vec3(.02,.052,.047)*race.w;
	ALBEDO = OUTPUT_IS_SRGB ? tint : tint*tint;
}

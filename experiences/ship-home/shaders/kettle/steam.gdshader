// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 boil;  // service clock, kettle, supper, pour
uniform vec3 lip;
uniform vec3 bowl;
uniform vec3 tint;
varying float opacity;
varying float curl;
varying flat float stream;

void vertex() {
	float t = boil.x;
	float u = UV.y;
	float edge = UV.x*2.-1.;
	stream = round(COLOR.r*8.);
	vec3 across = normalize(INV_VIEW_MATRIX[0].xyz*mat3(MODEL_MATRIX));
	if (stream == 5.) {
		opacity = COLOR.b;
		curl = .0;
	} else if (stream == 4.) {
		// The trajectory is recomputed from the actual end of the moving
		// spout. The last point follows the surface filling the bowl.
		VERTEX = mix(lip,bowl,u);
		VERTEX.y += (lip.y-bowl.y)*.73*u*(1.-u);
		VERTEX += across*edge*(.0067+.0008*sin(29.*u-12.*t))*boil.w;
		opacity = boil.w;
		curl = .0;
	} else {
		float strength = stream < 2. ? boil.y : boil.z;
		float phase = COLOR.g*6.283185;
		float turn = 6.8*u-t*(1.7+.52*COLOR.b)+phase;
		float lift = (stream==0. ? .558 : (stream==1. ? .328 : .235));
		lift *= (.36+.64*strength)*COLOR.b;
		float width = (.016+.097*u)*COLOR.b*(.55+.45*strength)*step(.001,strength);
		if (stream == 3.) width *= .69;
		float sway = .046*sin(turn)*u+.012*sin(turn*1.66)*u;
		float drift = .039*COLOR.b*u*u;
		VERTEX.y += u*lift;
		VERTEX.x += drift+.021*u*cos(turn*.91);
		VERTEX.z += .014*u*sin(turn*.65);
		VERTEX += across*(sway+width*edge);
		curl = sin(turn*1.12+phase)*.22;
		opacity = strength*smoothstep(0.,.135,u)*(1.-smoothstep(.23,.99,u));
		opacity *= (.77+.23*sin(turn*1.48))*(stream<2. ? .235 : .167);
	}
}

void fragment() {
	float edge = abs(UV.x*2.-1.+curl);
	float fading = 1.-smoothstep(.035,.99,edge);
	if (stream == 5.) {
		vec2 p = 2.*UV-1.;
		ALBEDO = vec3(.093,.037,.032);
		ALPHA = opacity*(1.-smoothstep(.31,1.,dot(p,p)));
	} else if (stream == 4.) {
		vec3 tea = tint.y<.5 ? vec3(1.,.64,.113) :
			(tint.y<1.5 ? vec3(.66,.82,.285) : vec3(.94,.17,.27));
		float flash = .18+.18*sin(UV.y*33.-boil.x*14.);
		ALBEDO = mix(tea,vec3(1.,.983,.835),flash+.38*pow(fading,5.));
		ALPHA = opacity*(.74+.16*fading);
	} else {
		vec3 light = mix(vec3(1.,.8,.655),vec3(.93,.954,1.),tint.x);
		ALBEDO = mix(light,vec3(1.),.26*tint.z);
		ALPHA = opacity*fading*fading;
	}
}

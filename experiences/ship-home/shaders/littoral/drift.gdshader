// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/littoral/swell.gdshaderinc"

uniform sampler2D forms : filter_nearest, repeat_disable;
uniform vec3 light_filter = vec3(1.);
uniform vec4 flow;
uniform float reach;
uniform vec2 flotation;
varying vec4 dye;
varying float wave;
varying float height;

void vertex() {
	int row = int(INSTANCE_CUSTOM.x*4.)*2;
	VERTEX = texelFetch(forms,ivec2(VERTEX_ID,row),0).xyz;
	dye = texelFetch(forms,ivec2(VERTEX_ID,row+1),0);
	float phase = INSTANCE_CUSTOM.z*6.283185;
	float swell = littoral_phase(MODEL_MATRIX[3].xz,flow);
	float strength = .5+.35*length(flow.xy)+.29*flow.z;
	wave = sin(swell)+.31*sin(2.13*flow.w+phase*2.7);
	float roll = (.68*cos(swell)+.32*cos(1.27*flow.w+phase))*strength;
	// Project the local wind into the frame of each floating object.
	// Distant chips ride low. Seated stone barely moves. A thin leaf
	// lifts one edge and lets the wave run over the opposite margin.
	vec2 wind = vec2(dot(flow.xy,MODEL_MATRIX[0].xz),dot(flow.xy,MODEL_MATRIX[2].xz));
	wind /= max(.01,length(MODEL_MATRIX[0].xz));
	VERTEX.xz += flotation.x*strength*(.015*wave*wind+.009*roll*vec2(-wind.y,wind.x));
	VERTEX.y += flotation.x*(.006*wave+.023*roll*dot(VERTEX.xz,wind));
	VERTEX.y -= flotation.y*mix(1.,.32,INSTANCE_CUSTOM.w);
	height = VERTEX.y;
	float warm = INSTANCE_CUSTOM.y-.5;
	dye.rgb *= vec3(1.+.56*warm,1.+.12*warm,1.-.44*warm)*(.76+.52*INSTANCE_CUSTOM.w);
	float d = length(MODELVIEW_MATRIX[3].xyz);
	float cover = 1.-smoothstep(.68*reach,reach,d);
	VERTEX *= cover;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	vec3 sun = mat3(VIEW_MATRIX)*vec3(.51,.81,-.28);
	float face = .52+.65*max(.0,dot(n,sun));
	float gloss = pow(max(.0,dot(n,normalize(VIEW+sun))),26.);
	float lip = 1.-smoothstep(.0,.039+.012*flow.z,height);
	float wet = 1.-smoothstep(.0,.009,abs(height-.011-.004*wave));
	vec3 paint = dye.rgb*mix(light_filter,vec3(1.),dye.a)*face;
	paint += vec3(.18,.21,.24)*light_filter*gloss*(.39+.42*flow.z+.15*wave);
	ALBEDO = paint*(1.-lip*.47)+wet*light_filter*vec3(.012,.022,.025)*max(.0,wave);
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(ALBEDO);
}

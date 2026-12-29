// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform vec4 dry_tip : source_color;
uniform vec4 wet_tip : source_color;
uniform vec4 bud : source_color;
uniform bool mineral;
uniform vec3 reach;
uniform vec4 flow;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 island_origin;
uniform float shade_scale;
uniform vec3 light_filter = vec3(1.);
uniform vec4 parked = vec4(0.);
uniform vec2 starboard = vec2(1.,0.);
varying vec3 pigment;
varying vec3 up;

vec3 linear_dye(vec3 c) {
	return OUTPUT_IS_SRGB ? c*(c*(.305306*c+.682171)+.012523) : c;
}

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz-island_origin.xz;
	float tint = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;
	float distance_end = reach[int(INSTANCE_CUSTOM.x*3.)];
	float d = length(MODELVIEW_MATRIX[3].xyz)/distance_end;
	float growth = 1.-smoothstep(.62+.12*seed,1.,d);
	// Shrink to the anchored root. Keep the base wide until the tips
	// are low, with no screen-door mask or alpha sorting on thin blades.
	float h = max(0.,VERTEX.y);
	if (!mineral) {
		float phase = dot(root,vec2(.73,.37))+.37*seed;
		float wave = sin(flow.w*1.45+phase)+.43*cos(flow.w*2.05-phase*.54);
		vec2 axis = vec2(dot(normalize(MODEL_MATRIX[0].xyz).xz,flow.xy),
				dot(normalize(MODEL_MATRIX[2].xyz).xz,flow.xy));
		VERTEX.xz *= 1.+(.36*tint-.18)*h;
		VERTEX.xz += axis*(.073+.079*wave)*h*h;
	}
	VERTEX *= vec3(sqrt(growth),growth,sqrt(growth));

	// Match the canopy and the outer edge of the ship's shadow on the soil.
	float shade = textureLod(occlusion,.5+root*shade_scale,0.).r;
	if (parked.z>0.) {
		vec2 delta = root-parked.xy;
		vec2 at = vec2(dot(delta,starboard),dot(delta,vec2(-starboard.y,starboard.x)));
		vec2 ab = abs(at-vec2(0.,.2));
		float rim = length(ab*vec2(1.,.94));
		float box = length(max(ab-vec2(3.3,4.1),vec2(0.)))+3.56;
		float edge = mix(rim,box,step(0.,parked.w));
		shade *= 1.-.87*parked.z*(1.-smoothstep(3.95,11.-1.5*parked.z,edge));
	}
	vec3 leaf = mix(linear_dye(dry_tip.rgb),linear_dye(wet_tip.rgb),INSTANCE_CUSTOM.y);
	float highlight = smoothstep(.5,.94,tint);
	float value = mix(.53,UV.x,.38+.62*growth);
	pigment = mix(leaf,linear_dye(bud.rgb),UV.y*(.12+.88*highlight)*growth);
	pigment *= value*(.69+.49*seed)*(1.-.14*flow.z)*mix(vec3(.38,.42,.59),vec3(1.),shade);
	up = normalize(MODELVIEW_MATRIX[1].xyz);
}

void fragment() {
	// Light from the root plane, never from a flipping subpixel backface.
	NORMAL = up;
	ALBEDO = pigment;
	EMISSION = pigment*vec3(.49,.54,.57)*light_filter;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(ALBEDO);
		EMISSION = sqrt(EMISSION)*.87;
	}
}

void light() {
	float incidence = dot(NORMAL,LIGHT);
	float wrap = LIGHT_IS_DIRECTIONAL ? .035+.22*smoothstep(-.32,.94,incidence) : max(0.,incidence)/PI;
	DIFFUSE_LIGHT += ALBEDO*LIGHT_COLOR*ATTENUATION*wrap;
}

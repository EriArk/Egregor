// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform sampler2D variants : filter_nearest, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;
uniform vec3 patina;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 island_origin;
uniform float shade_scale;
uniform vec4 parked = vec4(0.);
uniform vec2 starboard = vec2(1.,0.);
uniform vec3 light_filter = vec3(1.);
uniform vec3 inlay;
uniform float reach;
uniform float wet;

varying vec3 fibre;
varying vec3 paint;
varying float glaze;
varying float heat;
varying float coverage;

void vertex() {
	// Two adjacent rows per sculpture. No filtering or interpolation
	// between different silhouettes. All coordinates are in local metres.
	int row = int(INSTANCE_CUSTOM.x*6.)*2;
	vec4 shape = texelFetch(variants, ivec2(VERTEX_ID,row), 0);
	vec4 dye = texelFetch(variants, ivec2(VERTEX_ID,row+1), 0);
	VERTEX = shape.xyz;
	glaze = shape.w;
	VERTEX.y *= .78 + .43*INSTANCE_CUSTOM.z;
	vec3 centre = MODEL_MATRIX[3].xyz - island_origin;
	vec2 root = centre.xz;
	// Anchor grain in island metres before applying the distance taper.
	fibre = mat3(MODEL_MATRIX)*VERTEX + centre;
	float shade = textureLod(occlusion, .5 + root*shade_scale, 0.).r;
	// Read the same outer penumbra as biome_strata at the root.
	if (parked.z > 0.) {
		vec2 d = root - parked.xy;
		vec2 at = vec2(dot(d, starboard), dot(d, vec2(-starboard.y, starboard.x)));
		vec2 ab = abs(at - vec2(0., .2));
		float radius = length(ab*vec2(1., .94));
		float box = length(max(ab - vec2(3.3,4.1), vec2(0.))) + 3.56;
		float edge = mix(radius, box, step(0., parked.w));
		shade *= 1. - .87*parked.z*(1. - smoothstep(3.95, 11. - 1.5*parked.z, edge));
	}
	float tint = INSTANCE_CUSTOM.y - .5;
	vec3 pigment = dye.rgb * (dye.rgb * (.305306*dye.rgb + .682171) + .012523);
	paint = pigment * vec3(1. + .39*tint, 1. + .06*tint, 1. - .43*tint);
	paint *= mix(vec3(.38, .42, .59), vec3(1.), shade) * (.68 + .62*INSTANCE_CUSTOM.z);
	heat = dye.a * INSTANCE_CUSTOM.w;
	float d = length(MODELVIEW_MATRIX[3].xyz);
	coverage = 1. - smoothstep(.58*reach, reach, d);
	VERTEX *= .71 + .29*coverage;
}

void fragment() {
	// Use the actual chosen fold's face, including the back of a curled
	// leaf. Screen-door coverage keeps depth on the opaque path.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0. ? -n : n;
	// Keep fine pores round on vertical cuts. Interpolate projections
	// by face inclination so folds never drag a single streak up a wall.
	vec3 axis = abs(mat3(INV_VIEW_MATRIX)*NORMAL);
	axis *= axis;
	axis *= axis;
	axis /= max(.001, axis.x + axis.y + axis.z);
	vec3 soil = texture(grain, (fibre.xz + vec2(.54, -.79)*fibre.y)*1.34).rgb;
	vec3 tile = fibre*2.95 + .049*soil;
	vec3 marks = axis.y*texture(relief, tile.xz).rgb
		+ axis.x*texture(relief, tile.zy).rgb
		+ axis.z*texture(relief, tile.xy).rgb;
	float stain = dot(marks - .5, patina * vec3(1., .51+.69*glaze, 1.));
	float threshold = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715))));
	if (coverage <= threshold) discard;
	float top = dot(NORMAL, VIEW_MATRIX[1].xyz)*.5 + .5;
	float fresnel = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
	ALBEDO = paint*clamp(.49 + .65*soil.g + .31*soil.b + stain, .23, 1.69)*(1. - wet*.13);
	vec3 sky = mix(vec3(.13, .16, .28), vec3(.54, .56, .59), top);
	vec3 gloss = vec3(.13, .19, .27) * fresnel * (.04 + glaze*.68 + wet*.22);
	float crease = (1. - smoothstep(.06, .24, marks.r))*glaze*patina.r;
	EMISSION = (ALBEDO*sky + gloss)*light_filter + inlay*heat*coverage*(1. + crease);
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(ALBEDO);
		EMISSION = sqrt(EMISSION)*.87;
	}
}

void light() {
	float cosine = dot(NORMAL, LIGHT);
	float wrap = LIGHT_IS_DIRECTIONAL ? .026 + .23*smoothstep(-.28, .96, cosine) : max(0., cosine)/PI;
	float glaze_light = max(0., dot(NORMAL, normalize(LIGHT+VIEW)));
	float glint = pow(glaze_light, 34.)*(glaze*.18 + wet*.055);
	DIFFUSE_LIGHT += (ALBEDO * wrap + vec3(glint))*LIGHT_COLOR*ATTENUATION;
}

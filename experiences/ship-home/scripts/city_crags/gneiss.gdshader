// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// All sectors and their replacement panels share one island-space field.
uniform sampler2D granite : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D fault : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;

varying vec3 position_local;
varying vec3 normal_local;
varying float nearby;

void vertex() {
	position_local = VERTEX;
	normal_local = NORMAL;
	nearby = 1.0 - smoothstep(12.0, 64.0, length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
}

void fragment() {
	vec3 p = position_local;
	vec3 n = normalize(normal_local);
	vec3 weight = n*n;
	weight *= weight;
	weight /= max(0.001, dot(weight, vec3(1.0)));

	// A slow change of dip and a second, oblique weathering direction
	// interrupt the bedding. No repeating height threshold or dark contour.
	vec2 slope = p.xz + p.y * vec2(0.48, -0.64);
	vec3 body = texture(ripples, slope * 0.019 + vec2(0.32, 0.67)).rgb;
	float dip = p.y + dot(p.xz, vec2(0.128, -0.173)) + 3.7*(body.r-0.5);
	vec2 lens = vec2(dot(p.xz, vec2(0.034, 0.027)), dip*0.106);
	vec3 bed = texture(ripples, lens + 0.085*body.gb).rgb;
	vec2 cut = p.xz - p.y * vec2(0.81, 0.57);
	vec3 stain = texture(ripples, cut * 0.113 + body.rg * 0.16).rgb;
	vec3 q = p*0.135 + (body-0.5)*0.22;
	vec3 grain = texture(granite, q.zy).rgb*weight.x
			+ texture(granite, q.xz).rgb*weight.y
			+ texture(granite, q.xy).rgb*weight.z;
	float wet = 1.0 - smoothstep(-0.97,-0.43,p.y + 0.16*(stain.g-0.5));
	float exposed = smoothstep(0.38,0.72,body.g + 0.21*(stain.r-0.5));
	float quartz = exposed*smoothstep(0.49,0.74,bed.b + 0.17*(stain.g-0.5));
	float clay = smoothstep(0.32,0.74,body.b + 0.28*(bed.g-0.5));
	vec3 stone = COLOR.rgb * (vec3(0.69) + 1.02*grain);
	stone *= mix(vec3(0.89,0.95,1.04), vec3(1.10,1.01,0.92), clay);
	stone *= 0.94 + 0.13*stain.r + 0.15*(bed.r-0.5)*exposed;
	stone = mix(stone, vec3(0.59,0.54,0.44), 0.145*quartz);

	// The mesh carries local shelter, joint moisture and rooting capacity.
	// Vegetation follows broken runoff paths, including sheltered toe rubble.
	float upward = smoothstep(-0.12,0.89,n.y);
	float water = 0.44*UV.y + 0.26*stain.g + 0.20*body.r + 0.17*bed.g;
	float moss = smoothstep(0.53,0.80,water+0.19*upward) * COLOR.a;
	moss *= smoothstep(-0.24,0.22,n.y+0.29*UV.y) * (1.0-wet);
	vec3 leaf = mix(vec3(0.048,0.103,0.049), vec3(0.235,0.315,0.089),
			smoothstep(0.26,0.79,stain.b + 0.22*(grain.g-0.18)));
	float scale = smoothstep(0.63,0.83,stain.r*0.6 + bed.b*0.4) * upward;
	vec3 rock = mix(stone, leaf, moss);
	rock = mix(rock, vec3(0.45,0.47,0.24), 0.32*scale);
	rock *= (0.24+0.76*UV.x)*(1.0-0.33*wet);

	if (nearby > 0.01) {
		vec2 plane = vec2(slope.x, cut.y) * 0.196 + 0.035*body.rb;
		vec2 relief = texture(fault, plane).rg * 2.0 - 1.0;
		vec3 rough = vec3(relief.x,0.48*relief.x-0.57*relief.y,-relief.y);
		n = normalize(n + (rough-n*dot(rough,n))*nearby*0.38);
		float grit = texture(ripples, cut*1.78).r;
		rock *= 1.0+0.105*(grit-0.5)*nearby;
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*n);
	ALBEDO = rock;
	ROUGHNESS = mix(0.86+0.11*moss,0.42,wet);
	SPECULAR = 0.21+0.16*wet;
}

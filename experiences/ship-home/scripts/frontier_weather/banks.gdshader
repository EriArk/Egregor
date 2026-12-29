// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Shared sky noise, with no framebuffer or depth sample.
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform vec4 air; // normalised wind xz, distance travelled and time
uniform vec4 veil : source_color;
uniform float reach;
uniform bool dry;
varying vec2 curl;
varying float density;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float phase = fract(seed.x + air.z * (dry ? .125 : .0625));
	float flank = sin(phase * PI);
	vec2 slide = (phase - .5) * 10. * air.xy;
	vec3 center = vec3(slide.x, (seed.a - .5) * (phase - .5) * 10., slide.y);
	vec3 eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz - center;
	float range = length(eye);
	float fade = smoothstep(3.6, 6.6, range) * (1. - smoothstep(reach*.68, reach, range));
	fade *= smoothstep(2.2, 4.5, abs(dot(eye, INV_VIEW_MATRIX[2].xyz)));
	density = step(.01, seed.a) * fade * flank * (.67 + seed.y*.33);
	// Keep each bank upright. Seen along the wind, its broad side narrows.
	vec2 side = normalize(INV_VIEW_MATRIX[0].xz + vec2(.00001, 0.));
	float skew = dot(air.xy, side);
	float span = (6.8 + seed.z * 4.1) * (.62 + .38*abs(skew));
	float height = (1.08 + seed.y*1.56) * (.67 + .33*flank);
	if (dry) height *= .81;
	float across = VERTEX.x * span + skew * VERTEX.y * .78;
	vec3 offset = vec3(across*side.x, (VERTEX.y+.47)*height, across*side.y);
	offset.y += across * skew * (seed.a - .5);
	VERTEX = center + offset * step(.001, density);
	curl = vec2(seed.z + .33*UV.x - skew*phase*.17, seed.x + .24*UV.y + .19*phase);
}

void fragment() {
	vec2 p = 2.*UV - 1.;
	float n = texture(eddies, curl).r;
	float plume = texture(eddies, curl*2.37 + vec2(.15, .43)).r;
	p.y += (n-.5)*.75;
	float shape = max(0., 1. - dot(p,p));
	float edge = 1. - smoothstep(.76, 1., abs(UV.y*2.-1.));
	ALBEDO = veil.rgb;
	ALPHA = density * veil.a * shape * edge * smoothstep(.19, .71, .7*n + .3*plume);
}

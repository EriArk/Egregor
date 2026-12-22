// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	vec3 n = normalize(NORMAL);
	float grazing = pow(1. - abs(dot(n, VIEW)), 2.6);
	vec3 r = reflect(-VIEW, n);
	float sheen = smoothstep(.83, .97, sin(6. * r.y + 2. * r.x));
	ALBEDO = mix(vec3(.07,.36,.52),vec3(.65,.93,1.),grazing + .26*sheen);
	ALPHA = .17 + .34*grazing + .07*sheen;
}

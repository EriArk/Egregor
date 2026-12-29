// SPDX-License-Identifier: GPL-3.0-or-later
// Depth tested, narrow glow around the central lamp. No screen texture.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec2 fire;
void vertex() {
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	POSITION = PROJECTION_MATRIX*vec4(centre+vec3(VERTEX.xy*3.11,.0),1.);
}
void fragment() {
	vec2 q = UV*2.-1.;
	float r2 = dot(q,q);
	float streak = pow(abs(sin(atan(q.y,q.x)*8.+fire.x)),18.);
	float dim = (.271+.271*fire.y)*exp2(-9.*r2)+.066*streak*exp2(-5.*r2);
	ALBEDO = vec3(1.,.597,.174);
	ALPHA = dim*(1.-smoothstep(.69,1.,r2));
}

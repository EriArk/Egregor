// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform float age;
uniform vec2 wind;
uniform float night;
varying vec3 column;
varying float rise;

void vertex() {
	float h = VERTEX.y + .5;
	float phase = INSTANCE_CUSTOM.x*TAU;
	rise = age*(.21+.074*INSTANCE_CUSTOM.y)+phase;
	column = vec3(VERTEX.x,h,VERTEX.z);
	float curl = h*13. - rise*TAU;
	float radius = .25 + 1.14*h + (.063 + .21*h)*cos(curl + VERTEX.x);
	VERTEX.xz *= radius * (.84+.37*INSTANCE_CUSTOM.w);
	VERTEX.xz += h*wind*(.44+1.31*h) + .34*h*vec2(sin(curl*.59),cos(curl*.67));
	VERTEX.y = h*(3.73+INSTANCE_CUSTOM.z*4.22);
}

void fragment() {
	float h = column.y;
	// Damp the sides smoothly even at the close, grazing views.
	float facing = clamp(dot(NORMAL,VIEW),0.,1.);
	vec2 p = vec2(column.x + .64*column.z,h*5.8 - 2.72*rise);
	float billow = texture(eddies, .22*p).r;
	float detail = texture(eddies, .57*p + .20*billow + .038*rise).r;
	float veil = smoothstep(.28,.69,.65*billow + .35*detail);
	float thickness = smoothstep(.06,1.,facing)*facing;
	float density = smoothstep(.012,.091,h)*(1.-smoothstep(.18,.83+.16*detail,h));
	float heat = 1.-smoothstep(0.,.36,h);
	vec3 cool = mix(vec3(.91,.84,.79),vec3(.36,.51,.75),night);
	ALBEDO = mix(cool,vec3(1.4,.34,.12),heat);
	ALPHA = (.028+.57*veil)*density*thickness;
}

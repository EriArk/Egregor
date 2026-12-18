// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D lcd : hint_screen_texture, filter_nearest, repeat_disable;

void fragment() {
 vec2 edge = abs(UV - 0.5) * vec2(908.,494.) - vec2(431.,224.);
 float d = length(max(edge,vec2(0.))) + min(max(edge.x,edge.y),0.) - 23.;
 if (d > 0.) discard;
 vec3 rgb = textureLod(lcd,SCREEN_UV,0.).rgb;
 float light = dot(rgb,vec3(.27,.61,.12));
 float ink = smoothstep(.08,.71,light)*.70 + smoothstep(.12,.26,light)*.30;
 float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))));
 vec3 paper = vec3(.925,.929,.858) - .12*smoothstep(-9.,0.,d);
 COLOR = vec4(mix(paper,vec3(.078,.138,.126),ink) + (grain-.5)*.032,1.);
}

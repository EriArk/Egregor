// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_schlick_ggx;

// One material shared by the three races and their lips. Local -Y always
// points downstream, including on the flat sections just before a drop.
varying vec2 flow;
void vertex() {
 flow = vec2(VERTEX.x, -VERTEX.y * length(MODEL_MATRIX[1].xyz));
}
void fragment() {
 float t = flow.y - TIME * 1.37;
 float bend = sin(t * 2.8 + flow.x * 9.2) * 0.84;
 float waves = sin(flow.x * 43.0 + bend) * 0.43 + sin(t * 6.7 + flow.x * 5.1) * 0.31
  + sin(t * 15.0 + bend + flow.x * 27.6) * 0.26;
 float foam = smoothstep(0.58,0.98,waves) + smoothstep(0.4,0.5,abs(flow.x))*0.42;
 ALBEDO = mix(vec3(0.029,0.36,0.41),vec3(0.72,1.0,0.91),min(foam,1.0));
 ROUGHNESS = 0.23;
}

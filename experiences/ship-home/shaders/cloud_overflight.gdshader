// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;
#include "res://shaders/coast_light.gdshaderinc"
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
#include "res://shaders/coast_volume.gdshaderinc"
#include "res://shaders/cloud_sky.gdshaderinc"
uniform float field_time;
uniform float local_air;
varying vec3 direction;
void vertex(){
 direction=VERTEX-inverse(MODELVIEW_MATRIX)[3].xyz;
}
void fragment(){
 vec3 ray=normalize(direction);
 vec4 fog_bank=cloud_layer(ray,max(0.,dot(ray,vault_light)),field_time);
 ALBEDO=fog_bank.rgb;
 ALPHA=fog_bank.a*local_air;
}

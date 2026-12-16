// SPDX-License-Identifier: GPL-3.0-or-later
shader_type sky;
#include "res://shaders/field_fibres.gdshaderinc"
void sky(){
 vec3 d=normalize(EYEDIR);
 COLOR=vec3(.0012,.0021,.0041)+field_stars(d)*vec3(.025,.032,.046);
}

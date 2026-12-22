// SPDX-License-Identifier: GPL-3.0-or-later
shader_type sky;
void sky(){
 // Keep the cartographic void empty. Every visible marker can be selected.
 vec3 d=normalize(EYEDIR);
 COLOR=vec3(.0016,.0031,.006)+vec3(.001,.002,.004)*max(0.,1.-abs(d.y));
}

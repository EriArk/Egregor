// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
#include "res://shaders/wayfarer_engine_environment.gdshaderinc"
render_mode diffuse_burley, specular_schlick_ggx;
uniform bool exterior = false;
varying vec3 room;
varying vec3 tint;

void vertex() {
    room=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(0.,-2.65,.55);
    tint=pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
}

void fragment() {
    vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    float line=(ray.y-.67)*16.;
    float cove=(ray.z-.58)*17.;
    float band=1./(1.+line*line+ray.x*ray.x*7.);
    float rim=1./(1.+cove*cove+ray.y*ray.y*3.);
    ALBEDO=tint*.49;
    ROUGHNESS=.181;
    METALLIC=.34;
    SPECULAR=.45;
    EMISSION=tint*(.58+edge)+vec3(.26,.54,.77)*band+vec3(.31,.176,.082)*rim;
    if (!exterior) EMISSION+=bay_reflection(room,ray,1.87)*(.097+.23*edge);
    bool pressure = tint.g>tint.b;
    ALPHA=clamp((pressure ? .127 : .73)+edge*.21+band*.083,.0,.97);
}

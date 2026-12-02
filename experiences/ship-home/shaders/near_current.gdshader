// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled;
uniform vec4 tint : source_color=vec4(.25,.63,.73,1.0);
varying float visibility;
void vertex(){
 float metres=length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz);
 visibility=smoothstep(12.0,55.0,metres)*(1.0-smoothstep(570.0,1150.0,metres));
}
void fragment(){
 float strand=exp(-abs(UV.y-.5)*12.0);
 ALBEDO=tint.rgb;
 ALPHA=.27*visibility*sin(PI*UV.x)*strand;
}

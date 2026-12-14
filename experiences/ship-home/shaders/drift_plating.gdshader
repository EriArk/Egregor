// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform vec3 paint:source_color;
varying vec3 point;
varying vec3 normal_local;
void vertex(){
 point=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 normal_local=abs(NORMAL);
}
void fragment(){
 vec2 uv=normal_local.y>.7?point.xz:(normal_local.z>.7?point.xy:point.zy);
 float grain_a=texture(grain,uv*.144).r;
 float grain_b=texture(grain,uv*.67+grain_a*.21).r;
 vec2 cell=abs(fract(uv*vec2(.38,.72)+.5)-.5);
 float score=max(cell.x,cell.y);
 float scale=1.-smoothstep(.04,.25,length(fwidth(uv)));
 float panel=1.-.68*scale*smoothstep(.47,.497,score);
 float edge=scale*smoothstep(.43,.478,score)*smoothstep(.3,.74,grain_b);
 float age=smoothstep(.56,.82,grain_a*.73+grain_b*.27);
 vec3 surface=mix(paint,vec3(.20,.065,.022),age*.76);
 float key=.28+.8*max(0.,dot(normalize(NORMAL),normalize(vec3(-.6,.71,.27))));
 float glint=pow(1.-abs(dot(normalize(NORMAL),VIEW)),3.);
 ALBEDO=(surface*(.28+.66*grain_a+.27*grain_b)+.046*edge)*key*panel+vec3(.04,.085,.13)*glint+.003;
}

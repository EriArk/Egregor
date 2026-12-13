// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float shade_scale=0.;
varying vec3 stone_pos;
varying float proximity;
varying vec3 face;
void vertex(){ stone_pos=VERTEX;face=NORMAL;
 proximity=1.-smoothstep(65.,225.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz)); }
void fragment(){
 vec3 n=normalize(face);
 vec2 p=stone_pos.xz;
 float slope=1.0-smoothstep(0.53,0.91,n.y);
 float bed=texture(eddies,p*.021+stone_pos.y*.007).r;
 float grain=texture(eddies,p*.13+stone_pos.y*.04).r;
 float turf=smoothstep(.003,.055,COLOR.g-COLOR.r)*(1.-slope);
 vec3 pigment=mix(COLOR.rgb,COLOR.rgb*mix(vec3(.29,.65,.68),vec3(.74,.99,.69),smoothstep(.22,.79,bed)),turf);
 float facing=dot(n,vec3(-.47,.77,-.42));
 vec3 light=mix(vec3(.31,.43,.66),vec3(1.12,1.01,.86),smoothstep(.05,.95,facing));
 vec3 rock=pigment*light*(.49+.53*bed+.28*grain);
 float ledge=sin(stone_pos.y*2.3+bed*8.);
 rock*=1.+.115*slope*ledge;
 if(proximity>.0){
  float detail=texture(eddies,p*vec2(.85,1.65)+grain*.075).r;
  float shade=1.-texture(occlusion,p*shade_scale+.5).r;
  float dapple=smoothstep(.35,.74,detail+.24*(grain-.45));
  rock*=1.+turf*proximity*(.21*(detail-.5)+.22*(dapple-.5));
  rock*=mix(vec3(1.),vec3(.24,.38,.55),shade*proximity*(1.-.35*dapple));
 }
 ALBEDO=rock;
}

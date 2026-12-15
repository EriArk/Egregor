// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float shade_scale=0.;
uniform vec3 light_filter=vec3(1.);
uniform vec3 key_direction=vec3(-.47,.77,-.42);
uniform vec4 turf_tint : source_color=vec4(.51,.67,.39,1.);
uniform vec4 stone_tint : source_color=vec4(.6,.53,.5,1.);
uniform bool bog=false;
uniform bool scoria=false;
varying vec3 stone_pos;
varying float proximity;
varying vec3 face;
void vertex(){
 stone_pos=VERTEX;face=NORMAL;
 proximity=1.-smoothstep(65.,225.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz));
}
void fragment(){
 vec3 n=normalize(face);
 vec2 p=stone_pos.xz;
 float slope=1.0-smoothstep(0.53,0.91,n.y);
 vec2 rock_uv=p+stone_pos.y*vec2(.37,.92)*slope;
 float bed=texture(eddies,rock_uv*.021).r;
 float grain=texture(eddies,rock_uv*.13).r;
 float flatness=smoothstep(.64,.95,n.y);
 vec3 pigment=mix(COLOR.rgb,mix(stone_tint.rgb,turf_tint.rgb,flatness),bog?.94:.78);
 float facing=dot(n,key_direction);
 vec3 light=mix(vec3(.29,.38,.57),vec3(1.32,1.15,.94),smoothstep(-.09,.83,facing));
 vec3 rock=pigment*light*(.25+.91*bed+.42*grain);
 float ledge=sin(stone_pos.y*2.3+bed*8.);
 rock*=1.+.18*slope*ledge;
 vec3 glint=vec3(0.);
 if(proximity>.0){
  float detail=texture(eddies,rock_uv*vec2(.85,1.65)+grain*.075).r;
  float shade=1.-texture(occlusion,p*shade_scale+.5).r;
  float dapple=smoothstep(.31,.8,detail+.24*(grain-.45));
  rock*=1.+proximity*(bog?.34:1.)*(.31*(detail-.5)+.36*(dapple-.5));
  if(bog){
   // Shallow standing water follows the low, level patches on each shelf.
   // Only the water sheen moves. The boundaries and the foot surface stay put.
   float basin=bed*.75+grain*.19+detail*.06;
   float lane=smoothstep(12.,20.,length(p-vec2(-30.,48.)));
   float shoal=lane*smoothstep(.89,.993,n.y)*proximity;
   float wet=shoal*(1.-smoothstep(.465,.49,basin));
   float rim=shoal*(1.-smoothstep(.003,.026,abs(basin-.48)));
   float rip=texture(eddies,p*vec2(.42,1.86)+TIME*vec2(.019,.04)).r;
   float reflectivity=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
   vec3 pool=mix(vec3(.009,.032,.045),vec3(.11,.29,.32),reflectivity*(.45+rip));
   rock=mix(rock,pool,wet)+vec3(.075,.108,.076)*rim;
   rock+=vec3(.033,.041,.014)*smoothstep(.40,.79,grain)*flatness;
   glint=wet*vec3(.09,.32,.32)*smoothstep(.68,.83,rip)*reflectivity;
  }
  if(scoria){
   glint=vec3(.58,.095,.019)*(1.-smoothstep(.001,.016,abs(grain+detail*.15-.51)))*smoothstep(.48,.71,bed)*proximity;
  }
  rock*=mix(vec3(1.),vec3(.17,.29,.40),shade*proximity*(1.-.35*dapple));
 }
 // Keep the painted indirect light in shade. Dynamic shadows only cut
 // the direct part. Emissive seams and wet moss keep their own light.
 vec3 diffuse=rock*light_filter;
 ALBEDO=diffuse*.62;
 EMISSION=diffuse*vec3(.31,.38,.47)+glint;
}
void light(){
 if(LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT+=ALBEDO*ATTENUATION;
}

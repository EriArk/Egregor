shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform bool contact=false;
void fragment(){
 float r=length(UV*2.-1.);
 ALBEDO=vec3(.018,.035,.04);
 float opacity=.46*(1.-smoothstep(.10,1.,r));
 if(contact){
  vec2 feet=(abs(UV-.5)-vec2(.103,.15))*vec2(9.,10.);
  opacity+=.41*exp(-dot(feet,feet));
 }
 ALPHA=min(.83,opacity);
}

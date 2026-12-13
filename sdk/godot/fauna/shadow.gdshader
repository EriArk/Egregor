shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment(){
 float r=length(UV*2.-1.);
 ALBEDO=vec3(.018,.035,.04);
 ALPHA=.31*(1.-smoothstep(.10,1.,r));
}

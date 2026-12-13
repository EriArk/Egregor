shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 pigment : source_color;
uniform vec3 glow : source_color;
uniform float phase;
uniform float bands;
uniform bool flecks;
uniform float crest;
void vertex(){
 // Preserve the feet and the baked shape of the head.
 if (UV.x < 1.1) {
  float ridge=smoothstep(.65,1.,UV.y)*(1.-smoothstep(.46,.77,UV.x));
  VERTEX.y+=ridge*crest*.033*(.6+.4*sin(44.*UV.x));
 }
}
void fragment(){
 vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
 NORMAL=n;
 float edge=pow(1.-max(0.,dot(n,VIEW)),3.);
 float tone=dot(COLOR.rgb,vec3(.26,.61,.13));
 float stripe=sin(UV.x*bands*6.283+phase+3.8*UV.y+1.5*sin(6.*UV.y));
 float patch=smoothstep(.52,.76,stripe)*smoothstep(.24,.45,UV.y)*(1.-smoothstep(.78,.9,UV.x));
 if(flecks)patch*=smoothstep(.26,.75,sin(35.*UV.y+stripe));
 float pearl=(1.-smoothstep(.0,.03,UV.x))+smoothstep(.66,.9,tone);
 vec3 base=pigment*(.12+tone*.63)+COLOR.rgb*COLOR.rgb*.56;
 base=mix(base,vec3(.78,.72,.58),.55*smoothstep(.72,.97,tone));
 ALBEDO=mix(base,glow,.18*patch);
 ROUGHNESS=.72;
 EMISSION=base*.11+glow*(.16*patch+.13*edge+.05*pearl);
 if(UV.x>1.4){
  float rim=smoothstep(.45,.88,edge);
  ALBEDO=vec3(.008,.016,.025);
  ROUGHNESS=.18;
  EMISSION=glow*(.04+.38*rim+.77*smoothstep(.34,.57,UV.y));
 }
}

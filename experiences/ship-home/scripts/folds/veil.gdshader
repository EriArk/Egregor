// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,shadows_disabled;
uniform sampler2D waves : filter_linear_mipmap,repeat_enable;
uniform float time=0.;
uniform float signal=0.;
uniform float focus=0.;
uniform bool curtain=false;
varying vec3 ink;
varying float gain;
varying float offset;
void vertex(){
 ink=COLOR.rgb;
 gain=UV2.x;
 offset=UV2.y;
 if(curtain){
  VERTEX.y+=sin(UV.x*43.9823+time*.24)*4.7+cos(UV.x*12.5664-time*.13)*8.;
 }
}
void fragment(){
 float t=UV.x;
 float w=UV.y;
 float alpha;
 vec3 light=ink;
 if(curtain){
  float ridge=.28*sin(18.8496*t+time*.14)+.09*cos(56.5487*t-time*.37);
  float h=w-ridge;
  vec2 p=vec2(t*8.+time*.011+h*.04,h*.067+time*.023);
  float ray=texture(waves,p).r;
  float fine=texture(waves,p*vec2(7.,1.24)).r;
  float trail=smoothstep(-.52,-.36,h)*(1.-smoothstep(-.41,.67,h));
  float veil=smoothstep(.28,.79,.73*ray+.27*fine);
  float caustic=1.-smoothstep(.007,.11,abs(h+.41-.1*ray));
  alpha=(trail*(.18+.82*veil)+caustic*veil*.61)*(.135+.24*signal+.47*focus);
  light=mix(ink,vec3(.12,.86,.74),smoothstep(-.61,.27,-h)*(.38+.62*focus));
 }else{
  float edge=abs(w);
  vec2 p=vec2(t*2.8-time*.044+offset,w*.27+.17*t+.23*offset);
  float warp=texture(waves,p).r;
  float silk=.5+.5*cos(24.*w+12.*warp+37.*t+offset-time*1.4);
  float flow=pow(.5+.5*cos(18.85*t+offset-time*1.73),3.);
  float middle=pow(max(.0,1.-edge),2.6);
  alpha=(middle*(.44+.36*flow+.28*warp)+.31*silk*warp*(1.-edge*edge))*gain;
  alpha*=gain<0.?-smoothstep(.0,.68,focus):1.+.14*signal+.13*focus;
  light=mix(light,light.gbr,.59*focus)+vec3(.18,.16,.12)*flow;
 }
 ALBEDO=OUTPUT_IS_SRGB?sqrt(max(vec3(0.),light)):light;
 ALPHA=clamp(alpha,0.,1.);
}

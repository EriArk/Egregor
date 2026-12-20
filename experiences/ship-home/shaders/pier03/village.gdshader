// SPDX-License-Identifier: GPL-3.0-or-later
// The lantern glass, turned copper, painted joinery, seedling canopies
// and kiln-fired roof are cut from the same palette as the quayside.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D wood : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float daylight=1.;
uniform bool apron=false;
varying vec3 local;
varying vec3 paint;
varying flat int kind;
void vertex(){
 paint=pow(COLOR.rgb,vec3(2.2));
 kind=int(round(UV2.x));
 local=VERTEX;
}
void fragment(){
 vec3 n=normalize(NORMAL);
 if(!FRONT_FACING){n=-n;}
 vec3 g=texture(wood,UV).rgb;
 float grain=(g.g-.5);
 float fine=g.b-.5;
 float glaze=clamp(.5+.25*grain+.44*fine,.1,.9);
 float rough=.68;
 float metal=0.;
 float shadow=apron?1.:mix(.62,1.,smoothstep(-.12,.52,local.y));
 vec3 c=paint;
 vec3 radiance=vec3(0.);
 if(kind==0){
  c*=1.0+.73*grain+.28*fine;
  rough=.58+.19*grain;
 }else if(kind==1){
  c*=.94+.25*glaze;
  metal=.67;
  rough=.29+.11*fine;
 }else if(kind==2){
  c*=.98+.24*grain+.078*fine;
  rough=.42+.09*grain;
  metal=.13;
 }else if(kind==3){
  c*=1.+.18*fine;
  rough=.81;
 }else if(kind==4){
  c*=.47;
  radiance=paint*vec3(1.,.91,.71)*(1.85-.63*daylight);
  rough=.26;
 }else if(kind==5){
  c*=1.04+.32*fine;
  radiance=c*vec3(.13,.14,.07)*daylight;
  rough=.72;
 }else if(kind==6){
  // Frosted nursery glass catches a broken streak of cobalt and a trace
  // of the plant trays below the sill. At dusk a diffuse amber glow shows.
  vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
  float edge=pow(1.-abs(dot(n,VIEW)),3.);
  float gloss=smoothstep(-.17,.23,ray.y+grain*.09);
  float trans=.57+.43*smoothstep(.42,1.42,local.y);
  c=mix(vec3(.17,.079,.018),paint*(.37+.54*gloss),daylight)*trans;
  vec3 sky=mix(vec3(.08,.154,.10),vec3(.48,.77,.93),gloss);
  float band=1.-smoothstep(.004,.021,abs(fract(1.28*ray.x+.67*ray.y+.048*grain)-.46));
  radiance=mix(vec3(.63,.32,.098)*(.75+.34*g.g),sky*(.155+.31*edge+band*.27),daylight)*trans;
  metal=.29;
  rough=.21+.07*fine;
 }else if(kind==7){
  c*=.97+.22*grain+.31*fine;
 }else{
  rough=.46+.16*g.r;
  c*=1.01+.26*grain+.32*fine;
 }
 NORMAL=n;
 ALBEDO=c*shadow;
 EMISSION=radiance+c*.021;
 METALLIC=metal;
 SPECULAR=.39;
 ROUGHNESS=clamp(rough,.13,1.);
}

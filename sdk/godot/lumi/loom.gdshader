// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
instance uniform float pulse : instance_index(0) = 1.0;

float fleck(vec2 xy) {
 vec3 h=fract(vec3(xy.xyx)*vec3(.1031,.11369,.13787));
 h+=dot(h,h.yzx+19.19);
 return fract((h.x+h.y)*h.z)-.5;
}

void fragment(){
 vec3 n=NORMAL;
 if(!FRONT_FACING)n=-n;
 float nv=clamp(dot(n,VIEW),0.,1.);
 float rim=pow(1.-nv,2.6);
 float m=UV2.y;
 int weave=int(COLOR.a*8.+.5);
 vec3 dye=COLOR.rgb*COLOR.rgb;
 float width=max(length(dFdx(UV)),length(dFdy(UV)));
 float fine=1.-smoothstep(.001,.0028,width);
 float grain=fleck(floor(UV*650.))*fine;
 float staple=1.;
 if(weave==1||weave==3){
  vec2 bias=vec2(UV.x+UV.y,UV.x-UV.y);
  staple+=.22*grain+.07*(cos(1470.*bias.x)+cos(1686.*bias.y))*fine;
  if(weave==3){
   vec2 stitch=abs(fract(bias*vec2(26.,34.))-.5);
   float warp=smoothstep(.33,.47,max(stitch.x,stitch.y));
   float knot=1.-smoothstep(.043,.115,length(stitch));
   staple+=(.18*warp+.27*knot-.093)*(1.-smoothstep(.003,.013,width));
  }
 } else if(weave==2||weave==6){
  staple+=.205*grain;
  if(weave==6)staple+=.18*cos(1260.*UV.x+566.*UV.y)*fine;
 } else if(weave==4||weave==5){
  float silk=sin(456.*UV.x-155.*UV.y+sin(212.*UV.x)+sin(233.*UV.y));
  staple+=.10*grain+.035*silk*(1.-smoothstep(.005,.011,width));
 }
 dye*=staple;
 // Reinforced leather carries a local UV frame: work a running stitch
 // along all four curved edges, and fade it before it can shimmer.
 if(weave==7){
  vec2 border=.5-abs(UV-.5);
  float inset=min(border.x,border.y);
  float run=border.x<border.y?UV.y:UV.x;
  float thread=(1.-smoothstep(.009,.021,abs(inset-.074)))
   *smoothstep(.085,.245,abs(fract(run*9.)-.5))*(1.-smoothstep(.027,.077,width));
  dye*=.68+.32*smoothstep(.0,.059,inset);
  dye=mix(dye,vec3(.79,.454,.212),thread*.94);
 }
 float gloss=(weave==4||weave==2||weave==5||weave==7) ? .47 : .78;
 if(weave==8)gloss=.183;
 ALBEDO=dye;
 METALLIC=.64*m;
 ROUGHNESS=mix(gloss,.265,m)+.063*grain;
 SPECULAR=.32;
 vec3 sky=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,n),0.)).xyz;
 float key=smoothstep(.03,.73,sky.y);
 float foil=m*(.08+.34*key+.23*smoothstep(.92,.99,sky.y)+.36*rim);
 float edge=weave==5?.62:weave==4?.43:.14;
 EMISSION=dye*(.047+edge*rim+foil+UV2.x*pulse);
 if(weave==8){
  EMISSION+=dye*(rim*.83+.39*smoothstep(.075,.62,sky.y));
  EMISSION+=vec3(.46,.37,.292)*(smoothstep(.74,.89,sky.y)+.76*rim);
 }
 if(OUTPUT_IS_SRGB){
  ALBEDO=sqrt(max(ALBEDO,vec3(0.)));
  EMISSION=.73*sqrt(max(EMISSION,vec3(0.)));
 }
}

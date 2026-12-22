// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform sampler2D eddies: repeat_enable, filter_linear_mipmap;
uniform vec3 light_filter=vec3(1.);
uniform int stone=0;
varying vec3 p;
void vertex(){
 // All vertices on a seam use the same displacement, including adjacent LODs.
 vec2 base=MODEL_MATRIX[3].xz;
 float shift=sin(dot(base,vec2(.14,.53)));
 float h=max(0.,VERTEX.y);
 VERTEX.xz+=vec2(shift,cos(base.x))*(stone==0 ? .087 : .13)*h;
 VERTEX.y*=.93+.116*shift;
 p=VERTEX;
}
void fragment(){
 float h=clamp(UV.y,0.,1.);
 float foot=smoothstep(-.07,.27,h);
 float detail=1.-smoothstep(48.,160.,length(VERTEX));
 float across=p.x+.59*p.z;
 float split=texture(eddies,vec2(across,p.y)*vec2(.87,.42)).r-.5;
 float variation=COLOR.r;
 vec3 shine=vec3(0.);
 vec3 body;
 if(stone==1){
  // Internal reflection behind the outer face. Opaque, also on handhelds.
  float rim=1.-smoothstep(.003,.046,min(UV.x,1.-UV.x));
  float fresnel=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
  float bevel=length(vec2(.55*(UV.x-.5),1.-h));
  float angle=across+dot(VIEW.xz,vec2(.16,.22));
  float ice=texture(eddies,vec2(angle,p.y+angle*.52)*vec2(.66,2.1)).r;
  float fracture=smoothstep(.58,.79,ice)*smoothstep(.12,.7,h);
  body=mix(vec3(.039,.023,.116),vec3(.12,.127,.48),smoothstep(-.04,.47,h+split*.16));
  body=mix(body,vec3(.081,.58,.77),smoothstep(.37,.86,h+split*.19+.31*(variation-.82)));
  body*=.28+.89*variation*variation;
  shine=vec3(.21,.77,.91)*(.19*fracture+.45*rim*detail+.67*fresnel)*(.24+.76*h);
  shine+=vec3(.46,.96,1.12)*(1.-smoothstep(.015,.36,bevel+split*.19));
  shine+=vec3(.33,.19,.86)*smoothstep(.65,.97,ice)*detail;
 }else{
  float strata=p.y+.11*across+.05*split+.025*sin(p.z*14.);
  float vein=texture(eddies,vec2(across*.57,strata*2.21)).r;
  float fissure=abs(fract(strata*7.3+.4*vein)-.5);
  float seam=(1.-smoothstep(.004,.067,fissure))*detail;
  if(stone==0){
   vec3 clay=mix(vec3(.29,.084,.052),vec3(.72,.325,.139),smoothstep(.14,.81,vein+.11*h));
   body=mix(clay,vec3(.97,.62,.32),smoothstep(.81,.91,strata));
   body*=.84+.31*vein-.25*seam+.24*split;
  }else{
   body=mix(vec3(.041,.021,.048),vec3(.21,.158,.21),vein);
   float hot=abs(h-.74+split*.073);
   shine=vec3(1.77,.32,.037)*(1.-smoothstep(.002,.027,hot)+.24*seam);
  }
  body*=variation;
 }
 body*=.50+.50*foot;
 if(OUTPUT_IS_SRGB)body=sqrt(body);
 ALBEDO=body;
 EMISSION=body*light_filter*vec3(.27,.36,.46)+shine;
}
void light(){
 float facing=dot(NORMAL,LIGHT);
 float wrap=LIGHT_IS_DIRECTIONAL ? .032+.238*smoothstep(-.41,.95,facing) : max(facing,.0)/PI;
 DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*wrap;
}

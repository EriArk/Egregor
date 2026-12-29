// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled;
// Three finishes on one surface. UV.x selects a luminous inlay, UV.y
// blends porcelain and metal, with 2 reserved for an optical coating.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 accent=vec3(.15,.73,.94);
uniform float power=0.;
uniform vec3 mounts=vec3(0.);
varying vec3 finish;
varying vec3 at;
varying vec3 plane;

void vertex(){
 finish=COLOR.rgb;
 at=VERTEX;
 plane=NORMAL;
}

vec3 silvering(vec2 disc,vec3 ray,float rim){
 // Reflected horizon and a second band behind the convex glass.
 float r=dot(disc,disc);
 float arc=ray.y+.61*disc.y-.24*disc.x+.21*r;
 float sky=smoothstep(-.31,.12,arc);
 float edge=1.-smoothstep(.0,.063,abs(arc-.12));
 float line=1.-smoothstep(.0,.033,abs(arc+.18));
 float ice=1.-smoothstep(.12,.51,abs(arc-.2));
 float sweep=pow(.5+.5*cos(8.*disc.x+4.*disc.y+ray.x*2.1),4.);
 vec3 glaze=mix(vec3(.009,.025,.076),vec3(.19,.53,.74),sky);
 glaze+=vec3(.21,.51,.63)*(edge+.55*line+.28*sweep);
 glaze+=accent*(.26*ice+.09*sweep+.07*power);
 glaze=mix(glaze,vec3(.019,.04,.093),smoothstep(.54,.96,r)*.71);
 return glaze+vec3(.56,.76,.9)*rim;
}

float contact(vec2 surface){
 // Local occlusion and a soft cast from the three real instrument feet.
 vec2 arm=vec2(abs(surface.x)-mounts.x,surface.y-mounts.y);
 arm.x*=sign(surface.x);
 vec2 end=vec2(surface.x,surface.y-mounts.z);
 vec2 d=dot(arm,arm)<dot(end,end)?arm:end;
 float foot=smoothstep(.52,1.58,dot(d,d));
 vec2 pen=vec2(.71*(d.x-.61)+.56*(d.y-.47),.79*d.y-.61*d.x);
 pen.x*=.58;
 float cast=smoothstep(.12,.87,dot(pen,pen));
 return (.18+.82*foot)*(.61+.39*cast);
}

void fragment(){
 float polished=clamp(UV.y,0.,1.);
 float lit=UV.x;
 vec3 v=normalize(NORMAL);
 vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,v);
 float edge=1.-clamp(abs(dot(v,VIEW)),0.,1.);
 float rim=edge*edge*edge;
 vec3 base;
 if(UV.y>1.5){
  base=silvering(at.xy,ray,rim);
 }else{
  vec3 n=normalize(plane);
  float patina=texture(grain,(at.xz+at.y*vec2(.4,.73))*vec2(.5,.12)).r;
  float day=clamp(.37+.67*dot(n,vec3(-.48,.75,-.45)),.0,1.);
  float sky=smoothstep(-.08,.56,ray.y+.16*ray.x);
  float glint=1.-smoothstep(.0,.11,abs(ray.y-.32+.24*ray.z));
  float line=1.-smoothstep(.0,.036,abs(ray.y+.18-.13*ray.x));
  vec3 light=mix(vec3(.12,.186,.33),vec3(.94,.98,.98),day);
  light*=.83+.32*patina;
  vec3 ceramic=finish*light;
  vec3 gloss=mix(vec3(.027,.049,.096),vec3(.39,.48,.64),sky);
  gloss+=accent*(.12+.23*power)*(1.-sky);
  vec3 metal=finish*(.13+.71*light+gloss+vec3(.76,.7,.62)*glint);
  metal+=.105*line*mix(finish,vec3(1.),.44);
  base=mix(ceramic,metal,polished)+rim*mix(vec3(.012,.029,.053),gloss*.34,polished);
  base+=.012*power*accent*(.48+.52*patina);
  if(mounts.x>0. && abs(at.y)<.026)base*=contact(at.xz);
  base=mix(base,finish*(1.12+.42*power)+.085*accent,clamp(lit,0.,1.));
 }
 ALBEDO=OUTPUT_IS_SRGB?sqrt(max(vec3(0.),base)):base;
}

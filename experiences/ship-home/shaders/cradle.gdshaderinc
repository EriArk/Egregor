// SPDX-License-Identifier: GPL-3.0-or-later
// Apparent coordinates in the tangent plane of the Source. The arms rise
// around the poles, then fold back into the field as they do in the atlas.
vec3 cradle(vec3 ray,vec3 source,float t,float seed,float size,bool simple){
 float front=dot(ray,source);
 if(front<.64)return vec3(0.);
 vec3 right=normalize(vec3(-source.z,0.,source.x));
 vec2 p=vec2(dot(ray,right),dot(ray,cross(right,source)))/size;
 float r=length(p);
 vec2 grain=vec2(textureLod(eddies,p*.64+vec2(seed,t*.001),2.1).r,
                 textureLod(eddies,p.yx*1.14+vec2(-t*.003,.7),1.9).r)-.5;
 float silk=textureLod(eddies,3.4*p+grain*.20+vec2(0.,-.008*t),.4).r;
 float bend=.18*sin(seed+1.7);
 vec2 q=vec2(p.x+p.y*bend,p.y-p.x*bend);
 float sway=sin(q.y*14.+seed+.108*t);
 q.x+=.072*q.y*sway;
 q+=grain*(.006+r*.022);
 float h=abs(q.y);
 float x=abs(q.x);
 float angle=atan(q.y,q.x+.000001);
 float lace=sin(angle*4.+r*55.-t*.16+3.*grain.x);
 float radius=r*(1.+.025*lace+.058*grain.y);
 vec3 amber=vec3(1.,.39,.086);
 vec3 pearl=vec3(1.,.91,.76);
 // A luminous, translucent heart with threads visible under the surface.
 float envelope=1.-smoothstep(.056,.081,radius);
 float shine=exp(-19.*r);
 float lobe=.5+.5*sin(angle*3.-radius*127.+t*.27+grain.x*4.);
 vec3 glow=amber*(.26*exp(-8.5*r)+.37*shine);
 glow+=mix(vec3(.99,.32,.105),pearl,.10+.68*silk)*envelope*(.35+.52*lobe);
 glow+=pearl*(2.5*exp(-1300.*radius*radius)+.8*exp(-abs(radius-.067)*300.)*(.6+lace*.33));
 // Open strands through the equator. No opaque disk or dark central mask.
 float mid=abs(q.y+.037*sin(13.*q.x+.06*t)*sin(7.*q.x)+grain.y*r*.09);
 glow+=mix(pearl,amber,smoothstep(.008,.19,r))*exp(-x*5.7)*
       (exp(-mid*206.)*1.0+.24*exp(-mid*31.))*(.48+silk);
 // Spiral filigree winds across the face and leaves the heart at both poles.
 float weave=angle*4.-75.*radius+.175*t+1.2*grain.y;
 float whorl=pow(.5+.5*cos(weave),9.);
 glow+=mix(vec3(.24,.65,1.),pearl,silk)*whorl*.48*(1.-smoothstep(.066,.103,r));
 float up=abs(q.x+.009*sin(27.*q.y-.17*t));
 glow+=mix(pearl,amber,.63)*exp(-up/(.006+.024*h)-h*6.)*(.75+silk);
 // Offset the two halves independently to avoid a reflected pattern.
 float side=sin(seed+1.8+2.9*q.x+4.6*q.y);
 float light=sin(11.*q.x-6.*q.y+t*.08+2.*grain.x);
 // Bundles fan outward at different inclinations. A slow travelling
 // crest makes their motion readable against the stationary stars.
 float twist=sin(h*17.-t*.11+grain.x*1.2);
 float flute=abs(q.x+.033*sin(q.y*12.+t*.075)+.009*twist);
 float strand=abs(flute-h*(.11+.22*h+.047*twist));
 float plume=exp(-h*4.8)*(1.-smoothstep(.29,.59,h));
 glow+=mix(amber,vec3(.75,.37,.96),smoothstep(.09,.38,h))*plume*
       (.84*exp(-strand*320.)+.27*exp(-strand*65.)+.36*exp(-abs(strand-.013)*418.))*(.42+silk);
 vec3 stream=vec3(0.);
 for(int i=0;i<4;i++){
  if(simple && i==1)continue;
  float k=float(i);
  float span=.11+.066*k+.018*side+.013*sin(seed+2.7*k+t*.055);
  float altitude=.182+.090*k+.028*sin(5.*q.x+k*2.33+.06*t);
  // Fold smoothly through the equatorial plane, without a sharp corner.
  float latitude=sqrt(h*h+.0045)-.067;
  vec2 arch=vec2((x-span)/span,(latitude+.019+(.145+.043*k)*x)/altitude);
  float path=length(arch)-1.+grain.y*.022+.022*sin(19.*x+16.*h+2.4*k+.19*t);
  float dist=abs(path)*span;
  float split=abs(path+.048+.03*light)*span;
  float run=.48+.52*cos(18.*h+9.*x-.48*t+1.61*k+3.*side);
  float wave=exp(-dist*47.)*.089+exp(-dist*411.)*.62+exp(-split*512.)*.21;
  wave+=exp(-abs(path-.032-.028*side)*span*285.)*.102;
  vec3 gleam=mix(vec3(.08,.62,1.),vec3(.64,.14,.91),.5+.5*sin(3.6*k+9.*q.x+side));
  gleam=mix(amber,gleam,smoothstep(.131,.43,r+.029*k));
  gleam=mix(gleam,vec3(1.,.58,.17),.74*smoothstep(.24,.52,r)*smoothstep(.0,.41,q.x));
  stream+=gleam*wave*(.40+1.2*run)*(.44+silk*silk*1.5);
 }
 glow+=stream*smoothstep(.008,.085,h+.08*x);
 return glow*(1.-smoothstep(.68,.78,r))*smoothstep(.64,.83,front);
}

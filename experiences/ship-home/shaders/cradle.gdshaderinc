// SPDX-License-Identifier: GPL-3.0-or-later
// Apparent coordinates in the tangent plane of the Source. The arms rise
// around the poles, then fold back into the field as they do in the atlas.
vec3 cradle(vec3 ray,vec3 source,float seconds,float seed,float size,bool simple){
 float t=seconds*.16;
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
 vec3 amber=vec3(1.,.39,.086);
 vec3 pearl=vec3(1.,.91,.76);
 // Resolve the luminous shell separately from the long loops. Foreshorten
 // the turbulence towards the limb and leave room for a hot, small nucleus.
 float radius=.128;
 float edge=r-radius;
 float z=sqrt(max(0.,1.-r*r/(radius*radius)));
 float face=1.-smoothstep(-.006,.004,edge);
 vec3 glow=amber*(.17*exp(-7.*r)+.22*exp(-28.*abs(edge)));
 if(r<.21){
  vec2 shell=p/(radius*(1.+z))*.68;
  vec2 spin=vec2(cos(t*.021),sin(t*.021));
  shell=mat2(spin,vec2(-spin.y,spin.x))*shell;
  float eddy=textureLod(eddies,shell+grain*.19,1.2).r;
  float fire=textureLod(eddies,shell*2.25+vec2(eddy*.27,-t*.005),.7).r;
  float swirl=angle*4.-r*63.+eddy*4.7+.17*t;
  float lace=pow(.5+.5*cos(swirl),6.);
  float knots=smoothstep(.35,.78,.43*eddy+.57*fire);
  float veins=exp(-abs(fire-.59)*31.);
  vec3 plasma=mix(vec3(1.,.16,.026),pearl,.06+knots*.56+lace*.14);
  glow+=plasma*face*(.14+knots*.63+veins*.32+lace*.30);
  glow+=pearl*1.55*exp(-710.*r*r);
  float fringe=abs(edge+.019*grain.y+.007*(fire-.5));
  glow+=(pearl*.98+amber*.5)*exp(-fringe*247.)*(.48+knots);
  glow+=amber*exp(-abs(edge)*58.)*(.14+silk*silk)*(.5+fire*1.5);
 }
 // Long, inclined strands pass behind the far limb and across the near
 // one. Break them into separate streams instead of a solid equatorial disc.
 float mid=abs(q.y+.037*sin(13.*q.x+.06*t)*sin(7.*q.x)+grain.y*r*.09);
 glow+=mix(pearl,amber,smoothstep(.008,.19,r))*exp(-x*5.7)*
       (exp(-mid*206.)+.24*exp(-mid*31.))*(.48+silk)*(1.-.78*face);
 if(h<.22){
  vec2 sheet=vec2(q.x,(q.y+.103*q.x+.006*grain.x)/.21);
  float rho=length(sheet);
  float a=atan(sheet.y,sheet.x+.00001);
  float spiral=rho+.008*sin(3.*a+.28*t)+.008*grain.y;
  float ridges=exp(-abs(spiral-.217)*208.)+.49*exp(-abs(spiral-.28)*174.);
  ridges+=.26*exp(-abs(spiral-.398)*214.)+.21*exp(-abs(spiral-.544)*170.);
  float clusters=textureLod(eddies,vec2(q.x*2.-.008*t,sheet.y+grain.y*.16),1.).r;
  float belt=ridges*(.11+1.18*clusters*clusters)+.07*smoothstep(.44,.76,clusters)*exp(-abs(rho-.3)*8.);
  glow+=mix(amber,pearl,clusters)*belt*(1.-face*step(0.,sheet.y));
 }
 float up=abs(q.x+.009*sin(27.*q.y-.17*t));
 glow+=mix(pearl,amber,.63)*exp(-up/(.006+.024*h)-h*6.)*(.75+silk)*(1.-face*.83);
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
 glow+=stream*smoothstep(.008,.085,h+.08*x)*(1.-face);
 return glow*(1.-smoothstep(.68,.78,r))*smoothstep(.64,.83,front);
}

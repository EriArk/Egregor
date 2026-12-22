// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/coast_light.gdshaderinc"
#include "res://shaders/pier03/clouds.gdshaderinc"
#include "res://shaders/shore_glints.gdshaderinc"
uniform sampler2D ripple : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mirror : source_color,filter_linear,repeat_disable;
uniform vec3 light_filter=vec3(1.);
uniform float reflection=0.;
uniform float flow_time=0.;
uniform float rain=0.;
uniform float alongside=0.;
uniform int quality=1;
varying vec2 position;
varying vec3 eye;
void vertex(){
 position=VERTEX.xz;
 eye=inverse(MODELVIEW_MATRIX)[3].xyz-VERTEX;
}
// Waves in metres. A rolling front and a shorter cross swell break up
// the reflections when looking out from behind the timber railing.
void fragment(){
 vec3 v=normalize(eye);
 vec2 p=vec2(-33.8,64.)-position;
 float dist=length(eye);
 float t=flow_time;
 float far_band=smoothstep(12.,104.,dist);
 vec4 a=texture(ripple,p*vec2(.124,.097)+t*vec2(.0105,.0163));
 vec4 b=texture(ripple,p.yx*vec2(.21,-.17)-t*vec2(.0145,.0215)+.016*a.rg);
 vec4 c=texture(ripple,p*vec2(.44,.68)+t*vec2(-.035,.018)+.008*b.rg);
 vec2 n=(a.rg-.5)*.388+(b.gr-.5)*.274+(c.rg-.5)*.173;
 vec3 phase=vec3(dot(p,vec2(.97,2.69)),dot(p,vec2(.76,-1.31)),dot(p,vec2(4.6,1.7)))+t*vec3(1.89,1.26,2.38);
 vec3 grad=cos(phase)*vec3(.046,.063,.024);
 float lift=dot(sin(phase),vec3(.046,.063,.024));
 n+=vec2(dot(grad,vec3(.97,.76,4.6)),dot(grad,vec3(2.69,-1.31,1.7)))*.41;
 n*=1.-.72*far_band;
 n+=rain*(c.rg-.5)*.25;
 vec3 normal=normalize(vec3(-n.x,1.,-n.y));
 vec3 ray=reflect(-v,normal);
 ray.y=abs(ray.y);
 float incidence=clamp(dot(v,normal),0.,1.);
 float fres=.058+.77*pow(1.-incidence,4.);
 // The shelf follows the same spokes as the island, including the water
 // under the quay. Long coloured streaks stay in place as the camera moves.
 vec3 bars=texture(ripple,position*.013+.18*a.rg).rgb;
 vec3 bank=texture(ripple,position*.042+bars.rg*.16).rgb;
 float shelf=.46*bars.b+.29*bank.b+.25*bars.g;
 float tide=UV.y+lift*.009+(bank.g-.5)*.032;
 float depth=smoothstep(.014,.42,tide+.12*(.51-shelf));
 float sandbar=(1.-smoothstep(.21,.83,tide))*smoothstep(.38,.78,shelf);
 float margin=(1.-smoothstep(3.5,24.,length(p-vec2(1.,-7.))+(a.b+b.b-1.)*3.2));
 float shallows=max(margin,clamp(1.-depth+.51*sandbar,0.,1.));
 vec3 channel=mix(vec3(.008,.108,.253),vec3(.008,.209,.341),smoothstep(.26,.79,shelf));
 vec3 coastal=mix(vec3(.006,.214,.199),vec3(.025,.435,.343),sandbar);
 vec3 base=mix(channel,coastal,shallows);
 base+=vec3(.0,.024,.033)*(2.*(b.b+c.b)-2.+lift);
 vec3 surface=base*(.82+.57*lift+.21*a.b+.35*n.y);
 float caustic=(a.a+.9*b.a)*.099+.061*c.a;
 surface+=vec3(.27,.68,.294)*caustic*shallows;
 float shade=alongside*(1.-smoothstep(2.68,4.86,length((p-vec2(6.09,-11.68))*vec2(1.,.56))))*.67;
 shade+=smoothstep(-14.1,-13.3,p.x)*smoothstep(-16.,-14.,p.y)*(1.-smoothstep(-2.,-1.4,p.x))*(1.-smoothstep(-10.,-7.5,p.y))*.46;
 shade+=.56*(1.-smoothstep(.0,.56,max(abs(p.x+6.34)-7.12,abs(p.y+17.12)-3.30)));
 float shadow=1.-min(.78,shade);
 vec3 reflected=coastal_sky(orchard_bank(ray,t,vault_light),1.-smoothstep(.0,.51,ray.y));
 if(reflection>.001 && dist<39.){
  vec2 offset=clamp(n*vec2(.054,.125)*min(2.,26./max(dist,1.)),vec2(-.08),vec2(.08));
  vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+offset;
  reflected=mix(reflected,texture(mirror,clamp(uv,vec2(.002),vec2(.998))).rgb,reflection*(1.-smoothstep(18.,39.,dist)));
 }
 vec2 dir=normalize(vault_light.xz+vec2(.0001));
 float beam=pow(max(0.,dot(-normalize(v.xz+vec2(.0001)),dir)),19.);
 float lobe=clamp(dot(normalize(vault_light+v+vec3(0.,.0001,0.)),normal),0.,1.);
 float spark=smoothstep(.175,.342,n.y+n.x*.29+lift);
 float fleck=smoothstep(.735,.96,c.b+.43*(b.r-.5)+.15*n.y)*smoothstep(.61,.89,a.g+b.b*.24)*smoothstep(.1,.245,n.y+.043);
 float sun=pow(lobe,430.)*3.3+pow(lobe,76.)*.26+beam*(.014+.072*b.a)+spark*(.39+beam*8.5)+fleck*(.82+6.5*beam);
 float wide=smoothstep(15.,37.,dist);
 if(quality>0){
  vec2 run=mat2(vec2(.736,-.676),vec2(.676,.736))*(p*vec2(.685,.158));
  float wind=texture(ripple,run+a.rg*.21+vec2(-.016,.13)*t).b;
  float peak=wind*.73+.384*a.b+.184*b.b+.31*n.y+.34*(c.g-.45);
  sun+=wide*(.122+beam*2.34)*smoothstep(.89,1.08,peak)*smoothstep(.48,.7,wind);
 }
 float rim=smoothstep(.987,.999,UV.y+.0016*lift);
 float breaker=smoothstep(.09,.134,lift)*smoothstep(.43,.87,b.b);
 float glimmer=(1.-rain*.72)*sun*(1.-far_band*.75);
 float blend=clamp(fres*(1.06-.83*far_band),.124,.76);
 float front=sin((tide+.018*bank.b)*168.-t*1.21+lift*5.);
 float breakers=smoothstep(.74,.99,front)*(1.-smoothstep(.022,.101,tide))*smoothstep(.31,.73,b.b);
 float wash=(.45*rim+.11*breaker+.31*breakers)*light_filter.g;
 vec3 night=vec3(1.,.81,.54);
 vec3 lamps=reflected_lamps(position,eye,-n,lift);
 vec3 lake=surface*light_filter*shadow*(1.37-.46*far_band);
 lake=mix(lake,reflected*mix(.64,.94,shadow),blend);
 lake+=lamps+.27*twilight*base;
 ALBEDO=lake+vec3(.81,.98,1.)*wash+mix(vec3(.26,.55,1.),night,day_factor)*glimmer*(.21+.74*day_factor);
}

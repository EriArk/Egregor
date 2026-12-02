shader_type sky;
render_mode use_debanding;
uniform sampler2D coast : source_color, filter_linear, repeat_disable;
uniform float local_air = 0.0;
uniform vec3 source_bearing=vec3(0.7,0.0,-0.7);
uniform vec4 cluster_tint : source_color=vec4(0.45,0.86,0.81,1.0);
#include "res://shaders/field_fibres.gdshaderinc"
uniform float field_seed=0.0;
uniform vec3 sector_eye=vec3(0.0);
uniform float field_intensity=1.0;
uniform float transit_intensity=1.0;
uniform vec3 shift_axis=vec3(0,0,-1);
uniform vec2 drive_phase=vec2(0.0);
uniform float field_time=0.0;
float hash(vec3 p) { p=fract(p*vec3(123.34,456.21,78.91)); p+=dot(p,p+45.32); return fract(p.x*p.y*p.z); }
float cloud_noise(vec2 p) {
 vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(vec3(i,5.0)),hash(vec3(i+vec2(1,0),5.0)),f.x),
            mix(hash(vec3(i+vec2(0,1),5.0)),hash(vec3(i+vec2(1),5.0)),f.x),f.y);
}
vec3 space_color(vec3 d) {
 vec3 source=normalize(source_bearing);
 vec3 tangent=normalize(vec3(-source.z,0.0,source.x));
 vec3 up=cross(source,tangent);
 float x=dot(d,tangent), y=dot(d,up), z=dot(d,source);
 // Catalogue centres lie on the atlas disk and always have a nonzero XZ radius.
 vec2 ellipse=vec2(x+.35*y,4.1*(y-.22*x));
 float belt=abs(length(ellipse)-.083);
 float core=length(d-source);
 vec3 beacon=smoothstep(.88,.99,z)*(vec3(1.25,.58,.13)*exp(-belt*195.0)
          +vec3(.55,.19,.032)*exp(-belt*51.0)+vec3(1.6,.87,.43)*exp(-core*75.0));
 // Fine lobes converge toward the ring and dissipate away from the Source.
 float arch=abs(x)-(.009+.32*abs(y)+.023*sin(8.0*y));
 float tip=smoothstep(.012,.07,abs(y))*exp(-abs(y)*6.8)*smoothstep(.74,.98,z);
 beacon+=tip*mix(vec3(.21,.16,.52),vec3(.88,.34,.09),exp(-abs(y)*4.0))*(
   .45*exp(-abs(arch)*185.0)+.20*exp(-abs(arch-.022*sin(13.0*y))*290.0)+.05*exp(-abs(arch)*27.0));
 // Finite sector shell around its canonical origin, beyond the playable radius.
 float projected=dot(sector_eye,d);
 vec3 shell=sector_eye+d*(sqrt(max(0.0,1.0-dot(sector_eye,sector_eye)+projected*projected))-projected);
 float wave=shell.y+.24*dot(shell,tangent)+.14*sin(3.5*shell.x+2.1*shell.z+field_seed);
 float density=smoothstep(-.3,.85,sin(3.0*shell.z+field_seed));
 float wisps=exp(-abs(wave-.13)*52.0)+.42*exp(-abs(wave-.147-.008*sin(shell.x*18.0))*115.0);
 vec3 space=vec3(.0012,.0021,.0041)+field_intensity*(
         field_current(d,source,cluster_tint.rgb,field_seed,field_time)+beacon+
         cluster_tint.rgb*density*wisps*.095);
 // Sparse batched stars in the actual flight scene supply the stellar layer.
 float jump_glow=sin(PI*drive_phase.y);
 if(drive_phase.x>0.0){
  space+=transit_intensity*drive_phase.x*drive_phase.x*pow(max(0.0,dot(d,shift_axis)),12.0)*vec3(.025,.045,.094);
 }
 if(jump_glow>0.0) {
  vec3 right=normalize(cross(shift_axis,abs(shift_axis.y)<.95?vec3(0,1,0):vec3(1,0,0)));
  vec2 radial=vec2(dot(d,right),dot(d,cross(right,shift_axis)));
  float radius=length(radial);
  float phase=atan(radial.y,radial.x+.000001);
  float spokes=pow(.5+.5*cos(36.0*phase+2.0*sin(5.0*phase)),6.0)*smoothstep(.015,.18,radius);
  space+=transit_intensity*jump_glow*(.15+.85*spokes)*(.67+.33*cos(25.0*radius+drive_phase.y*14.0))*vec3(.45,.23,.66);
 }
 return space;
}
vec3 daylight(vec3 d) {
  float elevation=asin(clamp(d.y,-1.0,1.0));
  float u=abs(fract(atan(d.z,d.x)/TAU+0.21)*2.0-1.0);
  // Sample only sky above the painted sea. Below the floating land is an airy abyss.
  vec3 day=texture(coast,vec2(u,clamp(0.77-elevation*1.42,0.0,0.88))).rgb;
  day=mix(day,vec3(0.11,0.35,0.55),smoothstep(0.50,1.12,elevation));
  day=mix(day,vec3(0.17,0.36,0.48),smoothstep(-0.035,0.075,-d.y));
  day=mix(day,vec3(0.055,0.14,0.26),smoothstep(0.28,0.97,-d.y));
  // Below the islands, broken sunlit banks give the falling water a distant cloud deck.
  if (d.y < -0.025) {
   vec2 p=d.xz/max(-d.y,0.035)*1.75+vec2(3.2,-1.4);
   float field=0.58*cloud_noise(p)+0.28*cloud_noise(p*2.7)+0.14*cloud_noise(p*6.4);
   float bank=smoothstep(0.40,0.64,field)*smoothstep(0.025,0.19,-d.y);
   vec3 cloud_light=mix(vec3(0.21,0.37,0.47),vec3(0.65,0.67,0.60),smoothstep(0.41,0.72,field));
   day=mix(day,cloud_light,bank*0.74);
  }
  return day;
}
void sky() {
 vec3 d=normalize(EYEDIR);
 if (local_air>=1.0) COLOR=daylight(d);
 else if (local_air<=0.0) COLOR=space_color(d);
 else COLOR=mix(space_color(d),daylight(d),local_air);
}

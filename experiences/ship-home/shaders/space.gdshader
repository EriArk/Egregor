shader_type sky;
render_mode use_debanding;
#include "res://shaders/coast_light.gdshaderinc"
uniform sampler2D eddies : repeat_enable, filter_linear;
uniform float local_air = 0.0;
uniform vec3 source_bearing=vec3(0.7,0.0,-0.7);
uniform vec4 cluster_tint : source_color=vec4(0.45,0.86,0.81,1.0);
#include "res://shaders/field_fibres.gdshaderinc"
uniform float field_seed=0.0;
uniform vec3 sector_eye=vec3(0.0);
uniform float field_intensity=1.0;
uniform float transit_intensity=1.0;
uniform float shift_flow=0.;
uniform vec3 shift_axis=vec3(0,0,-1);
uniform vec4 shift_tint : source_color=vec4(.3,.79,1.,1.);
uniform vec2 drive_phase=vec2(0.0);
uniform float field_time=0.0;
vec3 space_color(vec3 d) {
 vec3 source=normalize(source_bearing);
 vec3 tangent=normalize(vec3(-source.z,0.0,source.x));
 vec3 up=cross(source,tangent);
 float x=dot(d,tangent), y=dot(d,up), z=dot(d,source);
 // Catalogue centres lie on the atlas disk and always have a nonzero XZ radius.
 vec3 beacon=vec3(0.);
 if(z>.81){
  // An inclined accretion ribbon. Leave the centre dark and shade the far rim.
  vec2 ellipse=vec2(x+.35*y,4.1*(y-.22*x))*.74;
  float belt=abs(length(ellipse)-.099);
  float core=length(d-source)*.74;
  float rim=exp(-abs(core-.035)*340.);
  float ribbons=texture(eddies,ellipse*vec2(5.,12.)+vec2(field_time*.011,0.)).r;
  float emission=.39+1.12*ribbons;
  beacon=smoothstep(.88,.99,z)*(
     vec3(1.8,.78,.25)*exp(-belt*154.)*emission +
     vec3(.69,.23,.066)*exp(-belt*33.) +
     vec3(1.28,.91,.52)*rim + vec3(.25,.073,.16)*exp(-core*11.));
  float halo=exp(-abs(core-.052)*104.);
  beacon+=vec3(.7,.34,.11)*halo*emission;
  beacon+=vec3(.35,.095,.69)*exp(-abs(belt-.048-.011*ribbons)*137.)*ribbons;
  beacon*=smoothstep(.028,.035,core);
  float altitude=abs(y);
  float jet=altitude+.13*altitude*altitude;
  float arch=abs(x)-(.009+.32*jet+.023*sin(8.*y));
  float tip=smoothstep(.032,.08,altitude)*exp(-altitude*5.3)*smoothstep(.81,.98,z);
  // The outer current folds back to the disk. The central silhouette stays dark.
  float loop=abs(length(vec2(abs(x)-.156,(altitude-.06)*.89))-.146-.008*ribbons);
  vec3 plasma=mix(vec3(.09,.56,1.),vec3(.72,.10,.85),smoothstep(-.14,.15,x));
  beacon+=plasma*tip*(.38*exp(-loop*260.)+.108*exp(-loop*66.))*(.47+ribbons);
  beacon+=tip*mix(vec3(.24,.18,.69),vec3(1.,.4,.13),exp(-altitude*4.))*(
    .95*exp(-abs(arch)*159.)+.42*exp(-abs(arch-.022*sin(13.*y))*270.)+.18*exp(-abs(arch)*27.));
 }
 // Finite sector shell around its canonical origin, beyond the playable radius.
 float projected=dot(sector_eye,d);
 vec3 shell=sector_eye+d*(sqrt(max(0.0,1.0-dot(sector_eye,sector_eye)+projected*projected))-projected);
 float wave=shell.y+.24*dot(shell,tangent)+.14*sin(3.5*shell.x+2.1*shell.z+field_seed);
 // Project Cartesian directions rather than longitude, including at the poles.
 // A finite veil translates with the pilot. The distant filaments stay fixed.
 float drift=field_time*.001;
 vec2 uv=vec2(dot(shell,tangent),shell.y);
 vec2 bend=vec2(dot(shell,source),shell.y+.21*shell.x);
 float knot=texture(eddies,uv*.49+vec2(field_seed,drift)).r;
 float lint=texture(eddies,bend*.61+vec2(drift,.12*knot)).r;
 float cloud=knot*.48+lint*.52;
 float band=abs(wave-.13+(cloud-.48)*.32);
 float fog=exp(-band*10.)*smoothstep(.38,.69,cloud);
 vec3 dye=mix(vec3(.19,.052,.34),cluster_tint.rgb,smoothstep(.32,.76,lint));
 vec3 dust=fog*dye*(.033+.058*smoothstep(.58,.78,cloud));
 dust+=vec3(.011,.009,.041)*(cloud*cloud*cloud);
 vec3 space=vec3(.0011,.0018,.0048)+field_intensity*(
         field_current(d,source,cluster_tint.rgb,field_seed,field_time)+beacon+dust);
 if(z>.99 && field_intensity>0.)space*=smoothstep(.025,.032,length(d-source)*.74);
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
  // Fly through the lane toward its own colour. Perspective accelerates
  // each filament past the canopy as the gap at the exit opens.
  float passage=1.-drive_phase.y;
  float exit_gate=smoothstep(.64,1.,passage);
  float throat=.032+.48*exit_gate*exit_gate;
  float depth=1./max(radius,.035);
  float u=depth*.31+shift_flow*5.;
  float turn=phase+.42*radius+.16*sin(3.*phase+radius*4.-shift_flow*4.);
  float spokes=pow(.5+.5*cos(41.*turn+2.*sin(5.*phase)),12.);
  float trail=texture(eddies,vec2(sin(phase)*1.3,u*.33)).r;
  float wake=smoothstep(.27,.81,trail);
  float bands=pow(.5+.5*cos(u*4.8+trail*3.),6.);
  float ring=exp(-abs(radius-throat-.02)*42.);
  float veil=smoothstep(throat,throat+.15,radius);
  vec3 plasma=mix(vec3(.38,.12,.82),vec3(.05,.66,.87),trail);
  plasma=mix(plasma,shift_tint.rgb,smoothstep(.25,.92,passage)*.68);
  float intensity=transit_intensity*jump_glow*smoothstep(-.4,.28,dot(d,shift_axis));
  space*=1.-.8*intensity*veil;
  space+=intensity*(plasma*(.06+.95*spokes+.19*bands)*(.22+.85*wake)*veil
         +shift_tint.rgb*ring*.59+vec3(.18,.39,.71)*exp(-radius*17.));
 }
 return space;
}
vec3 daylight(vec3 d) {
  vec3 day=coastal_clouds(d);
  day=mix(day,vec3(0.17,0.36,0.48),smoothstep(-0.035,0.075,-d.y));
  day=mix(day,vec3(0.055,0.14,0.26),smoothstep(0.28,0.97,-d.y));
  // Below the islands, broken sunlit banks give the falling water a distant cloud deck.
  if (d.y < -0.025) {
   vec2 p=d.xz/max(-d.y,0.035)*1.75+vec2(3.2,-1.4);
   float field=texture(eddies,p*.16).r;
   float bank=smoothstep(0.40,0.64,field)*smoothstep(0.025,0.19,-d.y);
   vec3 cloud_light=mix(vec3(0.21,0.37,0.47),vec3(0.65,0.67,0.60),smoothstep(0.41,0.72,field));
   day=mix(day,cloud_light,bank*0.74);
  }
  float sun=max(0.,dot(d,vault_light));
  float low=1.-smoothstep(.0,.54,abs(d.y));
  float luma=dot(day,vec3(.26,.6,.14));
  vec3 dome=coastal_sky(day,low);
  if(hollow){
   // Moving cirrus, backlit by a single ring in the local canopy.
   vec2 plane=d.xz/(.18+abs(d.y+.035));
   float m=texture(eddies,plane*.22+field_time*vec2(.0016,.0007)).r;
   float wisps=texture(eddies,plane*.54+vec2(.007,-.002)*field_time).r;
   float veil=smoothstep(.24,.78,.68*m+.32*wisps);
   dome=mix(vec3(.005,.008,.027),mist_tint.rgb*(.75+.54*day_factor),low*.72+.25*luma);
   dome=mix(dome,vec3(.028,.017,.063),veil*(1.-low*.47));
   dome=mix(dome,day*mist_tint.rgb*.54,smoothstep(.0,.26,-d.y));
   float r=distance(d,vault_light);
   float halo=exp(-26.*abs(r-.125));
   dome+=vec3(.12,.53,.54)*(halo+pow(sun,16.)*.52)*(1.-.85*veil);
   dome=mix(dome,vec3(.024,.018,.047),1.-smoothstep(.118,.124,r));
   dome+=vec3(.41,1.12,1.06)*(1.-smoothstep(.0,.005,abs(r-.124)))*(1.-.6*veil);
  }else{
   // A soft corona belongs to the disk. The separate, depth-tested
   // scattering pass lets actual terrain and branches interrupt its light.
   dome+=vec3(.26,.108,.046)*twilight*exp2(-53.*(1.-sun));
   dome+=mix(vec3(.045,.105,.26),vec3(.35,.19,.085),day_factor)*pow(sun,22.);
   dome+=mix(vec3(.67,.84,1.2),vec3(1.6,1.23,.8),day_factor)*smoothstep(.9991,.99955,sun);
  }
  return mix(dome,mist_tint.rgb,low*low*.27);
}
void sky() {
 vec3 d=normalize(EYEDIR);
 // Rough reflection probes only need sky irradiance. Skip filaments, stars,
 // cloud detail and jump streaks in the six offscreen faces.
 if (AT_CUBEMAP_PASS) {
  vec3 void_light=vec3(.005,.008,.018)+.018*cluster_tint.rgb*max(0.,d.y);
  vec3 sky_light=mix(vec3(.08,.15,.14),vec3(.39,.61,.81),smoothstep(-.3,.58,d.y));
  sky_light=mix(mist_tint.rgb*.38,sky_light,hollow?.08:day_factor);
  COLOR=mix(void_light,sky_light,local_air);
 }
 else if (local_air>=1.0) COLOR=daylight(d);
 else if (local_air<=0.0) COLOR=space_color(d);
 else COLOR=mix(space_color(d),daylight(d),local_air);
}

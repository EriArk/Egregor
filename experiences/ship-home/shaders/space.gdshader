shader_type sky;
#include "res://shaders/cradle_scale.gdshaderinc"
render_mode use_debanding;
#include "res://shaders/coast_light.gdshaderinc"
#include "res://shaders/pier03/clouds.gdshaderinc"
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
#include "res://shaders/coast_volume.gdshaderinc"
#include "res://shaders/cloud_sky.gdshaderinc"
uniform float local_air = 0.0;
uniform vec3 source_bearing=vec3(0.7,0.0,-0.7);
uniform vec4 cluster_tint : source_color=vec4(0.45,0.86,0.81,1.0);
#include "res://shaders/cradle.gdshaderinc"
uniform float field_seed=0.0;
uniform vec3 sector_eye=vec3(0.0);
uniform bool simple_field=false;
uniform float field_intensity=1.0;
uniform float field_time=0.0;
#include "res://shaders/field_sky.gdshaderinc"
vec3 space_color(vec3 d) {
 vec3 source=normalize(source_bearing);
 float size=clamp(33.*CRADLE_SCALE/max(length(atlas_eye),1.),.69,1.18);
 vec3 space=field_intensity*(distant_field(d,source,field_time)+cradle(d,source,field_time,field_seed,size,simple_field));
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 // Compatibility targets an sRGB framebuffer. Keep weak emission visible
 // without raising the linear brightness of the HDR path.
 space=pow(max(space,vec3(0.)),vec3(.65));
 #endif
 return space;
}
vec3 daylight(vec3 d) {
  vec3 day=over_orchard ? orchard_bank(d,field_time,vault_light) : coastal_clouds(d);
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
  if(shower>.001){
   // Distant curtains of rain lean with the wind. They only occupy sky
   // pixels, never the cabin, an interior or the pilot's instruments.
   vec2 edge=d.xz-breeze*d.y*.44;
   vec2 uv=(island_eye.xz-weather_front.xy-drift_since_tick(field_time))/720.;
   float bands=textureLod(eddies,uv+edge*.76,.72).r;
   float trails=textureLod(eddies,uv+edge*6.,.55).r;
   vec3 storm=cloud_tint(.18,.0);
   float sheets=smoothstep(.24,.78,.81*bands+.19*trails)*low;
   dome=mix(dome,storm,shower*(.42+.49*sheets));
  }
  // From above the shelf, depth-test the downward rays at the cloud
  // base so the same bank covers both the sky and the terrain.
  if(d.y>=0. || island_eye.y<=weather_front.w){
   vec4 bank=cloud_layer(d,sun,field_time);
   float show=over_orchard ? mix(.19,1.,max(shower,smoothstep(.17,.55,d.y))) : 1.;
   dome=mix(dome,bank.rgb,bank.a*show);
  }
  return mix(dome,mist_tint.rgb,low*low*(.27+.41*shower));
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

// SPDX-License-Identifier: GPL-3.0-or-later
#include "res://shaders/cloud_deck.gdshaderinc"
uniform vec2 breeze=vec2(.5,0.);
uniform vec3 air_current=vec3(.72,.0,.0);
vec2 drift_since_tick(float clock){
 return air_current.xy*clamp(clock-air_current.z,0.,.75);
}
vec3 cloud_tint(float lit,float silver){
 vec3 cold=mix(vec3(.024,.039,.087),vec3(.23,.34,.47),day_factor);
 vec3 warm=mix(vec3(.09,.14,.26),vec3(1.13,1.08,.94),day_factor);
 if(hollow){
  cold=vec3(.018,.027,.063);
  warm=mist_tint.rgb*(.44+.38*day_factor);
 }else{
  cold=mix(cold,vec3(.17,.098,.19),twilight);
  warm=mix(warm,vec3(1.28,.58,.285),twilight);
 }
 return (mix(cold,warm,lit)+warm*silver)*(1.-shower*.55);
}

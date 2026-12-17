// SPDX-License-Identifier: GPL-3.0-or-later
uniform vec3 island_eye=vec3(0.);
uniform int cloud_steps=4;

// March only the portion of the view ray inside the local cloud deck.
// A light-facing tap shades the billows and leaves a thin rim against the sun.
vec4 cloud_layer(vec3 ray,float sun,float clock){
 vec2 lateral=island_eye.xz-drift_since_tick(clock);
 if(weather_front.z<.001)return vec4(0.);
 float depth=weather_front.w*.21; // IslandWeather.DEPTH
 float y=(ray.y<0.?-1.:1.)*max(abs(ray.y),.00001);
 vec2 hit=(vec2(weather_front.w,weather_front.w+depth)-island_eye.y)/y;
 float start=max(0.,min(hit.x,hit.y));
 float end=min(max(hit.x,hit.y),weather_front.w*6.);
 if(end<=start)return vec4(0.);
 float thin=1.-smoothstep(weather_front.w*1.65,weather_front.w*4.35,start);
 float against=pow(sun,12.);
 if(cloud_steps==0){
  float bank=cloud_mask(lateral+ray.xz*mix(start,end,.35));
  return vec4(cloud_tint(.68,.29*against),thin*bank*.79);
 }
 float stride=(end-start)/float(cloud_steps);
 // Limit the high frequency content to what a marching step resolves.
 float lod=clamp(log2(max(1.,stride*length(ray.xz)*.25)),.18,2.35);
 float opacity=0.;
 float light_sum=0.;
 for(int i=0;i<8;i++){
  if(i>=cloud_steps || opacity>.98)break;
  vec3 p=vec3(lateral.x,island_eye.y,lateral.y)+ray*(start+(float(i)+.5)*stride);
  float h=(p.y-weather_front.w)/depth;
  vec2 uv=(p.xz-weather_front.xy-breeze*(h*9.))/720.;
  float billow=textureLod(eddies,uv,lod).r;
  float trim=textureLod(eddies,uv*3.+vec2(.31,.57)+h*vec2(.038,.061),lod+.66).r;
  float field=billow*.74+trim*.26+weather_front.z*.30;
  float shape=field-.17*pow(abs(2.*h-1.),1.5);
  float vapor_density=smoothstep(.623,.808,shape);
  float farther=textureLod(eddies,uv+vault_light.xz*.024,lod).r;
  float lit=clamp(.32+.59*h+1.65*(billow-farther)-.23*vapor_density,.03,1.);
  float amount=(1.-opacity)*(1.-exp2(-vapor_density*min(stride,18.)*.094));
  light_sum+=amount*lit;
  opacity+=amount;
 }
 float silver=against*(.13+1.04*(1.-opacity));
 return vec4(cloud_tint(light_sum/max(opacity,.001),silver),opacity*thin);
}

// SPDX-License-Identifier: GPL-3.0-or-later
// FieldSky.configure encodes the sector in field_seed. The 224 m ceiling
// is unique within Nearshore, but is also shared by other sectors.
float threshold_ground_view(){
 if(hollow || over_orchard || weather_front.w<223.5 ||
    abs(field_seed-mod(4.*2.399963,TAU))>.01)return 0.;
 return 1.-smoothstep(.40,.78,island_eye.y/weather_front.w);
}

// Integer rotation + scale: a front wrapping by one tile on either axis
// still moves every octave by whole tiles. No angular seam at the zenith.
vec2 threshold_fold(vec2 p){
 return vec2(2.*p.x+p.y,2.*p.y-p.x);
}

// From the street, resolve a continuous column at its optical centre.
// Repeating sparse volume slices here projects a comb into the distant sky.
vec4 threshold_column(vec3 ray,float sun,float painted,float ground){
 float base=weather_front.w;
 float rise=base-island_eye.y;
 if(weather_front.z<.001 || ray.y<=rise/(4.35*base))return vec4(0.);
 float start=rise/ray.y;
 float end=min((rise+.21*base)/ray.y,6.*base);
 float middle=mix(start,end,.35);
 float thin=1.-smoothstep(1.65*base,4.35*base,start);
 // Leave the sunlit crests of the painted coast visible through the haze.
 float crest=smoothstep(.42,.81,painted)*(1.-smoothstep(.28,.49,ray.y));
 float veil=thin*smoothstep(.17,.49,ray.y)*(1.-.83*crest);
 if(veil<=0. && cloud_steps>0)return vec4(0.);
 vec2 lateral=island_eye.xz-drift_since_tick(field_time);
 vec2 uv=(lateral+ray.xz*middle-weather_front.xy)/720.;
 vec2 wind=breeze*(9./720.);
 vec2 shear=ray.xz*((end-start)/720.)-wind;
 // The projected footprint grows as 1/sin(elevation)^2. Use the existing
 // 256 px mip chain and a conservative 1/400 radian angular footprint.
 float width=(256./720.)*(middle/400.)/ray.y;
 float lod=.5*log2(1.+width*width);
 float against=pow(sun,12.);
 float cover=.30*weather_front.z;
 if(cloud_steps==0){
  // At ground=0 these two taps, tint and opacity match cloud_mask and
  // the Basic path in cloud_layer exactly. No double sampling on ascent.
  vec2 upper=uv+ground*(.26*shear-.35*wind);
  float trim=textureLod(eddies,upper*3.+vec2(.31,.57),mix(.55,1.50+lod,ground)).r;
  vec2 offset=(vec2(.056,-.039)*(trim-.5)-.35*wind)*ground;
  float billow=textureLod(eddies,uv+offset,(.42+lod)*ground).r;
  float field=.74*billow+.26*trim+cover;
  float mask=smoothstep(mix(.655,.62,ground),mix(.855,.824,ground),field);
  float light=.68+ground*(.11-.22*mask+.34*(trim-.5));
  float rim=against*mix(.29,.64-.48*mask,ground);
  return vec4(cloud_tint(light,rim),mask*mix(.79*thin,.92*veil,ground));
 }

 // The higher, wind-sheared part of the same deck bends the lower lobes
 // and groups them into banks with clear gaps. Keep the main weather tile
 // dominant so clear skies, storms and travelling shadows stay related.
 uv-=.35*wind;
 vec2 high=uv+shear*.54;
 vec2 crosswind=vec2(high.x-high.y,high.x+high.y)+vec2(.68,.21);
 float bend=textureLod(eddies,crosswind,3.64).r-.5;
 vec2 broad=high+vec2(.17,.43)+vec2(.11,.08)*bend;
 float bank=textureLod(eddies,broad,4.64).r-.5;
 uv+=vec2(.19*bank,.095*bend);
 vec2 folds=threshold_fold(uv)+vec2(.31,.57);
 float body=textureLod(eddies,uv,.54+lod).r;
 float fringe=textureLod(eddies,folds,1.20+lod).r;
 vec2 to_light=.029*(vault_light.xz-.55*ray.xz*vault_light.y);
 float shadow=textureLod(eddies,uv+to_light,.54+lod).r;
 float relief=body-shadow;
 float mass=.76*body+.24*fringe+.95*bank+.09*bend+cover;
 if(cloud_steps>4){
  vec2 lace=threshold_fold(folds)+vec2(.37,.81);
  float flecks=textureLod(eddies,lace,1.95+lod).r;
  float shade=textureLod(eddies,folds+threshold_fold(.46*to_light),1.20+lod).r;
  mass+=.084*(flecks-.5);
  relief+=.26*(fringe-shade);
 }
 float vapour=smoothstep(.62,.837,mass);
 float opacity=1.-exp2(-vapour*(4.15-.96*ray.y));
 float lit=clamp(.76-.26*vapour+1.26*relief+.14*(fringe-.5),.11,1.);
 float silver=against*(.13+1.04*(1.-opacity));
 return vec4(cloud_tint(lit,silver),opacity*veil);
}

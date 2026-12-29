// SPDX-License-Identifier: GPL-3.0-or-later
// Shore wash and distance-filtered glints adapted from Bazaar's sea shader.
shader_type spatial;
uniform int light_detail = 1;
#include "res://shaders/coast_light.gdshaderinc"
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
#include "res://shaders/coast_volume.gdshaderinc"
#include "res://shaders/sea_bank.gdshaderinc"
#include "res://shaders/shore_glints.gdshaderinc"
uniform float local_air = 0.;
uniform vec3 light_filter=vec3(1.);
render_mode unshaded, cull_disabled;
uniform float flow_time;
uniform vec4 shallows : source_color = vec4(0.47,0.85,0.78,1.0);
uniform vec4 channel : source_color = vec4(0.10,0.51,0.61,1.0);
uniform vec4 crest : source_color = vec4(0.88,0.97,0.88,1.0);
varying vec2 shore_pos;
varying vec3 to_eye;
void vertex() {
    shore_pos = VERTEX.xz;
    // The entire flight world turns under the ship. Reflect in island axes.
    to_eye = inverse(MODELVIEW_MATRIX)[3].xyz - VERTEX;
}
void fragment() {
 vec2 p = shore_pos;
 float wave = sin(p.x*1.1+p.y*0.7+flow_time*0.7)*sin(p.y*1.3-flow_time*0.45);
 float depth = smoothstep(0.015,0.26,UV.y + wave*0.006);
 float shoals = 0.5+0.5*sin(p.x*0.10+sin(p.y*0.08))*cos(p.y*0.14);
 depth *= 1.0-0.35*shoals*(1.0-smoothstep(0.10,0.48,UV.y));
 float current=0.5+0.5*sin(p.x*0.038+p.y*0.021+1.6*sin(p.y*0.053));
 float shelf=smoothstep(0.32,0.94,0.60*shoals+0.40*current)*(1.0-smoothstep(0.25,0.85,UV.y));
 vec3 offshore=mix(channel.rgb,vec3(0.025,0.18,0.29),smoothstep(0.09,0.78,UV.y)*(0.42+0.44*current));
 vec3 water=mix(shallows.rgb,offshore,depth);
 water=mix(water,shallows.rgb,shelf*0.47);
 if(UV.x<0.0){ water=mix(channel.rgb,shallows.rgb,0.39+0.26*current); }

 float wash = UV.y*186.0 + wave*1.1-flow_time*1.35;
 float strand = smoothstep(0.81,1.0,sin(wash))*(1.0-smoothstep(0.02,0.085,UV.y));
 strand *= 1.0-smoothstep(0.35,1.5,fwidth(wash));
 float phase = p.y*3.1+sin(p.x*2.3)+flow_time*0.8;
 float glint = smoothstep(0.92,1.0,sin(phase))*smoothstep(0.22,0.92,wave)*(1.0-smoothstep(0.15,1.1,fwidth(phase)));
 float lip = smoothstep(0.987,0.999,UV.y+0.0015*wave);
 float comb=sin(p.y*0.55+sin(p.x*0.32)+flow_time*0.34);
 float whitecap=smoothstep(0.92,0.995,comb)*smoothstep(0.4,0.86,sin(p.x*0.83+p.y*0.22))*current;
 whitecap*=1.0-smoothstep(0.45,1.5,fwidth(p.x)+fwidth(p.y));
 if(UV.x>1.5) {
    // Surveyed shoals. Let broken crests reach the actual shoreline at
    // walking scale, then blend them out instead of beading at a distance.
    // A crest breaks in runs, not as a continuous luminous ring.
    lip*=.12+.31*smoothstep(.21,.84,current);
    float tide=UV.y+.004*wave+.004*comb;
    float deep=smoothstep(.003,.21,tide);
    vec3 beach=mix(shallows.rgb*vec3(.94,.91,.87),vec3(.078,.432,.427),.33+.15*shoals);
    vec3 reach=mix(channel.rgb,vec3(.026,.162,.236),.46+.16*current);
    water=mix(beach,reach,deep);
    float swash=1.-smoothstep(.002,.023,abs(tide-.004));
    strand=swash*(.43+.25*comb+.11*wave)*(1.-smoothstep(.16,1.4,fwidth(phase)));
    strand+=.27*(1.-smoothstep(.001,.009,abs(tide)));
    // UV.y carries actual bed depth in the surveyed shallows. Carry
    // the colour of the submerged fan through the first wavelet.
    if(UV.y<.056 && light_detail>0){
        float near_bed=1.-smoothstep(.003,.048,max(UV.y,0.));
        float resolved=1.-smoothstep(.07,.51,fwidth(p.x)+fwidth(p.y));
        float lacy=texture(eddies,p*vec2(.29,.49)+vec2(flow_time*.042,-flow_time*.031)).r;
        float grains=smoothstep(.34,.69,lacy+.1*wave);
        vec3 wet=mix(vec3(.356,.338,.261),vec3(.526,.478,.306),current);
        water=mix(water,wet*(.85+.3*lacy),near_bed*.71);
        float front=.005+.0035*wave+.0027*comb+.004*(lacy-.5);
        float edge=abs(UV.y-front);
        float froth=1.-smoothstep(.0006,.0035,edge);
        strand*=1.-resolved*.46;
        strand+=resolved*near_bed*(.16+.98*grains)*froth;
    }
 }
 vec3 surface=water*light_filter;
 float foam=(UV.x<0.0?0.0:strand*.53)+glint*.31+lip*.66+whitecap*.18;
 if (light_detail>0 && local_air>.001 && to_eye.y>0.) {
    vec3 eye=normalize(to_eye);
    // Fade the short waves into a broader sheen before they become subpixel.
    float chop=sin(p.x*1.22-p.y*2.78+current*8.+flow_time*1.51);
    vec2 swell=vec2(wave*.064+chop*.021,comb*.044+chop*.029);
    float detail=1.-smoothstep(.045,.85,fwidth(p.x)+fwidth(p.y));
    vec2 travel=drift_since_tick(flow_time);
    float wind_wave=sin(dot(p,vec2(.87,-1.92))-flow_time*1.8+comb);
    swell+=breeze*(.037*wind_wave);
    float glitter=wave+.67*chop;
    if (light_detail>1) {
        vec2 drift=flow_time*vec2(.014,-.009)-(weather_front.xy+travel)*.025;
        float cross_wave=texture(eddies,p*vec2(.042,.17)+drift).r;
        float ripples=texture(eddies,p.yx*vec2(.073,.28)-drift*.71).r;
        swell+=vec2(cross_wave-.5,ripples-.5)*.23;
        glitter=.45*glitter+2.85*(ripples-.47)+2.2*(cross_wave-.47);
    }
    if(shower>.001 && detail>.1){
        float ring=drop_ring(p*1.67,flow_time);
        swell+=ring*shower*vec2(.073,-.04);
        surface+=shower*ring*vec3(.18,.29,.36)*light_filter*detail;
    }
    vec3 normal=normalize(vec3(swell.x*detail,1.,swell.y*detail));
    vec3 ray=reflect(-eye,normal);
    ray.y=abs(ray.y);
    float fresnel=.037+.78*pow(1.-clamp(dot(normal,eye),0.,1.),4.);
    vec3 sky=coastal_sky(coastal_clouds(ray),1.-smoothstep(0.,.54,ray.y));
    sky=mix(sky,mist_tint.rgb,hollow?.84:.21);
    if (hollow) sky*=.42+.18*day_factor;
    float shade=0.;
    if(light_detail>1){
        vec2 projected=p-travel+ray.xz*weather_front.w/max(.063,ray.y);
        float bank=cloud_mask(projected)*smoothstep(.13,.32,ray.y);
        sky=mix(sky,cloud_tint(.57,.0),bank*.8);
        sky=mix(sky,cloud_tint(.18,.0),shower*.54);
        shade=cloud_shade(vec3(p.x,-.95,p.y),vault_light);
        surface*=1.-shade*.16;
    }
    float mirror=local_air*(1.-.66*lip);
    surface=mix(surface,sky,mirror*fresnel*.86);
    float key=clamp(dot(ray,vault_light),0.,1.);
    float lobe=exp2((key-1.)*92.);
    float hot=exp2((key-1.)*mix(390.,1380.,detail));
    vec3 sun=hollow?vec3(.21,.87,.79):mix(vec3(.35,.59,1.),vec3(1.,.89,.62),day_factor);
    if (!hollow) sun=mix(sun,vec3(1.,.52,.24),twilight);
    float trail=exp2(-34.*(1.-key))*detail*smoothstep(.31,.90,wave+.44*chop);
    if(lamp_count>0 && dot(to_eye,to_eye)<2500.){
        surface+=mirror*reflected_lamps(p,to_eye,swell,glitter)*detail;
    }
    surface+=mirror*(1.-.84*shade)*(1.-.69*shower)*sun*(.28*lobe+2.22*hot+.88*trail)*(.5+.5*day_factor);
 }
 vec3 result=mix(surface,crest.rgb*light_filter,clamp(foam,0.,1.));
 // Far from the headland, let haze and spray replace the sharp reflected
 // skyline. Fade by distance as well as depth: a pilot beside the falls
 // can still see the lip, and a pilot underneath still sees solid water.
 if(UV.x>1.5 && UV.y>.55 && local_air>.001 && to_eye.y>0. && !hollow){
    vec3 d=-normalize(to_eye);
    float low=1.-smoothstep(.0,.54,-d.y);
    vec3 air=coastal_sky(sea_bank(coastal_clouds(d),d),low);
    if(shower>.001)air=mix(air,cloud_tint(.18,.0),shower*(.42+.24*low));
    float offshore_haze=smoothstep(.55,.999,UV.y+(.056*current-.028)*(1.-UV.y));
    float range_haze=smoothstep(90.,355.,length(to_eye.xz));
    float angle_haze=1.-smoothstep(.43,.93,-d.y);
    result=mix(result,sea_veil(air,low),.977*range_haze*angle_haze*local_air*offshore_haze);
 }
 ALBEDO=result;
}

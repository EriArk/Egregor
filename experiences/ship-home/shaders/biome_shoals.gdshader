// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,cull_disabled;
// Two crossed swells break over fixed sand bars on the actual lagoon mesh.
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D banks : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float bank_scale;
uniform vec4 channel : source_color;
uniform vec4 shallows : source_color;
uniform vec4 haze : source_color;
uniform vec3 light_filter=vec3(1.);
varying vec2 p;
varying vec3 eye;

// Source colours arrive in sRGB on GLES. Mix all pigments in linear light.
vec3 pigment(vec3 c){
 return OUTPUT_IS_SRGB ? c*(c*(.305306*c+.682171)+.012523) : c;
}
void vertex(){
 p=VERTEX.xz;
 eye=inverse(MODELVIEW_MATRIX)[3].xyz-VERTEX;
}
void fragment(){
 vec4 bars=texture(ripples,p*.004);
 vec4 reef=texture(ripples,p*.017+.086*bars.gb);
 vec4 chop=texture(ripples,p*vec2(.088,.12)+TIME*vec2(.011,-.021));
 vec4 curl=texture(ripples,p.yx*vec2(.24,-.16)+.036*chop.rg+TIME*vec2(.024,.018));
 float pool=smoothstep(.25,.85,.48*bars.r+.24*reef.b+.28*bars.b);
 float height=.55*chop.b+.45*curl.g;
 float tide=UV.y+.044*(reef.r-.5)+.023*(height-.5);
 float coast=1.-smoothstep(.025,.37,tide-.16*(pool-.5));
 float shoal=coast*(.39+.29*reef.b)+pool*.27*(1.-smoothstep(.4,.82,tide));
 // Refract the fade over each bed so the breaker splits around sand bars.
 vec2 eddy=.008*(vec2(reef.b,bars.b)-.5)+.0023*(chop.bg-.5);
 float bank=1.-texture(banks,.5+p*bank_scale+eddy).r;
 float reef_edge=bank+.38*(reef.b-.5)+.33*(chop.g-.5);
 float crest=smoothstep(.35,.77,.49*bars.b+.39*reef.b+.12*chop.r);
 shoal+=(.11+.32*crest)*smoothstep(.08,.51,reef_edge)*smoothstep(.001,.14,bank);
 // The centre fan ends at UV.x=0 where the lagoon starts at UV.y=0.
 // Carry channel water through that join, including open river mouths.
 float lagoon=smoothstep(-.035,.085,.5*UV.x+UV.y);
 float bed=mix(.15+.44*pool+.21*bank,min(1.,shoal),lagoon);
 vec3 water=pigment(channel.rgb);
 vec3 pale=pigment(shallows.rgb);
 vec3 deep=mix(water*vec3(.31,.54,.83),water*1.21,.76*pool+.24*bars.g);
 vec3 sea=mix(deep,pale,bed);
 float strand=1.-smoothstep(.016,.18,abs(reef_edge-.35));
 float backwash=strand*smoothstep(.12,.34,bank)*crest*(.018+.36*smoothstep(.39,.68,height));
 float trim=backwash*mix(.42,1.,lagoon)+.74*crest*smoothstep(.986,.999,tide);

 // UV2.x is projected metres seaward of the first wet crossing. UV2.y
 // fades to zero on spokes without a beach. Take derivatives before branching.
 float footprint=fwidth(UV2.x);
 if(UV2.x> -2.5 && UV2.x<24. && UV2.y>0.){
  // Fixed sand tongues over a darker drop. Only the surface moves.
  float sand=smoothstep(.24,.77,.57*bars.b+.43*reef.b);
  float depth=UV2.x*(1.52-.75*sand)+2.6*(reef.b-.5);
  float shore=UV2.y*smoothstep(-2.5,-.25,UV2.x);
  float shelf=shore*(1.-smoothstep(3.,17.,depth));
  vec3 silt=vec3(.83*pale.r+.34*pale.g,.91*pale.g,.74*pale.b);
  vec3 floor_tint=mix(silt,deep*.84,smoothstep(-.7,6.2,depth));
  sea=mix(sea,floor_tint,shelf*(.29+.38*sand));

  // One incoming front breaks in patches, leaving sparse threads behind.
  // Leave the last centimetres to Littoral's triangle-resolved swash.
  if(UV2.x>0. && UV2.x<5.2 && footprint<2.1){
   float run=UV2.x+.82*(reef.b-.5)+.53*(chop.b-.5);
   float surge=sin(1.27*run+1.34*TIME+5.6*bars.b+1.4*reef.b);
   float cap=smoothstep(.35,.97,surge)*(.18+.49*chop.a);
   float lace=(.15+.13*surge)*curl.a;
   float wash=smoothstep(0.,1.,min(UV2.x/.85,(4.5-run)/3.65));
   float breaks=smoothstep(.34,.68,.61*reef.b+.39*height);
   trim+=shore*wash*breaks*(cap+lace)*(1.-smoothstep(.43,2.1,footprint));
  }
 }
 sea+=vec3(.07,.22,.19)*(.52*chop.a+.48*curl.a)*coast;
 vec3 v=normalize(eye);
 vec2 slope=.39*(chop.rg-.5)+.22*(curl.gr-.5);
 vec3 n=normalize(vec3(slope.x,1.,slope.y));
 float fresnel=1.-clamp(abs(dot(v,n)),0.,1.);
 fresnel*=fresnel;
 fresnel*=fresnel;
 vec3 ray=reflect(-v,n);
 vec3 sky=mix(pigment(haze.rgb)*.63,water*.57,smoothstep(.05,.62,abs(ray.y)));
 sea=mix(sea,sky,.31*fresnel);
 sea*=1.-.46*smoothstep(.07,.91,bank);
 sea+=vec3(.11,.20,.21)*fresnel*smoothstep(.52,.82,height);
 float fleck=smoothstep(.71,.86,height)*(.31+.51*fresnel);
 ALBEDO=mix(sea,vec3(.82,1.,.93),clamp(trim+fleck,0.,1.))*light_filter;
 if(OUTPUT_IS_SRGB)ALBEDO=sqrt(ALBEDO);
}

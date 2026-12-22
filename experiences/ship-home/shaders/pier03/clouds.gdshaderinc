// SPDX-License-Identifier: GPL-3.0-or-later
// Pier 03's two high banks. The texture contains density and forward
// scattering rather than a painted colour, so it can follow the local day.
uniform sampler2D apple_bank : filter_linear_mipmap,repeat_enable;
uniform bool over_orchard=false;
vec3 orchard_bank(vec3 d, float clock_value, vec3 lamp){
 float a=atan(-d.x,d.z+.000001)/TAU+.5;
 float e=asin(clamp(d.y,-1.,1.));
 float h=max(d.y,0.);
 float s=max(dot(lamp,d),0.);
 float wind=clock_value*.000081;
 vec3 cirrus=textureLod(apple_bank,vec2(a+wind,clamp(1.-(e+.05)*1.8189136,.001,.999)),.0).rgb;
 vec3 lower=textureLod(apple_bank,vec2(a-.1273+wind*.42,clamp(1.-(e*2.18+.056)*1.8189136,.001,.999)),.22).rgb;
 float glow=pow(s,6.);
 vec3 azure=mix(vec3(.44,.73,1.07),vec3(.056,.242,.611),1.-exp(-h*14.5));
 azure=mix(azure,vec3(.053,.133,.451),smoothstep(.14,.76,h))+vec3(.21,.154,.087)*glow;
 vec3 spires=mix(vec3(.206,.284,.447),vec3(1.92,1.36,.957),pow(cirrus.r,.83));
 spires+=vec3(2.31,1.46,.99)*cirrus.g*(.32+.68*s)+vec3(.31,.133,.105)*glow;
 vec3 far_cloud=mix(vec3(.34,.477,.706),vec3(1.42,1.18,.953),pow(lower.r,.62))+vec3(1.7,1.14,.79)*lower.g;
 float low=lower.b*smoothstep(.015,.048,h)*(1.-smoothstep(.125,.205,e));
 float cluster=pow(cirrus.b,1.55)*smoothstep(-.013,.05,h)*(1.-smoothstep(.31,.438,h));
 vec3 result=mix(mix(azure,far_cloud,low*.81),spires,cluster*.96);
 result=mix(vec3(.49,.667,.877),result,smoothstep(-.065,.053,d.y));
 return result+vec3(1.,.67,.34)*(.35*pow(s,36.)+2.5*pow(s,371.)+8.*pow(s,987.));
}

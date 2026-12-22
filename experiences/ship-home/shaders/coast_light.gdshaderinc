// SPDX-License-Identifier: GPL-3.0-or-later
// One angular projection for the sky and its water reflection. Use a
// mirrored seam so a full turn does not expose the edge of the panorama.
uniform sampler2D coast : source_color, filter_linear, repeat_disable;
uniform float day_factor = 1.;
uniform float twilight = 0.;
uniform bool hollow = false;
uniform vec4 mist_tint : source_color=vec4(.65,.78,.86,1.);
uniform vec3 vault_light = vec3(-.47,.77,-.42);

vec3 coastal_clouds(vec3 d) {
    float elevation=asin(clamp(d.y,-1.,1.));
    float u=abs(fract(atan(d.z,d.x+.000001)/TAU+.21)*2.-1.);
    vec3 cloud=textureLod(coast,vec2(u,clamp(.77-elevation*1.42,0.,.88)),0.).rgb;
    return mix(cloud,vec3(.11,.35,.55),smoothstep(.50,1.12,elevation));
}
vec3 coastal_sky(vec3 day,float low) {
    float luma=dot(day,vec3(.26,.6,.14));
    vec3 night=mix(vec3(.009,.012,.049),vec3(.053,.079,.157),low)+luma*vec3(.027,.046,.09);
    vec3 dome=mix(night,day,day_factor);
    return mix(dome,vec3(.95,.32,.18)*(.20+luma)+vec3(.21,.095,.22),twilight*(.2+.65*low));
}

// SPDX-License-Identifier: GPL-3.0-or-later
// View-independent, baked in the real pressure ring. Project onto its
// cylinder and floor / overhead planes before looking up the reflection.
uniform sampler2D radiance : repeat_enable, filter_linear_mipmap;
vec3 bay_reflection(vec3 spot, vec3 direction, float blur) {
    vec3 beam = normalize(direction);
    float a = max(dot(beam.xz,beam.xz),.00001);
    float b = dot(spot.xz,beam.xz);
    float c = min(0.,dot(spot.xz,spot.xz)-39.94);
    float shell = (sqrt(max(.0,b*b-a*c))-b)/a;
    float cap = (beam.y<0. ? spot.y : 2.484-spot.y)/max(abs(beam.y),.00001);
    vec3 local = spot + beam*clamp(min(shell,cap),.01,14.) - vec3(0.,1.47,1.7);
    vec3 hit = normalize(local);
    vec2 st = vec2(atan(hit.z,hit.x)/(PI*2.)+.5,asin(clamp(hit.y,-1.,1.))/PI+.5);
    st.y=clamp(st.y,.027,.973);
    vec3 result=textureLod(radiance,st,blur).rgb;
    return result*result*7.58;
}

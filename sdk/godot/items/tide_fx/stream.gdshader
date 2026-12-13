// SPDX-License-Identifier: MIT
// Godot port of Small Magic 2.2.1, src/beam.js. Copyright (c) 2026 Patch.
// See SMALL_MAGIC_LICENSE.txt in this directory.
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, fog_disabled;

#include "noise.gdshaderinc"
// The mesh origin is the live tip. Only the destination is replicated.
uniform vec3 delta;
uniform vec3 primary : source_color;
uniform vec3 bright : source_color;
uniform vec2 widths;
uniform float lift;
uniform float power;
uniform bool binding;
varying float span;

vec3 at(float t) {return delta*t+vec3(0.,lift*4.*t*(1.-t),0.);}
void vertex() {
 float t=UV.x;
 span=max(.01,length(delta));
 vec3 p=at(t);
 vec3 along=normalize(at(t+.01)-at(t-.01)+vec3(0.,0.,.00001));
 vec3 eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
 vec3 across=normalize(cross(along,eye-p)+vec3(0.,.00001,0.));
 float bend=sin(t*span*1.3-TIME*9.)*.04*t*span*.2;
 p+=across*((UV.y*2.-1.)*mix(widths.x,widths.y,pow(t,.8))+bend*(binding?.14:1.)*(1.-t));
 VERTEX=p;
}
void fragment(){
 float u=UV.y*2.-1.,v=UV.x*span;
 float wind = (aNoise(vec2(v * 0.45 - TIME * 2.2, 3.0)) - 0.5) * 2.4;
        float s1 = aNoise(vec2(u * 3.2 + wind, v * 0.6 - TIME * 8.0)), s2 = aNoise(vec2(u * 7.5 - wind, v * 1.5 - TIME * 13.0));
        float core = pow(max(1.0 - u * u, 0.0), 1.5);
        float body = core * (0.22 + 1.2 * s1 * s1 + 0.6 * s2 * s2 * core);
        float ends = smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.82, 1.0, UV.x));

 if(binding) {
  float helix=sin(v*5.-TIME*10.)*.62;
  float white=exp(-abs(u)*13.);
  float coil=exp(-abs(abs(u)-abs(helix))*16.);
  body=.16*core+.95*white+coil;
  ends=.9;
  s1=white;
 }
 ALBEDO=mix(primary,bright,smoothstep(.3,.75,s1))*body*ends*power;
 ALPHA=1.;
}

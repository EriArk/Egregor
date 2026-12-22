// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float accent=0.;
varying vec3 local;
void vertex(){
 local=VERTEX;
}
void fragment(){
 vec3 normal=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
 float light=.51+.45*abs(dot(normal,normalize(vec3(-.41,.81,.38))));
 float rim=pow(1.-abs(dot(normal,VIEW)),2.);
 float height=local.y*.084;
 float contour=1.-smoothstep(.025,.035+fwidth(height),abs(fract(height+.5)-.5));
 contour*=1.-smoothstep(.1,.58,fwidth(height));
 float pulse=pow(.5+.5*cos(6.28318*UV.y-TIME*1.15),8.)*step(.001,UV.y);
 vec3 result=COLOR.rgb*(light+.23*accent+.43*pulse)+vec3(.057,.14,.18)*(rim+.9*contour);
 ALBEDO=OUTPUT_IS_SRGB?sqrt(max(vec3(0.),result)):result;
}

// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled,specular_disabled,cull_disabled;
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
uniform vec3 light_filter=vec3(1.);
uniform vec3 resonance:source_color;
varying vec3 local;
void vertex(){
 local=VERTEX;
 // Only the weightless image inside a memory spindle is animated.
 if(UV.x>.5){ VERTEX.y+=.16*sin(TIME*1.35+UV.x); }
}
void fragment(){
 vec3 norm=normalize(cross(dFdx(local),dFdy(local)));
 vec3 n=abs(norm);
 vec2 plane=vec2(local.x+local.z*.6,local.y+.21*local.x-.38*local.z);
 vec2 uv=mix(plane,local.xz,n.y*n.y);
 float d=texture(eddies,uv*.063).r;
 float scuffs=texture(eddies,uv*.61+.027*d).r;
 float strata=sin(uv.y*4.5+uv.x*.45+d*9.);
 float key=.3+.31*n.y+.15*n.z;
 vec3 base=COLOR.rgb*(.71+d*.34+scuffs*.27+.054*strata);
 vec2 panel=abs(fract(uv*vec2(.48,.8)+vec2(.5,.5))-.5);
 float seam=smoothstep(.481,.5,max(panel.x,panel.y));
 base*=1.-.24*seam*(1.-smoothstep(.015,.18,length(fwidth(uv))));
 float tarnish=smoothstep(.61,.88,.66*d+.34*scuffs+.066*strata);
 base=mix(base,vec3(.021,.087,.092),tarnish*.44);
 vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
 NORMAL=dot(face,VIEW)<0. ? -face : face;
 float edge=pow(1.-abs(dot(face,VIEW)),4.);
 float pulse=.83+.17*sin(2.*TIME+.84*local.y+local.z*.35);
 float scan=UV.x>.5?.64+.36*smoothstep(.15,.85,sin(local.y*53.-TIME*3.)):1.;
 ALBEDO=base*light_filter;
 EMISSION=(base*key+vec3(.007,.008,.018)+resonance*edge*.034)*light_filter+COLOR.rgb*UV.y*pulse*scan;
}
void light(){
 DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*max(0.,dot(NORMAL,LIGHT))*.245;
}

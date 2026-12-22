// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 drift;
uniform vec3 canopy;
uniform vec2 breeze;
uniform float strength;
varying float opacity;
void vertex() {
 vec3 volume=vec3(18.,12.,18.);
 vec3 p=mod(INSTANCE_CUSTOM.xyz*volume+drift,volume)-volume*.5;
 vec3 fall=vec3(3.*breeze.x,-10.,3.*breeze.y);
 vec3 side=normalize(cross(fall,vec3(p.x+.001,p.y,p.z)));
 float dist=length(p);
 opacity=strength*(1.-smoothstep(5.,8.9,dist))*smoothstep(.7,2.,dist);
 if(p.y<canopy.y+2. && length(p.xz-canopy.xz)<1.96) opacity=0.;
 VERTEX=p+side*VERTEX.x*clamp(dist*.0035,.009,.024)+fall*VERTEX.y*(.017+.016*INSTANCE_CUSTOM.a);
}
void fragment(){
 ALBEDO=vec3(.70,.89,1.);
 ALPHA=opacity*.46*(1.-abs(2.*UV.y-1.));
}

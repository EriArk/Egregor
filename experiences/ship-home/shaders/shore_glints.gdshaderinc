// SPDX-License-Identifier: GPL-3.0-or-later
// Mirror each nearby lamp in the water plane. Spread its projected point
// along the sight line, breaking the streak up with the wave normals.
uniform int lamp_count=0;
uniform vec4 lamp_points[6];
uniform vec3 lamp_glow[6];
vec3 reflected_lamps(vec2 p,vec3 to_camera,vec2 tilt,float wave){
 vec3 value=vec3(0.);
 vec2 from=p+to_camera.xz;
 for(int i=0;i<6;i++){
  if(i>=lamp_count)break;
  vec4 lamp=lamp_points[i];
  vec2 delta=lamp.xz-from;
  float span=max(.01,length(delta));
  vec2 axis=delta/span;
  float height=max(.05,lamp.y+.95);
  float hit=to_camera.y/(to_camera.y+height);
  vec2 error=p-(from+delta*hit);
  float along=dot(error,axis);
  vec2 side=vec2(axis.y,-axis.x);
  float across=dot(error,side)+dot(tilt,side)*height*1.7;
  float width=.11+.028*span;
  float tail=.68+span*.29;
  float shape=exp2(-across*across/(width*width)-along*along/(tail*tail));
  float pool=1.-smoothstep(lamp.w*.66,lamp.w*1.66,distance(p,lamp.xz));
  float sparkle=smoothstep(.25,.93,wave+.56*sin(dot(p,axis)*14.+tilt.x*11.+tilt.y*13.));
  value+=lamp_glow[i]*pool*shape*(.095+.73*sparkle);
 }
 return value;
}

float drop_ring(vec2 p,float clock){
 vec2 cell=floor(p);
 float seed=fract(sin(dot(mod(cell,83.),vec2(47.17,36.43)))*2378.);
 float life=fract(seed+clock*1.55);
 vec2 center=.36+.28*fract(vec2(seed*8.,seed*4.));
 float distance_to_ring=abs(distance(fract(p),center)-life*.34);
 return (1.-smoothstep(.012,.053,distance_to_ring))*(1.-life);
}

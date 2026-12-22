// SPDX-License-Identifier: GPL-3.0-or-later
// In island metres, independent of the camera and the rotating flight frame.
// xy displacement, z cloud fraction, w distance of the base above sea level.
uniform vec4 weather_front=vec4(0.,0.,0.,120.);
uniform float shower=0.;

float cloud_mass(vec2 p){
 vec2 uv=(p-weather_front.xy)/720.;
 return textureLod(eddies,uv,0.).r*.74+textureLod(eddies,uv*3.+vec2(.31,.57),.55).r*.26;
}
float cloud_mask(vec2 p){
 return smoothstep(.655,.855,cloud_mass(p)+weather_front.z*.30);
}
float cloud_shade(vec3 p,vec3 sun){
 float projection=(weather_front.w-p.y)/max(.22,sun.y);
 return cloud_mask(p.xz+sun.xz*projection)*smoothstep(.08,.42,sun.y);
}

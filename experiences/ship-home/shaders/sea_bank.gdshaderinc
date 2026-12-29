// SPDX-License-Identifier: GPL-3.0-or-later
// The same low cloud deck is visible through the offshore spindrift and
// under a free island. Both rays are in island axes, including in flight.
vec3 sea_bank(vec3 day,vec3 d) {
  day=mix(day,vec3(0.17,0.36,0.48),smoothstep(-0.035,0.075,-d.y));
  day=mix(day,vec3(0.055,0.14,0.26),smoothstep(0.28,0.97,-d.y));
  // Below the islands, broken sunlit banks give the falling water a distant cloud deck.
  if (d.y < -0.025) {
   vec2 p=d.xz/max(-d.y,0.035)*1.75+vec2(3.2,-1.4);
   float field=texture(eddies,p*.16).r;
   float bank=smoothstep(0.40,0.64,field)*smoothstep(0.025,0.19,-d.y);
   vec3 cloud_light=mix(vec3(0.21,0.37,0.47),vec3(0.65,0.67,0.60),smoothstep(0.41,0.72,field));
   day=mix(day,cloud_light,bank*0.74);
  }
  return day;
}

vec3 sea_veil(vec3 dome,float low) {
  return mix(dome,mist_tint.rgb,low*low*(.27+.41*shower));
}

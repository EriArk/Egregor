// SPDX-License-Identifier: GPL-3.0-or-later
// All field coordinates live on the unit sphere. No longitude branch or polar UVs.
float field_grain(vec3 p) {
 p=fract(p*vec3(.1031,.1030,.0973));
 p+=dot(p,p.yxz+33.33);
 return fract((p.x+p.y)*p.z);
}
float field_stars(vec3 ray) {
 vec3 p=ray*202.0;
 float h=field_grain(floor(p));
 // The kernel vanishes strictly inside the cell, including at both poles.
 float radius=length(fract(p)-.5);
 return smoothstep(.977,1.0,h)*(1.0-smoothstep(.035,.31,radius));
}

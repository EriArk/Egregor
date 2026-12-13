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
vec3 field_current(vec3 ray,vec3 source,vec3 tint,float seed,float time) {
 // Local azimuthal tangent to the catalogue's XZ ring.
 vec3 tangent=normalize(vec3(-source.z,0.0,source.x));
 float x=dot(ray,tangent), z=dot(ray,source);
 float y=ray.y-source.y*z;
 float ridge=y+.20*x+.104*sin(3.0*x+seed)*sin(2.2*z+seed);
 // Screen-wide exponentials are wasted outside the narrow current.
 if(abs(ridge)>.29)return vec3(0.);
 float gate=smoothstep(-.95,.72,cos(3.6*x-2.8*z+.7*seed));
 float phase=4.3*x-3.8*z+seed+.06*time;
 float split=.054+.039*sin(phase);
 float main=ridge+.023*sin(phase*1.7);
 float off=abs(main);
 float branch=abs(main-split);
 float core=exp(-off*215.0);
 float fibre=exp(-abs(main+.009+.007*sin(9.0*x+4.0*z+seed))*360.0);
 float fork=exp(-branch*145.0);
 vec3 cool=mix(vec3(.065,.17,.47),tint*.44,.34+.23*sin(phase));
 vec3 ink=mix(cool,vec3(.85,.30,.079),smoothstep(.63,.99,z));
 float hairs=0.0;
 for(int i=0;i<3;i++){
  float n=float(i);
  float offset=main+.020+n*.009+(.012+.004*n)*sin(6.7*x-3.4*z+seed+n*.7);
  hairs+=exp(-abs(offset)*360.0)*(.50+.50*cos(6.1*z+2.7*x+n*1.6));
 }
 ink=mix(ink,vec3(.32,.095,.42),.22+.20*sin(seed+6.0*x));
 return ink*(.24+.76*gate)*(.165*hairs+.68*core+.25*fibre+.22*fork+.067*exp(-off*18.0))*(1.-smoothstep(.19,.29,abs(ridge)));
}

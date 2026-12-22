// SPDX-License-Identifier: GPL-3.0-or-later
uniform vec3 atlas_eye=vec3(-500,1,28);
uniform vec3 bank_center=vec3(0,0,64);
uniform vec4 mist_colour : source_color;
uniform vec4 thread_colour : source_color;
uniform vec4 bank_colour : source_color;
uniform float density=1.;
uniform vec4 cluster_positions[3];
uniform vec3 cluster_colours[3];

// Project a second shell per ray instead of sliding a screen-space image.
vec3 shell_hit(vec3 eye,vec3 ray){
 float along=dot(eye,ray);
 return eye+ray*(sqrt(max(0.,1.-dot(eye,eye)+along*along))-along);
}

// The camera can fly all the way through this bank. Integrate the visible
// chord with two density samples. Avoid ray marching on handhelds.
vec3 tidal_bank(vec3 ray,float clock){
 float along=dot(bank_center,ray);
 float chord=1.-dot(bank_center,bank_center)+along*along;
 if(chord<=0.)return vec3(0.);
 float half_length=sqrt(chord);
 float entry=max(0.,along-half_length);
 float span=along+half_length-entry;
 if(span<=0.)return vec3(0.);
 vec3 a=ray*(entry+.26*span)-bank_center;
 vec3 b=ray*(entry+.72*span)-bank_center;
 float n=texture(eddies,a.xy*.56+a.z*.36+vec2(.002*clock,0.)).r;
 float m=texture(eddies,b.zy*.87-b.x*.63+vec2(.13*n,.002*clock)).r;
 return bank_colour.rgb*smoothstep(.38,.79,.56*n+.44*m)*span*span*.017;
}

vec3 neighbours(vec3 ray,vec3 tangent,float noise){
 vec3 result=vec3(0.);
 for(int i=0;i<3;i++){
  vec4 point=cluster_positions[i];
  vec3 delta=ray-point.xyz;
  if(dot(delta,delta)<point.w*point.w*8.){
   vec3 q=delta/max(point.w,.001);
   float r=length(q);
   float filament=q.y+.19*sin(dot(q,tangent)*4.)+.28*(noise-.5);
   vec3 light=cluster_colours[i];
   result+=light*(exp(-r*r*1.32)*(.12+noise*.34)+.54*exp(-abs(filament)*13.-r*r*.85));
   result+=vec3(.84,.93,1.)*(1.32*exp(-r*23.)+.071*exp(-abs(q.y)*60.-3.*r));
  }
 }
 return result;
}

vec3 distant_field(vec3 ray,vec3 source,float clock){
 vec3 tangent=normalize(vec3(-source.z,0.,source.x));
 vec3 eye=atlas_eye/(47.*CRADLE_SCALE);
 vec3 rim=shell_hit(eye,ray);
 vec3 near_ray=shell_hit(sector_eye,ray);
 // Tangent and depth projections avoid a longitude seam at the back.
 vec2 plane=vec2(dot(near_ray,tangent),near_ray.y);
 float depth=dot(near_ray,source);
 vec2 warp=vec2(plane.x+.34*depth,plane.y-.22*depth);
 vec2 drift=vec2(field_seed+clock*.00054,.083*field_seed);
 float n=textureLod(eddies,warp*.47+drift,1.55).r;
 float m=textureLod(eddies,plane.yx*.77+vec2(.47*depth,.117*n)-drift.yx,1.25).r;
 // Blend toward the second tangent plane at grazing angles, where the
 // first projection collapses into parallel lines.
 float grazing=1.-smoothstep(.12,.75,abs(depth));
 vec2 side=vec2(depth,plane.y)+vec2(.22,-.15)*plane.x;
 n=mix(n,textureLod(eddies,side*.47+drift,1.55).r,grazing);
 m=mix(m,textureLod(eddies,side.yx*.77+vec2(.39*plane.x,.117*n)-drift.yx,1.25).r,grazing);
 vec2 fold=vec2(n,m)-.5;
 vec2 weave=warp+fold*.074;
 float brush=mix(texture(eddies,weave*1.63+drift).r,
                 texture(eddies,side*1.63+fold*.105+drift).r,grazing);
 float dust=texture(eddies,(plane+vec2(-.31,.42)*depth+fold*.047)*5.7).r;
 if(!simple_field)dust=mix(dust,texture(eddies,(side.yx+fold*.05)*5.7).r,grazing);
 float wisps=.36*n+.28*m+.23*brush+.13*dust;
 float arc=rim.y+.074*sin(4.*rim.z+3.*rim.x)+.12*fold.x;
 float lane=abs(arc+.24*fold.y);
 float window=smoothstep(.24,.66,textureLod(eddies,vec2(near_ray.x,near_ray.y+.31*near_ray.z)*.25+drift,2.).r);
 float ribbon=exp(-lane*12.)*(.08+window);
 float mist=pow(clamp((wisps-.22)*1.8,0.,1.),2.);
 float cut=smoothstep(.37,.73,.48*m+.28*brush+.24*dust);
 vec3 pigment=mix(mist_colour.rgb,cluster_tint.rgb,.49*cut);
 vec3 sky=vec3(0.);
 sky+=mix(vec3(.062,.036,.15),pigment,.68)*(.002+.28*ribbon)*mist;
 sky+=pigment*cut*cut*(.002+.22*ribbon)*(.45+.88*dust);
 sky+=mix(mist_colour.rgb,thread_colour.rgb,.55+.41*fold.x)*
      (.08+.72*mist)*exp(-abs(arc+.21*fold.y+.095*fold.x+.022*(brush-.5))*34.)*(.12+.57*cut);
 sky+=vec3(.13,.053,.15)*smoothstep(.51,.74,n)*smoothstep(.51,.76,dust)*(.026+.36*ribbon);
 sky*=1.-.76*smoothstep(.50,.78,.45*n+.55*brush)*exp(-abs(lane-.07)*7.);
 float phase=6.*rim.x-5.*rim.z+.006*clock;
 float centre=rim.y+.074*sin(4.*rim.z+3.*rim.x)+.014*fold.x+.048*sin(phase);
 float filaments=.65*exp(-abs(centre)*196.)+.32*exp(-abs(centre+.023+.021*sin(phase*2.))*236.);
 float gold=pow(max(0.,dot(ray,source)),11.);
 sky+=mix(cluster_tint.rgb,thread_colour.rgb,.21+.68*gold)*filaments*(.025+.28*mist);
 // Large clear pockets between wisps. Use the broad noise for coverage
 // and confine bright dust to the spine so it cannot fill the gaps.
 float coverage=smoothstep(.49,.74,.62*n+.38*m);
 float spine=exp(-lane*6.)*window;
 sky*=.009+coverage*coverage*(.14+.84*spine);
 sky+=vec3(.00039,.00068,.00225)*(.42+.58*n);
 sky*=1.-.88*smoothstep(.67,1.,dot(ray,source));
 return sky*density+neighbours(ray,tangent,brush)+tidal_bank(ray,clock);
}

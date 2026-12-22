// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
uniform vec4 stripe:source_color;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
varying vec3 deck;
void vertex(){deck=VERTEX+vec3(0.,-.24,17.25);}

void fragment(){
 vec2 p=deck.xz;
 float x=abs(p.x);
 float width=clamp(fwidth(p.y),.002,.05);
 float wear=texture(grain,p*vec2(.8,5.)).r;
 float zone=smoothstep(1.06,1.13,x);
 float cx=mix(.0,2.548,zone);
 float radius=mix(1.024,1.325,zone);
 vec2 q=vec2(abs(x-cx),abs(mod(p.y-13.42,1.51)-.755));
 vec2 gap=vec2(radius,.725)-q;
 float line=min(min(gap.x,gap.y),(.707*(gap.x+gap.y-.129)));
 float plate=smoothstep(-width,width,line);
 float bevel=1.-smoothstep(.006,.014+width,abs(line-.014));
 float rim=1.-smoothstep(.004,.01+width,abs(line-.062));
 float bolt=1.-smoothstep(.014,.021+width,length(gap-vec2(.152,.075)));
 vec3 steel=mix(vec3(.088,.148,.149),vec3(.044,.082,.098),zone);
 vec3 base=mix(vec3(.012,.029,.037),steel,plate);
 base*=.86+wear*.31;
 base+=bevel*.082-rim*.019;
 base=mix(base,vec3(.24,.177,.086),bolt);
 float rail=1.-smoothstep(.055,.076,abs(x-.881));
 base=mix(base,stripe.rgb,.88*rail);
 // A single recessed pair of arrows at every threshold, visible from arrivals.
 float gate=(p.y<17. ? 14.61 : 19.36)-p.y;
 float mark=abs(abs(gate-.57*x)-.092);
 float arrows=(1.-smoothstep(.018,.027+width,mark))*(1.-smoothstep(.24,.28,x));
 base=mix(base,vec3(.59,.57,.39),arrows);
 base*=1.-.34*smoothstep(3.11,4.,x);
 float inside=smoothstep(-.04,-.01,deck.y)*smoothstep(12.96,13.25,p.y);
 ALBEDO=mix(vec3(.062,.105,.101),max(vec3(.007),base),inside);
 METALLIC=.22+.28*bevel;
 ROUGHNESS=.43+.18*wear-.19*bevel;
}

// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
// Local coordinates keep the marquetry centred on each of the five sites.
varying vec2 deck;
void vertex(){ deck = VERTEX.xz; }
float hash(vec2 v) {return fract(52.982 * fract(dot(v,vec2(.06711,.00584))));}
void fragment(){
	vec2 p=deck;
	float aa=max(.003,length(fwidth(p))*.7);
	float r=length(p);
	float cell=floor(p.y*2.5);
	vec2 board=vec2(p.x/3.85+.23*mod(cell,4.),p.y*2.5);
	vec2 q=fract(board)-.5;
	vec2 edge=(.5-abs(q))*vec2(3.85,.4);
	float gap=1.-smoothstep(.001,.009+aa,min(edge.x,edge.y));
	float key=hash(floor(board));
	float grain=sin(52.*q.y+sin(p.x*2.8+key*18.)+sin(q.x*12.+q.y*3.));
	float worn=sin(p.y*3.+sin(p.x))+sin(1.5*p.x+p.y);
	vec3 wood=mix(vec3(.51,.315,.191),vec3(.83,.626,.397),key*.47+.31);
	wood+=.018*worn+.025*grain*(1.-smoothstep(.01,.09,aa));
	wood*=1.-.39*gap*(1.-smoothstep(.05,.28,aa));
	float band=abs(r-8.);
	float rim=1.-smoothstep(.24,.25+aa,band);
	float ink=abs(band-.17);
	vec3 inlay=mix(vec3(.115,.344,.32),vec3(.95,.79,.49),1.-smoothstep(.017,.028+aa,ink));
	vec3 c=mix(wood,inlay,rim);
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
	ROUGHNESS=.78;
}

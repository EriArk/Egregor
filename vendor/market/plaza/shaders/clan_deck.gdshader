// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
uniform bool station=false;
varying vec2 plane;

void vertex(){
	plane=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

float line(float d,float width,float aa){
	return 1.0-smoothstep(width,width+aa,abs(d));
}

void fragment(){
	vec2 p=plane;
	float r=length(p);
	float aa=max(max(fwidth(p.x),fwidth(p.y)),.004);
	// Four-metre service panels with clipped corners and recessed latches.
	vec2 q=abs(mod(p,4.)-2.);
	float border=min(2.-max(q.x,q.y), (3.62-q.x-q.y)*.707);
	float fine=1.-smoothstep(.045,.2,aa);
	float gap=line(border,.018,aa);
	float trim=line(border-.095,.009,aa)*fine;
	float latch=line(max(abs(q.x-1.52)-.115,abs(q.y-1.78)-.037),.009,aa)*fine;
	float bolt=(1.-smoothstep(.045,.055+aa,length(q-vec2(1.55))))*fine;
	vec3 base=station?vec3(.185,.248,.32):vec3(.52,.59,.606);
	base*=1.-.28*gap-.11*trim-.43*max(bolt,latch);
	base+=vec3(.15,.21,.27)*line(border-.042,.008,aa)*fine;
	// Inlaid guidance ring, broken at the four cardinal axes.
	float cross_gap=smoothstep(.26,.4,min(abs(p.x),abs(p.y)));
	float arc=line(r-8.12,.026,aa)*cross_gap;
	float index_ring=line(r-20.48,.06,aa)*cross_gap;
	float strip=line(min(q.x,q.y)-.49,.114,aa)*line(max(q.x,q.y)-1.80,.021,aa)*fine;
	float fillet=line(border+.076,.025,aa)*smoothstep(3.39,3.61,q.x+q.y)*fine;
	float light=max(max(arc,index_ring),max(fillet,.44*strip));
	base*=1.-.27*(line(r-8.12,.115,aa)+line(r-20.48,.15,aa));
	ALBEDO=base;
	ROUGHNESS=.52+.24*gap;
	METALLIC=.32;
	EMISSION=light*vec3(.22,.64,.7);
}

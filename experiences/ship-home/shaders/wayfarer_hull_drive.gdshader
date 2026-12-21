// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform float power : hint_range(0.,1.) = 0.;
varying flat vec3 eye;
varying vec3 pos;

void vertex() {
	float along=clamp(VERTEX.y+.5,0.,1.);
	float radius=max(.0001,length(VERTEX.xz));
	// The same 20-sided shell as the other engine carries one analytic
	// cross section of light per pixel. Its tip closes behind the falloff.
	VERTEX.xz=VERTEX.xz/radius*.499*(1.-along*along);
	VERTEX.y=along*mix(.45,6.1,power);
	eye=-MODELVIEW_MATRIX[3].xyz*mat3(MODELVIEW_MATRIX);
	pos=VERTEX;
}

void fragment() {
	// Closest point on the finite plume axis. This avoids a solid disc on
	// the nozzle and keeps the core visible when seen along the thrust line.
	vec3 view=normalize(pos-eye);
	float run=mix(.45,6.1,power);
	float t=max(0.,-dot(eye.xz,view.xz)/max(.00001,dot(view.xz,view.xz)));
	float y=eye.y+t*view.y;
	float along=clamp(y/run,0.,1.);
	t+=(along*run-y)*view.y/max(.00001,view.y*view.y);
	vec2 ray=eye.xz+t*view.xz;
	float pulse=.87+.13*cos(5.8*TIME-23.*along);
	float wave=.911+.046*sin(17.*along-8.*TIME)+.043*cos(29.*along-4.*TIME);
	float width=max(.001,(1.-along*along)*.457*wave);
	float r2=dot(ray,ray)/(width*width);
	float fade=smoothstep(0.,.07,1.-along)*pow(1.-along,1.4);
	float core=exp(-21.*r2);
	float corona=exp(-4.2*r2);
	vec3 energy=vec3(.028,.409,.948)*corona+vec3(.279,1.34,1.94)*core;
	energy+=vec3(.78,.386,.211)*core*exp(-along*7.);
	ALBEDO=energy;
	ALPHA=fade*pulse*sqrt(power);
}

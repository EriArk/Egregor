// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 point;

void vertex(){
	point=VERTEX;
}

void fragment(){
	vec2 film=texture(grain,(point.xz+.595*point.y)*.71).ba-.5;
	float edge=pow(1.-clamp(dot(VIEW,NORMAL),.0,1.),3.);
	vec3 ray=reflect(-VIEW,NORMAL)*mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX);
	ray.xz+=film*.013;
	float strip=pow(max(0.,1.-abs(ray.y-.14)),9.);
	// Long grazing highlights curve across adjacent panes. Keep the centre
	// optically quiet so that the helm and the shoulders behind it stay clear.
	float band=dot(ray,vec3(.232,.96,.151));
	float arc=pow(max(0.,1.-abs(band-.586)),93.);
	float rim=pow(max(0.,1.-abs(band-.477)),173.);
	float curve=.24+.76*smoothstep(.22,1.71,abs(point.x));
	float glint=curve*(.47*arc+.16*rim);
	float crown=smoothstep(1.09,1.345,point.y);
	float key=pow(max(0.,dot(ray,vec3(-.52,.79,.321))),43.);
	ALBEDO=vec3(.002,.011,.022)+vec3(.258,.421,.693)*(.267*strip+.57*edge+1.07*key);
	ALBEDO+=vec3(.491,.732,1.)*glint;
	ALPHA=clamp(.223+.624*edge+.126*strip+.23*key+.031*film.x+.114*crown+.31*glint,.12,.78);
}

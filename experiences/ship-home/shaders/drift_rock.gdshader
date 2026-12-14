// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
varying vec3 local;
void vertex(){
 local=VERTEX;
}
void fragment(){
 vec2 plane=vec2(local.x+local.y*.41,local.z+local.y*.73);
 float band=texture(grain,plane*.68).r;
 float grit=texture(grain,plane*3.6).r;
 float ridges=texture(grain,plane*vec2(4.,10.)+band*.35).r;
 float frost=smoothstep(.45,.69,band*.62+grit*.38);
 float layer=sin(local.y*42.+local.z*9.+band*16.+grit*4.);
 float split=1.-smoothstep(.008,.052,abs(band*.73+.27*grit-.52));
 float cold=step(COLOR.r,COLOR.b);
 vec3 body=mix(vec3(.13,.046,.028),vec3(.048,.096,.154),cold);
 vec3 seam=mix(vec3(1.,.42,.096),vec3(.145,.93,1.),cold);
 vec3 n=normalize(NORMAL);
 float sun=clamp(dot(n,normalize(vec3(-.64,.73,.24))),0.,1.);
 float rim=pow(1.-abs(dot(n,VIEW)),3.);
 vec3 base=body*max(.12,.19+frost+.3*grit+.6*ridges+.16*layer);
 base*=.21+sun*2.15;
 base+=seam*split*(.08+smoothstep(.37,.75,ridges)*.69);
 ALBEDO=base+vec3(.12,.31,.50)*rim*(.3+grit);
}
